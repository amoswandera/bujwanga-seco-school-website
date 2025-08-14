import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import mysql from 'mysql2/promise';
import multer from 'multer';
import path from 'path';
import fs from 'fs';
import { createRequire } from 'module';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import bcrypt from 'bcrypt';
import compression from 'compression';
import { authenticateToken, generateToken } from './middleware/auth.js';
import { 
  validateAdmissionApplication, 
  validateKJSEARegistration, 
  validateLogin,
  handleValidationErrors 
} from './middleware/validation.js';

const require = createRequire(import.meta.url);
require('dotenv').config();
const twilio = require('twilio');
const client = twilio(process.env.TWILIO_ACCOUNT_SID, process.env.TWILIO_AUTH_TOKEN);
// Load environment variables
dotenv.config();

const app = express();

// Security middleware
app.use(helmet());
app.use(cors({
  origin: process.env.FRONTEND_URL || 'http://localhost:3000',
  credentials: true
}));
app.use(compression());
app.use(express.json({ limit: process.env.JSON_LIMIT || '10mb' }));
app.use(express.urlencoded({ extended: true, limit: process.env.JSON_LIMIT || '10mb' }));

// Rate limiting
const limiter = rateLimit({
  windowMs: Number(process.env.RATE_LIMIT_WINDOW_MS || 15 * 60 * 1000),
  max: Number(process.env.RATE_LIMIT_MAX || 1000),
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many requests from this IP, please try again later.'
});
app.use(limiter);

// Stricter rate limiting for login attempts
const loginLimiter = rateLimit({
  windowMs: Number(process.env.LOGIN_RATE_LIMIT_WINDOW_MS || 15 * 60 * 1000),
  max: Number(process.env.LOGIN_RATE_LIMIT_MAX || 10),
  standardHeaders: true,
  legacyHeaders: false,
  message: 'Too many login attempts, please try again later.'
});

// Ensure uploads directory exists
const uploadsDir = path.join(process.cwd(), 'uploads');
if (!fs.existsSync(uploadsDir)) {
  fs.mkdirSync(uploadsDir);
}

// Multer setup with file validation
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, uploadsDir);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
    cb(null, uniqueSuffix + '-' + file.originalname);
  }
});

const fileFilter = (req, file, cb) => {
  // Allow only specific file types
  const allowedTypes = ['image/jpeg', 'image/jpg', 'image/png', 'application/pdf'];
  if (allowedTypes.includes(file.mimetype)) {
    cb(null, true);
  } else {
    cb(new Error('Invalid file type. Only JPEG, PNG, and PDF files are allowed.'), false);
  }
};

const upload = multer({ 
  storage,
  fileFilter,
  limits: {
    fileSize: 5 * 1024 * 1024, // 5MB limit
    files: 6 // Maximum 6 files per request
  }
});

// MySQL connection pool
const pool = mysql.createPool({
  host: process.env.DB_HOST,
  port: process.env.DB_PORT,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  waitForConnections: true,
  connectionLimit: Number(process.env.DB_POOL_LIMIT || 20),
  queueLimit: 0
});

// Twilio setup (add your credentials to .env)
const twilioClient = twilio(process.env.TWILIO_ACCOUNT_SID, process.env.TWILIO_AUTH_TOKEN);
const TWILIO_FROM = process.env.TWILIO_FROM;

// Serve uploads directory as static files
app.use('/uploads', express.static('uploads', { maxAge: '7d', etag: true }));

// Health check
app.get('/', (req, res) => {
  res.json({ status: 'API is running', timestamp: new Date().toISOString() });
});

// Admin authentication endpoint
app.post('/admin/login', loginLimiter, validateLogin, handleValidationErrors, async (req, res) => {
  try {
    const { username, password } = req.body;
    
    // In a real application, you would fetch from database
    // For now, using environment variables for admin credentials
    const adminUsername = process.env.ADMIN_USERNAME || 'admin';
    const adminPassword = process.env.ADMIN_PASSWORD || 'admin123';
    
    if (username === adminUsername && password === adminPassword) {
      const user = { id: 1, username, role: 'admin' };
      const token = generateToken(user);
      
      res.json({
        success: true,
        token,
        user: { username, role: 'admin' }
      });
    } else {
      res.status(401).json({ error: 'Invalid credentials' });
    }
  } catch (err) {
    console.error('Login error:', err);
    res.status(500).json({ error: 'Login failed' });
  }
});

