-- Check and Fix Guardian ID Field Issue
-- This script first checks what exists, then fixes the issue safely

-- Step 1: Check current table structure
DESCRIBE admission_applications;

-- Step 2: Check if guardian_id_photos_path column exists
SELECT COLUMN_NAME 
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_SCHEMA = 'school_website' 
AND TABLE_NAME = 'admission_applications' 
AND COLUMN_NAME LIKE '%guardian%';

-- Step 3: Check if national_id_path column exists
SELECT COLUMN_NAME 
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_SCHEMA = 'school_website' 
AND TABLE_NAME = 'admission_applications' 
AND COLUMN_NAME LIKE '%national%';

-- Step 4: Show current file path columns
SELECT COLUMN_NAME 
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_SCHEMA = 'school_website' 
AND TABLE_NAME = 'admission_applications' 
AND COLUMN_NAME LIKE '%path%';

-- Step 5: If guardian_id_photos_path exists, copy data and remove it
-- (This will only run if the column exists)
SET @sql = (SELECT 
  CASE 
    WHEN COUNT(*) > 0 THEN 
      'UPDATE admission_applications SET national_id_path = guardian_id_photos_path WHERE national_id_path IS NULL AND guardian_id_photos_path IS NOT NULL;'
    ELSE 
      'SELECT "guardian_id_photos_path column does not exist - skipping data copy" as message;'
  END
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_SCHEMA = 'school_website' 
AND TABLE_NAME = 'admission_applications' 
AND COLUMN_NAME = 'guardian_id_photos_path');

PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- Step 6: Remove guardian_id_photos_path column if it exists
SET @sql = (SELECT 
  CASE 
    WHEN COUNT(*) > 0 THEN 
      'ALTER TABLE admission_applications DROP COLUMN guardian_id_photos_path;'
    ELSE 
      'SELECT "guardian_id_photos_path column does not exist - skipping removal" as message;'
  END
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_SCHEMA = 'school_website' 
AND TABLE_NAME = 'admission_applications' 
AND COLUMN_NAME = 'guardian_id_photos_path');

PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- Step 7: Remove old index if it exists
DROP INDEX IF EXISTS idx_file_paths ON admission_applications;

-- Step 8: Create new individual indexes (only if columns exist)
CREATE INDEX IF NOT EXISTS idx_birth_cert_path ON admission_applications (birth_cert_or_passport_path(100));

CREATE INDEX IF NOT EXISTS idx_national_id_path ON admission_applications (national_id_path(100));

CREATE INDEX IF NOT EXISTS idx_passport_photo_path ON admission_applications (passport_photo_path(100));

-- Step 9: Update column comment for national_id_path
ALTER TABLE admission_applications 
MODIFY COLUMN national_id_path varchar(500) DEFAULT NULL COMMENT 'Guardian National ID document';

-- Step 10: Show final structure
SELECT 'Migration completed successfully!' as status;

-- Step 11: Show final table structure
DESCRIBE admission_applications; 