-- Optimized School Website Database Schema
-- Performance improvements, better indexes, and data integrity fixes

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `school_website`
--

-- --------------------------------------------------------

--
-- Table structure for table `users`
-- Moved to top since other tables reference it
--

CREATE TABLE `users` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `username` varchar(100) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `email` varchar(255) DEFAULT NULL,
  `role` enum('admin','teacher','staff') NOT NULL DEFAULT 'staff',
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `last_login` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`id`),
  UNIQUE KEY `username` (`username`),
  UNIQUE KEY `email` (`email`),
  KEY `idx_role` (`role`),
  KEY `idx_is_active` (`is_active`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `k_jsea_registrations`
-- Optimized with better constraints and indexes
--

CREATE TABLE `k_jsea_registrations` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `kjsea_number` varchar(20) NOT NULL,
  `is_used` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`id`),
  UNIQUE KEY `kjsea_number` (`kjsea_number`),
  KEY `idx_is_used` (`is_used`),
  KEY `idx_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `admission_applications`
-- Optimized with better field types, constraints, and indexes
--

CREATE TABLE `admission_applications` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `full_name` varchar(255) NOT NULL,
  `kjsea_number` varchar(20) NOT NULL,
  `religion` varchar(100) DEFAULT NULL,
  `health_condition` text DEFAULT NULL,
  `grade9_marks` varchar(50) DEFAULT NULL,
  `grade9_year` year(4) DEFAULT NULL,
  `grade9_mean_grade` varchar(10) NOT NULL,
  `date_of_birth` date NOT NULL,
  
  -- File uploads with better path handling
  `birth_cert_or_passport_path` varchar(500) DEFAULT NULL,
  `kjsea_result_slip_path` varchar(500) DEFAULT NULL,
  `national_id_path` varchar(500) DEFAULT NULL, -- Renamed from birth_cert_media_id
  `passport_photo_path` varchar(500) DEFAULT NULL,
  `guardian_id_photos_path` varchar(500) DEFAULT NULL,
  `assessment_results_path` varchar(500) DEFAULT NULL,
  
  -- Guardian information
  `guardian_name` varchar(255) NOT NULL,
  `guardian_contact` varchar(20) NOT NULL,
  `guardian_occupation` varchar(255) DEFAULT NULL,
  `guardian_id_number` varchar(50) NOT NULL, -- Renamed from guardian_id
  
  -- Application status and admin info
  `admission_status` enum('pending','approved','rejected','waitlisted') NOT NULL DEFAULT 'pending',
  `admin_comment` text DEFAULT NULL,
  `reviewed_by` int(11) DEFAULT NULL,
  `reviewed_at` timestamp NULL DEFAULT NULL,
  
  -- Timestamps
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  
  PRIMARY KEY (`id`),
  UNIQUE KEY `kjsea_number` (`kjsea_number`),
  KEY `idx_admission_status` (`admission_status`),
  KEY `idx_created_at` (`created_at`),
  KEY `idx_guardian_contact` (`guardian_contact`),
  KEY `idx_full_name` (`full_name`),
  KEY `idx_reviewed_by` (`reviewed_by`),
  KEY `idx_grade9_year` (`grade9_year`),
  FULLTEXT KEY `idx_search` (`full_name`, `guardian_name`, `kjsea_number`),
  
  -- Foreign key constraints
  CONSTRAINT `fk_admission_reviewed_by` FOREIGN KEY (`reviewed_by`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `admin_comments`
-- Improved with better relationships and constraints
--

CREATE TABLE `admin_comments` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `application_id` int(11) NOT NULL,
  `admin_id` int(11) NOT NULL,
  `comment` text NOT NULL,
  `comment_type` enum('general','approval','rejection','request_info') NOT NULL DEFAULT 'general',
  `is_internal` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `idx_application_id` (`application_id`),
  KEY `idx_admin_id` (`admin_id`),
  KEY `idx_created_at` (`created_at`),
  KEY `idx_comment_type` (`comment_type`),
  
  -- Foreign key constraints
  CONSTRAINT `fk_admin_comments_application` FOREIGN KEY (`application_id`) REFERENCES `admission_applications` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_admin_comments_admin` FOREIGN KEY (`admin_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `application_status_history`
-- New table to track status changes
--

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
  
  -- Foreign key constraints
  CONSTRAINT `fk_status_history_application` FOREIGN KEY (`application_id`) REFERENCES `admission_applications` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_status_history_admin` FOREIGN KEY (`admin_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `media`
-- Improved media tracking
--

CREATE TABLE `media` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `file_name` varchar(255) NOT NULL,
  `original_name` varchar(255) NOT NULL,
  `file_path` varchar(500) NOT NULL,
  `file_size` bigint(20) NOT NULL,
  `mime_type` varchar(100) NOT NULL,
  `file_type` enum('image','document','video','audio') NOT NULL,
  `uploaded_by` int(11) DEFAULT NULL,
  `is_public` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `idx_file_type` (`file_type`),
  KEY `idx_uploaded_by` (`uploaded_by`),
  KEY `idx_created_at` (`created_at`),
  KEY `idx_is_public` (`is_public`),
  
  -- Foreign key constraints
  CONSTRAINT `fk_media_uploaded_by` FOREIGN KEY (`uploaded_by`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- --------------------------------------------------------

--
-- Table structure for table `system_settings`
-- New table for application configuration
--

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

-- --------------------------------------------------------

--
-- Insert default system settings
--

INSERT INTO `system_settings` (`setting_key`, `setting_value`, `setting_type`, `description`, `is_public`) VALUES
('school_name', 'Bujwanga Mixed Secondary School', 'string', 'School name displayed on the website', 1),
('admission_year', '2025', 'string', 'Current admission year', 1),
('max_file_size_mb', '5', 'number', 'Maximum file upload size in MB', 0),
('allowed_file_types', '["pdf","jpg","jpeg","png"]', 'json', 'Allowed file types for uploads', 0),
('sms_enabled', 'true', 'boolean', 'Whether SMS notifications are enabled', 0),
('application_deadline', '2025-12-31', 'string', 'Application submission deadline', 1),
('reporting_date', 'Monday, 8th January 2024', 'string', 'School reporting date for approved students', 1);

-- --------------------------------------------------------

--
-- Insert default admin user (password: admin123)
--

INSERT INTO `users` (`username`, `password_hash`, `email`, `role`) VALUES
('admin', '$2b$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', 'admin@school.com', 'admin');

-- --------------------------------------------------------

--
-- Insert sample KJSEA registrations
--

INSERT INTO `k_jsea_registrations` (`kjsea_number`) VALUES
('35781154001'),
('35781154002'),
('35781154003'),
('35781154004'),
('35781154005'),
('35781154006'),
('35781154007'),
('35781154008'),
('35781154009'),
('35781154010');

-- --------------------------------------------------------

--
-- Create indexes for better performance on existing data
--

-- Index for searching applications by multiple criteria
CREATE INDEX `idx_admission_search` ON `admission_applications` (`admission_status`, `created_at`, `grade9_year`);

-- Index for guardian contact lookups
CREATE INDEX `idx_guardian_lookup` ON `admission_applications` (`guardian_contact`, `guardian_name`);

-- Index for file path lookups
CREATE INDEX `idx_file_paths` ON `admission_applications` (`birth_cert_or_passport_path`, `national_id_path`, `passport_photo_path`);

-- --------------------------------------------------------

--
-- Create views for common queries
--

-- View for application statistics
CREATE VIEW `application_stats` AS
SELECT 
  admission_status,
  COUNT(*) as count,
  DATE(created_at) as application_date
FROM admission_applications 
GROUP BY admission_status, DATE(created_at);

-- View for guardian information
CREATE VIEW `guardian_info` AS
SELECT 
  guardian_name,
  guardian_contact,
  guardian_occupation,
  COUNT(*) as student_count
FROM admission_applications 
GROUP BY guardian_name, guardian_contact, guardian_occupation;

-- --------------------------------------------------------

--
-- Create stored procedures for common operations
--

DELIMITER $$

-- Procedure to update application status with history tracking
CREATE PROCEDURE `UpdateApplicationStatus`(
  IN p_application_id INT,
  IN p_new_status ENUM('pending','approved','rejected','waitlisted'),
  IN p_admin_id INT,
  IN p_comment TEXT
)
BEGIN
  DECLARE v_old_status ENUM('pending','approved','rejected','waitlisted');
  
  -- Get current status
  SELECT admission_status INTO v_old_status 
  FROM admission_applications 
  WHERE id = p_application_id;
  
  -- Update application
  UPDATE admission_applications 
  SET admission_status = p_new_status,
      admin_comment = p_comment,
      reviewed_by = p_admin_id,
      reviewed_at = NOW(),
      updated_at = NOW()
  WHERE id = p_application_id;
  
  -- Insert status history
  INSERT INTO application_status_history 
  (application_id, admin_id, old_status, new_status, comment)
  VALUES (p_application_id, p_admin_id, v_old_status, p_new_status, p_comment);
  
END$$

-- Procedure to get application with all related data
CREATE PROCEDURE `GetApplicationDetails`(IN p_application_id INT)
BEGIN
  SELECT 
    a.*,
    u.username as reviewed_by_name,
    COUNT(ac.id) as comment_count
  FROM admission_applications a
  LEFT JOIN users u ON a.reviewed_by = u.id
  LEFT JOIN admin_comments ac ON a.id = ac.application_id
  WHERE a.id = p_application_id
  GROUP BY a.id;
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Create triggers for data integrity
--

DELIMITER $$

-- Trigger to update KJSEA registration when used
CREATE TRIGGER `after_admission_insert` 
AFTER INSERT ON `admission_applications`
FOR EACH ROW
BEGIN
  UPDATE k_jsea_registrations 
  SET is_used = 1 
  WHERE kjsea_number = NEW.kjsea_number;
END$$

-- Trigger to validate file paths
CREATE TRIGGER `before_admission_update`
BEFORE UPDATE ON `admission_applications`
FOR EACH ROW
BEGIN
  -- Ensure file paths are relative and safe
  IF NEW.birth_cert_or_passport_path IS NOT NULL AND NEW.birth_cert_or_passport_path NOT LIKE 'uploads/%' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid file path format';
  END IF;
  
  IF NEW.national_id_path IS NOT NULL AND NEW.national_id_path NOT LIKE 'uploads/%' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid file path format';
  END IF;
END$$

DELIMITER ;

COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */; 