// --- Admission Applications ---
app.get('/admission-applications', authenticateToken, async (req, res) => {
  const limit = Math.min(Number(req.query.limit || 50), 200);
  const offset = Math.max(Number(req.query.offset || 0), 0);
  try {
    const [rows] = await pool.query(
      'SELECT * FROM admission_applications ORDER BY created_at DESC LIMIT ? OFFSET ?',
      [limit, offset]
    );
    res.set('Cache-Control', 'private, max-age=30');
  res.json(rows);
  } catch (err) {
    console.error('Database error:', err);
    res.status(500).json({ error: 'Failed to fetch applications' });
  }
});

// Get a single admission application by ID
app.get('/admission-applications/:id', authenticateToken, async (req, res) => {
  const { id } = req.params;
  try {
    const [[app]] = await pool.query('SELECT * FROM admission_applications WHERE id = ?', [id]);
    if (!app) {
      return res.status(404).json({ error: 'Application not found' });
    }
    res.json(app);
  } catch (err) {
    console.error('Database error:', err);
    res.status(500).json({ error: 'Failed to fetch application' });
  }
});

app.post('/admission-applications', 
  upload.fields([
  { name: 'birth_cert_or_passport', maxCount: 1 },
  { name: 'kjsea_result_slip', maxCount: 1 },
  { name: 'birth_cert', maxCount: 1 },
  { name: 'passport_photo', maxCount: 1 },
  { name: 'assessment_results', maxCount: 1 }
  ]), 
  validateAdmissionApplication, 
  handleValidationErrors,
  async (req, res) => {
  try {
    const data = req.body;
    const files = req.files || {};
    const getFilePath = (field) => files[field]?.[0]?.path || null;
      
      // Check for duplicate by KJSEA number only (allow multiple students per guardian)
      const [existing] = await pool.query(
        'SELECT id FROM admission_applications WHERE kjsea_number = ?',
        [data.kjsea_number]
      );
      if (existing.length > 0) {
        return res.status(409).json({ error: 'An application with this KJSEA number already exists.' });
      }

    const appData = {
      full_name: data.full_name,
      kjsea_number: data.kjsea_number,
      religion: data.religion,
      health_condition: data.health_condition,
      grade9_marks: data.grade9_marks,
      grade9_year: data.grade9_year,
      guardian_name: data.guardian_name,
      guardian_contact: data.guardian_contact,
      guardian_occupation: data.guardian_occupation,
      guardian_id_number: data.guardian_id,
      date_of_birth: data.date_of_birth,
      birth_cert_or_passport_path: getFilePath('birth_cert_or_passport'),
      kjsea_result_slip_path: getFilePath('kjsea_result_slip'),
      national_id_path: getFilePath('birth_cert'),
      passport_photo_path: getFilePath('passport_photo'),
      guardian_id_photos_path: getFilePath('birth_cert'), // National ID serves as guardian ID photo
      assessment_results_path: getFilePath('assessment_results'),
      admin_comment: null,
      admission_status: 'pending',
        grade9_mean_grade: data.grade9_mean_grade,
        created_at: new Date()
    };
      
    const [result] = await pool.query(
      `INSERT INTO admission_applications SET ?`,
      [appData]
    );
      
      res.status(201).json({ 
        id: result.insertId, 
        message: 'Application submitted successfully',
        ...appData 
      });
  } catch (err) {
      console.error('Application submission error:', err);
    res.status(500).json({ error: 'Failed to submit application', details: err.message });
    }
  }
);

// PATCH endpoint to update application status/comment and send SMS
app.patch('/admission-applications/:id', authenticateToken, async (req, res) => {
  const { id } = req.params;
  const { admission_status, admin_comment } = req.body;
  const REPORT_DATE = 'Monday, 8th January 2024'; // Set your report date here or use an env variable

  try {
    // Validate status
    const validStatuses = ['pending', 'approved', 'rejected'];
    if (!validStatuses.includes(admission_status)) {
      return res.status(400).json({ error: 'Invalid admission status' });
    }
    
    // Get the student's phone number and name
    const [[app]] = await pool.query('SELECT guardian_contact, full_name FROM admission_applications WHERE id = ?', [id]);
    if (!app) return res.status(404).json({ error: 'Application not found' });
    
    // Update status/comment
    await pool.query(
      'UPDATE admission_applications SET admission_status = ?, admin_comment = ?, updated_at = ? WHERE id = ?',
      [admission_status, admin_comment, new Date(), id]
    );
    
    // Compose SMS
    let message = '';
    if (admission_status === 'approved') {
      message = `Dear Parent/Guardian, your application for ${app.full_name} has been APPROVED. Congratulations! You have secured a place at Bujwanga Mixed Secondary School. Please report to school on ${REPORT_DATE}.`;
    } else if (admission_status === 'rejected') {
      message = `Dear Parent/Guardian, your application for ${app.full_name} has been REJECTED. Please contact the school for more details.`;
    } else if (admin_comment) {
      message = `Dear Parent/Guardian, your application for ${app.full_name} requires more information: ${admin_comment}`;
    }
    
    // Send SMS (non-blocking)
    if (app.guardian_contact && TWILIO_FROM && message) {
      twilioClient.messages.create({
        body: message,
        from: TWILIO_FROM,
        to: app.guardian_contact
      }).catch((smsError) => {
        console.error('SMS sending failed:', smsError);
      });
    }
    
    res.json({ success: true, message: 'Application updated successfully' });
  } catch (err) {
    console.error('Application update error:', err);
    res.status(500).json({ error: 'Failed to update application', details: err.message });
  }
});

