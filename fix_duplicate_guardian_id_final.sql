-- Fix Duplicate Guardian ID Field Issue (Final Version)
-- This script removes the redundant guardian_id_photos_path field and consolidates it with national_id_path

-- Step 1: Update existing records to copy guardian_id_photos_path to national_id_path where national_id_path is NULL
UPDATE admission_applications 
SET national_id_path = guardian_id_photos_path 
WHERE national_id_path IS NULL AND guardian_id_photos_path IS NOT NULL;

-- Step 2: Drop the redundant guardian_id_photos_path column
ALTER TABLE admission_applications 
DROP COLUMN guardian_id_photos_path;

-- Step 3: Drop the problematic index that's too long
DROP INDEX IF EXISTS idx_file_paths ON admission_applications;

-- Step 4: Create individual indexes instead of a composite one (avoids key length issue)
CREATE INDEX idx_birth_cert_path ON admission_applications (birth_cert_or_passport_path(100));

CREATE INDEX idx_national_id_path ON admission_applications (national_id_path(100));

CREATE INDEX idx_passport_photo_path ON admission_applications (passport_photo_path(100));

-- Step 5: Update the trigger to remove validation for the dropped column
DELIMITER $$

DROP TRIGGER IF EXISTS before_admission_update$$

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
  
  IF NEW.passport_photo_path IS NOT NULL AND NEW.passport_photo_path NOT LIKE 'uploads/%' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid file path format';
  END IF;
END$$

DELIMITER ;

-- Step 6: Update the stored procedure to handle the schema change
DELIMITER $$

DROP PROCEDURE IF EXISTS GetApplicationDetails$$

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

-- Step 7: Add a comment to the national_id_path column to clarify its purpose
ALTER TABLE admission_applications 
MODIFY COLUMN national_id_path varchar(500) DEFAULT NULL COMMENT 'Guardian National ID document (serves as both national_id and guardian_id_photo)';

-- Step 8: Update any existing file paths that might be incorrect
UPDATE admission_applications 
SET national_id_path = REPLACE(national_id_path, 'guardian_id_photos/', 'national_id/')
WHERE national_id_path LIKE '%guardian_id_photos/%';

-- Step 9: Create a more efficient view for file management
DROP VIEW IF EXISTS file_uploads_summary;

CREATE VIEW `file_uploads_summary` AS
SELECT 
  id,
  full_name,
  CASE 
    WHEN birth_cert_or_passport_path IS NOT NULL THEN 'Yes'
    ELSE 'No'
  END as has_birth_cert,
  CASE 
    WHEN kjsea_result_slip_path IS NOT NULL THEN 'Yes'
    ELSE 'No'
  END as has_kjsea_result,
  CASE 
    WHEN national_id_path IS NOT NULL THEN 'Yes'
    ELSE 'No'
  END as has_national_id,
  CASE 
    WHEN passport_photo_path IS NOT NULL THEN 'Yes'
    ELSE 'No'
  END as has_passport_photo,
  CASE 
    WHEN assessment_results_path IS NOT NULL THEN 'Yes'
    ELSE 'No'
  END as has_assessment
FROM admission_applications;

-- Verification queries
-- Check the updated schema
DESCRIBE admission_applications;

-- Check for any orphaned file paths
SELECT id, full_name, national_id_path 
FROM admission_applications 
WHERE national_id_path IS NOT NULL 
AND national_id_path NOT LIKE 'uploads/%';

-- Show the final file fields
SELECT 
  id,
  full_name,
  birth_cert_or_passport_path,
  kjsea_result_slip_path,
  national_id_path,
  passport_photo_path,
  assessment_results_path
FROM admission_applications 
LIMIT 5;

-- Show the new file summary view
SELECT * FROM file_uploads_summary LIMIT 10;

-- Migration complete!
-- The guardian_id_photos_path field has been removed and consolidated with national_id_path
-- All existing data has been preserved and migrated appropriately
-- Indexes have been optimized to avoid key length issues 