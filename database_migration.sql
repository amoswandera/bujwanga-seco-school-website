-- Database Migration Script
-- Run this to update your existing school_website database to the optimized schema

-- Backup existing data first (recommended)
-- CREATE TABLE admission_applications_backup AS SELECT * FROM admission_applications;

-- Step 1: Add new columns to existing tables
ALTER TABLE `admission_applications` 
ADD COLUMN `reviewed_by` int(11) DEFAULT NULL AFTER `admin_comment`,
ADD COLUMN `reviewed_at` timestamp NULL DEFAULT NULL AFTER `reviewed_by`;

-- Step 2: Rename columns to match new schema
ALTER TABLE `admission_applications` 
CHANGE COLUMN `birth_cert_media_id` `national_id_path` varchar(500) DEFAULT NULL,
CHANGE COLUMN `guardian_id` `guardian_id_number` varchar(50) NOT NULL,
CHANGE COLUMN `birth_cert_or_passport_media_id` `birth_cert_or_passport_path` varchar(500) DEFAULT NULL,
CHANGE COLUMN `kjsea_result_slip_media_id` `kjsea_result_slip_path` varchar(500) DEFAULT NULL,
CHANGE COLUMN `passport_photo_media_id` `passport_photo_path` varchar(500) DEFAULT NULL,
CHANGE COLUMN `guardian_id_photos_media_id` `guardian_id_photos_path` varchar(500) DEFAULT NULL,
CHANGE COLUMN `assessment_results_media_id` `assessment_results_path` varchar(500) DEFAULT NULL;

-- Step 3: Add new status option
ALTER TABLE `admission_applications` 
MODIFY COLUMN `admission_status` enum('pending','approved','rejected','waitlisted') NOT NULL DEFAULT 'pending';

-- Step 4: Add new columns to k_jsea_registrations
ALTER TABLE `k_jsea_registrations` 
ADD COLUMN `is_used` tinyint(1) NOT NULL DEFAULT 0 AFTER `kjsea_number`;