// --- KJSEA Registrations ---
app.get('/k-jsea-registrations', async (req, res) => {
  const limit = Math.min(Number(req.query.limit || 50), 200);
  const offset = Math.max(Number(req.query.offset || 0), 0);
  try {
    const [rows] = await pool.query(
      'SELECT * FROM k_jsea_registrations ORDER BY created_at DESC LIMIT ? OFFSET ?',
      [limit, offset]
    );
    res.set('Cache-Control', 'public, max-age=30');
    res.json(rows);
  } catch (err) {
    console.error('Database error:', err);
    res.status(500).json({ error: 'Failed to fetch registrations' });
  }
});

app.post('/k-jsea-registrations', validateKJSEARegistration, handleValidationErrors, async (req, res) => {
  const { kjsea_number } = req.body;
  
  try {
    const [result] = await pool.query(
      `INSERT INTO k_jsea_registrations (kjsea_number, created_at) VALUES (?, ?)`,
      [kjsea_number, new Date()]
    );
    res.status(201).json({ id: result.insertId, kjsea_number, message: 'KJSEA number registered successfully' });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      res.status(409).json({ error: 'KJSEA number already exists' });
    } else {
      console.error('KJSEA registration error:', err);
      res.status(500).json({ error: 'Failed to add registration', details: err.message });
    }
  }
});

app.put('/k-jsea-registrations/:id', authenticateToken, validateKJSEARegistration, handleValidationErrors, async (req, res) => {
  const { id } = req.params;
  const { kjsea_number } = req.body;
  
  try {
    const [result] = await pool.query(
      'UPDATE k_jsea_registrations SET kjsea_number = ?, updated_at = ? WHERE id = ?',
      [kjsea_number, new Date(), id]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ error: 'KJSEA registration not found' });
    }
    res.json({ id, kjsea_number, message: 'KJSEA number updated successfully' });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      res.status(409).json({ error: 'KJSEA number already exists' });
    } else {
      console.error('KJSEA update error:', err);
      res.status(500).json({ error: 'Failed to update registration', details: err.message });
    }
  }
});

app.delete('/k-jsea-registrations/:id', authenticateToken, async (req, res) => {
  const { id } = req.params;
  try {
    const [result] = await pool.query('DELETE FROM k_jsea_registrations WHERE id = ?', [id]);
    if (result.affectedRows === 0) {
      return res.status(404).json({ error: 'KJSEA registration not found' });
    }
    res.json({ success: true, message: 'KJSEA number deleted successfully' });
  } catch (err) {
    console.error('KJSEA deletion error:', err);
    res.status(500).json({ error: 'Failed to delete KJSEA number', details: err.message });
  }
});

// Error handling middleware
app.use((err, req, res, next) => {
  console.error('Unhandled error:', err);
  
  if (err instanceof multer.MulterError) {
    if (err.code === 'LIMIT_FILE_SIZE') {
      return res.status(400).json({ error: 'File too large. Maximum size is 5MB.' });
    }
    if (err.code === 'LIMIT_FILE_COUNT') {
      return res.status(400).json({ error: 'Too many files. Maximum is 6 files.' });
    }
  }
  
  res.status(500).json({ 
    error: 'Internal server error',
    message: process.env.NODE_ENV === 'development' ? err.message : 'Something went wrong'
  });
});

// 404 handler
app.use('*', (req, res) => {
  res.status(404).json({ error: 'Route not found' });
});

// Start server
const PORT = process.env.PORT || 4000;
app.listen(PORT, () => {
  console.log(`Server running on port ${PORT}`);
  console.log(`Environment: ${process.env.NODE_ENV || 'development'}`);
}); 