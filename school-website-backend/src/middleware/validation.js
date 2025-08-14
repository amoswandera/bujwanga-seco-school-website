import { body, validationResult } from 'express-validator';

export const validateAdmissionApplication = [
  body('full_name')
    .trim()
    .isLength({ min: 2, max: 100 })
    .withMessage('Full name must be between 2 and 100 characters')
    .matches(/^[a-zA-Z\s.'-]+$/)
    .withMessage("Full name can only contain letters, spaces, periods, hyphens, and apostrophes"),
  
  body('kjsea_number')
    .optional()
    .trim()
    .isLength({ min: 5, max: 20 })
    .withMessage('KJSEA number must be between 5 and 20 characters'),
  
  body('religion')
    .optional()
    .trim()
    .isLength({ max: 50 })
    .withMessage('Religion must be less than 50 characters'),
  
  body('health_condition')
    .optional()
    .trim()
    .isLength({ max: 500 })
    .withMessage('Health condition must be less than 500 characters'),
  
  body('grade9_marks')
    .optional()
    .trim()
    .isLength({ max: 20 })
    .withMessage('Grade 9 marks must be less than 20 characters'),
  
  body('grade9_year')
    .optional()
    .isInt({ min: 1900, max: new Date().getFullYear() })
    .withMessage('Grade 9 year must be a valid year'),
  
  body('guardian_name')
    .trim()
    .isLength({ min: 2, max: 100 })
    .withMessage('Guardian name must be between 2 and 100 characters')
    .matches(/^[a-zA-Z\s.'-]+$/)
    .withMessage("Guardian name can only contain letters, spaces, periods, hyphens, and apostrophes"),
  
  body('guardian_contact')
    .trim()
    .matches(/^\+?[\d\s\-\(\)]+$/)
    .withMessage('Guardian contact must be a valid phone number'),
  
  body('guardian_occupation')
    .optional()
    .trim()
    .isLength({ max: 100 })
    .withMessage('Guardian occupation must be less than 100 characters'),
  
  body('guardian_id')
    .trim()
    .isLength({ min: 5, max: 50 })
    .withMessage('Guardian ID Number must be between 5 and 50 characters'),
  
  body('date_of_birth')
    .isISO8601()
    .withMessage('Date of birth must be a valid date'),
  
  body('grade9_mean_grade')
    .optional()
    .trim()
    .isLength({ max: 10 })
    .withMessage('Grade 9 mean grade must be less than 10 characters'),
];

export const validateKJSEARegistration = [
  body('kjsea_number')
    .trim()
    .isLength({ min: 5, max: 20 })
    .withMessage('KJSEA number must be between 5 and 20 characters')
    .matches(/^[A-Z0-9]+$/)
    .withMessage('KJSEA number can only contain uppercase letters and numbers'),
];

export const validateLogin = [
  body('username')
    .trim()
    .isLength({ min: 3, max: 50 })
    .withMessage('Username must be between 3 and 50 characters'),
  
  body('password')
    .isLength({ min: 6 })
    .withMessage('Password must be at least 6 characters long'),
];

export const handleValidationErrors = (req, res, next) => {
  const errors = validationResult(req);
  if (!errors.isEmpty()) {
    return res.status(400).json({
      error: 'Validation failed',
      details: errors.array()
    });
  }
  next();
}; 