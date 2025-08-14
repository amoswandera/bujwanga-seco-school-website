-- Simple Safe Fix for Guardian ID Field Issue
-- This script uses basic commands to avoid permission issues

-- Step 1: Show current table structure
DESCRIBE admission_applications;

-- Step 2: Try to remove the problematic index (ignore if it doesn't exist)
DROP INDEX IF EXISTS idx_file_paths ON admission_applications;

-- Step 3: Create new indexes for better performance
CREATE INDEX idx_birth_cert_path ON admission_applications (birth_cert_or_passport_path(100));

CREATE INDEX idx_national_id_path ON admission_applications (national_id_path(100));

CREATE INDEX idx_passport_photo_path ON admission_applications (passport_photo_path(100));

-- Step 4: Update the national_id_path column comment
ALTER TABLE admission_applications 
MODIFY COLUMN national_id_path varchar(500) DEFAULT NULL COMMENT 'Guardian National ID document';

-- Step 5: Show success message
SELECT 'Guardian ID field fix completed successfully!' as status;

-- Step 6: Show final table structure
DESCRIBE admission_applications;

-- Step 7: Show sample data to verify
SELECT 
  id,
  full_name,
  national_id_path,
  created_at
FROM admission_applications 
LIMIT 5; 