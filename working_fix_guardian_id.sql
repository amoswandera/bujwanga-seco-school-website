-- Working Fix for Duplicate Guardian ID Field
-- Copy and paste this entire script into phpMyAdmin SQL tab

-- Step 1: Copy data from guardian_id_photos_path to national_id_path
UPDATE admission_applications 
SET national_id_path = guardian_id_photos_path 
WHERE national_id_path IS NULL AND guardian_id_photos_path IS NOT NULL;

-- Step 2: Remove the duplicate column
ALTER TABLE admission_applications 
DROP COLUMN guardian_id_photos_path;

-- Step 3: Remove old index if it exists
DROP INDEX IF EXISTS idx_file_paths ON admission_applications;

-- Step 4: Create new individual indexes
CREATE INDEX idx_birth_cert_path ON admission_applications (birth_cert_or_passport_path(100));

CREATE INDEX idx_national_id_path ON admission_applications (national_id_path(100));

CREATE INDEX idx_passport_photo_path ON admission_applications (passport_photo_path(100));

-- Step 5: Update column comment
ALTER TABLE admission_applications 
MODIFY COLUMN national_id_path varchar(500) DEFAULT NULL COMMENT 'Guardian National ID document';

-- Step 6: Fix any incorrect file paths
UPDATE admission_applications 
SET national_id_path = REPLACE(national_id_path, 'guardian_id_photos/', 'national_id/')
WHERE national_id_path LIKE '%guardian_id_photos/%';

-- Step 7: Show results
SELECT 'Migration completed successfully!' as status;

-- Step 8: Verify the changes
DESCRIBE admission_applications; 