-- Step 5: Add new columns to users table
ALTER TABLE `users` 
ADD COLUMN `role` enum('admin','teacher','staff') NOT NULL DEFAULT 'staff' AFTER `email`,
ADD COLUMN `is_active` tinyint(1) NOT NULL DEFAULT 1 AFTER `role`,
ADD COLUMN `last_login` timestamp NULL DEFAULT NULL AFTER `is_active`,
ADD COLUMN `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp() AFTER `created_at`;

-- Step 6: Add new columns to admin_comments
ALTER TABLE `admin_comments` 
ADD COLUMN `comment_type` enum('general','approval','rejection','request_info') NOT NULL DEFAULT 'general' AFTER `comment`,
ADD COLUMN `is_internal` tinyint(1) NOT NULL DEFAULT 0 AFTER `comment_type`;

-- Step 7: Create new tables
CREATE TABLE `application_status_history` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `application_id` int(11) NOT NULL,
  `admin_id` int(11) NOT NULL,
  `old_status` enum('pending','approved','rejected','waitlisted') DEFAULT NULL,
  `new_status` enum('pending','approved','rejected','waitlisted') NOT NULL,
  `comment` text DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `idx_application_id` (`application_id`),
  KEY `idx_admin_id` (`admin_id`),
  KEY `idx_created_at` (`created_at`),
  KEY `idx_status_change` (`old_status`, `new_status`),
  CONSTRAINT `fk_status_history_application` FOREIGN KEY (`application_id`) REFERENCES `admission_applications` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_status_history_admin` FOREIGN KEY (`admin_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE `system_settings` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `setting_key` varchar(100) NOT NULL,
  `setting_value` text NOT NULL,
  `setting_type` enum('string','number','boolean','json') NOT NULL DEFAULT 'string',
  `description` text DEFAULT NULL,
  `is_public` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`id`),
  UNIQUE KEY `setting_key` (`setting_key`),
  KEY `idx_is_public` (`is_public`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Step 8: Add indexes for better performance
CREATE INDEX `idx_admission_status` ON `admission_applications` (`admission_status`);
CREATE INDEX `idx_created_at` ON `admission_applications` (`created_at`);
CREATE INDEX `idx_guardian_contact` ON `admission_applications` (`guardian_contact`);
CREATE INDEX `idx_full_name` ON `admission_applications` (`full_name`);
CREATE INDEX `idx_reviewed_by` ON `admission_applications` (`reviewed_by`);
CREATE INDEX `idx_grade9_year` ON `admission_applications` (`grade9_year`);
CREATE INDEX `idx_is_used` ON `k_jsea_registrations` (`is_used`);
CREATE INDEX `idx_role` ON `users` (`role`);
CREATE INDEX `idx_is_active` ON `users` (`is_active`);

-- Step 9: Add foreign key constraints
ALTER TABLE `admission_applications` 
ADD CONSTRAINT `fk_admission_reviewed_by` FOREIGN KEY (`reviewed_by`) REFERENCES `users` (`id`) ON DELETE SET NULL;

ALTER TABLE `admin_comments` 
ADD CONSTRAINT `fk_admin_comments_application` FOREIGN KEY (`application_id`) REFERENCES `admission_applications` (`id`) ON DELETE CASCADE,
ADD CONSTRAINT `fk_admin_comments_admin` FOREIGN KEY (`admin_id`) REFERENCES `users` (`id`) ON DELETE CASCADE;

-- Step 10: Insert default system settings
INSERT INTO `system_settings` (`setting_key`, `setting_value`, `setting_type`, `description`, `is_public`) VALUES
('school_name', 'Bujwanga Mixed Secondary School', 'string', 'School name displayed on the website', 1),
('admission_year', '2025', 'string', 'Current admission year', 1),
('max_file_size_mb', '5', 'number', 'Maximum file upload size in MB', 0),
('allowed_file_types', '["pdf","jpg","jpeg","png"]', 'json', 'Allowed file types for uploads', 0),
('sms_enabled', 'true', 'boolean', 'Whether SMS notifications are enabled', 0),
('application_deadline', '2025-12-31', 'string', 'Application submission deadline', 1),
('reporting_date', 'Monday, 8th January 2024', 'string', 'School reporting date for approved students', 1);

-- Step 11: Update existing KJSEA registrations to mark as used if they exist in applications
UPDATE k_jsea_registrations kr 
SET is_used = 1 
WHERE EXISTS (
  SELECT 1 FROM admission_applications aa 
  WHERE aa.kjsea_number = kr.kjsea_number
);

-- Step 12: Create views for common queries
CREATE VIEW `application_stats` AS
SELECT 
  admission_status,
  COUNT(*) as count,
  DATE(created_at) as application_date
FROM admission_applications 
GROUP BY admission_status, DATE(created_at);

CREATE VIEW `guardian_info` AS
SELECT 
  guardian_name,
  guardian_contact,
  guardian_occupation,
  COUNT(*) as student_count
FROM admission_applications 
GROUP BY guardian_name, guardian_contact, guardian_occupation;

-- Step 13: Update file paths to use relative paths (if needed)
-- This updates existing absolute paths to relative paths
UPDATE admission_applications 
SET 
  birth_cert_or_passport_path = REPLACE(birth_cert_or_passport_path, 'C:\\xampp1\\htdocs\\Bujwanga seco\\school-website-backend\\uploads\\', 'uploads/'),
  kjsea_result_slip_path = REPLACE(kjsea_result_slip_path, 'C:\\xampp1\\htdocs\\Bujwanga seco\\school-website-backend\\uploads\\', 'uploads/'),
  national_id_path = REPLACE(national_id_path, 'C:\\xampp1\\htdocs\\Bujwanga seco\\school-website-backend\\uploads\\', 'uploads/'),
  passport_photo_path = REPLACE(passport_photo_path, 'C:\\xampp1\\htdocs\\Bujwanga seco\\school-website-backend\\uploads\\', 'uploads/'),
  guardian_id_photos_path = REPLACE(guardian_id_photos_path, 'C:\\xampp1\\htdocs\\Bujwanga seco\\school-website-backend\\uploads\\', 'uploads/'),
  assessment_results_path = REPLACE(assessment_results_path, 'C:\\xampp1\\htdocs\\Bujwanga seco\\school-website-backend\\uploads\\', 'uploads/')
WHERE 
  birth_cert_or_passport_path LIKE 'C:%' OR
  kjsea_result_slip_path LIKE 'C:%' OR
  national_id_path LIKE 'C:%' OR
  passport_photo_path LIKE 'C:%' OR
  guardian_id_photos_path LIKE 'C:%' OR
  assessment_results_path LIKE 'C:%';

-- Migration complete!
-- Verify the changes by running: DESCRIBE admission_applications; 