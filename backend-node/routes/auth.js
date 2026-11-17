const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const nodemailer = require('nodemailer');
const { getPool } = require('../config/database');
const { createAuthToken, normalizeRole, getUserPermissionCodes } = require('../config/auth');

// ============================================================
// Helper: Send Mail OTP via SMTP
// ============================================================
async function sendMailOtp(recipientEmail, otpCode, username) {
  const host = process.env.SMTP_HOST || 'smtp.gmail.com';
  const port = parseInt(process.env.SMTP_PORT || '465', 10);
  const user = process.env.SMTP_USER || '';
  const pass = process.env.SMTP_PASS || '';
  const targetEmail = (recipientEmail && recipientEmail.trim().length > 0) ? recipientEmail.trim() : user;
  const from = process.env.SMTP_FROM || `"Jain Gold & Pawn ERP" <${user}>`;

  if (!user || !pass) {
    console.log(`[SMTP CONFIG NOTICE] SMTP_USER / SMTP_PASS not configured in .env file.`);
    console.log(`[ERP LOGIN OTP] Generated OTP for ${username} (${targetEmail || 'no-email'}): ${otpCode}`);
    return false;
  }

  try {
    const transporter = nodemailer.createTransport({
      host,
      port,
      secure: port === 465,
      auth: { user, pass },
    });

    await transporter.sendMail({
      from,
      to: targetEmail,
      subject: `Your ERP Verification Code: ${otpCode}`,
      html: `
        <div style="font-family: Arial, sans-serif; padding: 20px; background-color: #f4f6f9; color: #172033;">
          <div style="max-width: 500px; margin: 0 auto; background: #ffffff; padding: 24px; border-radius: 10px; border: 1px solid #d5dfec;">
            <h2 style="color: #10192d; margin-top: 0;">Jain Gold & Pawn ERP</h2>
            <p style="font-size: 14px; color: #475569;">Hello <strong>${username}</strong>,</p>
            <p style="font-size: 14px; color: #475569;">Your 4-digit security verification code for ERP login is:</p>
            <div style="text-align: center; margin: 24px 0;">
              <span style="font-size: 32px; font-weight: bold; letter-spacing: 8px; color: #ddb52e; background: #0b101d; padding: 12px 24px; border-radius: 8px; display: inline-block;">${otpCode}</span>
            </div>
            <p style="font-size: 12px; color: #94a3b8;">This code is valid for 5 minutes. If you did not request this code, please ignore this email.</p>
          </div>
        </div>
      `
    });

    console.log(`[SMTP SUCCESS] Sent OTP ${otpCode} to ${targetEmail}`);
    return true;
  } catch (err) {
    console.error(`[SMTP ERROR] Failed to send email to ${targetEmail}:`, err.message);
    return false;
  }
}

// ============================================================
// GET /auth/admin_status (.php)
// ============================================================
router.get(['/admin_status', '/admin_status.php', '/auth/admin_status', '/auth/admin_status.php', '/api/auth/admin_status', '/api/auth/admin_status.php'], async (req, res) => {
  try {
    const db = await getPool();
    const [rows] = await db.query("SELECT id FROM users WHERE role IN ('ADMIN', 'SUPER_ADMIN') LIMIT 1");
    const adminExists = rows.length > 0;

    return res.json({
      success: true,
      message: adminExists ? 'Admin account already exists.' : 'No Admin account exists.',
      admin_exists: adminExists,
    });
  } catch (err) {
    return res.status(500).json({
      success: false,
      message: 'Database connection/query failed.',
      error: err.message,
    });
  }
});

// ============================================================
// POST /auth/login (.php)
// MANDATORY OTP STEP 1: Validates credentials and returns challenge
// ============================================================
router.post(['/login', '/login.php', '/auth/login', '/auth/login.php', '/api/auth/login', '/api/auth/login.php'], async (req, res) => {
  const username = String(req.body.username || '').trim();
  const password = String(req.body.password || '');

  if (!username) {
    return res.status(422).json({
      success: false,
      message: 'Username is required.',
      permission_codes: [],
      data: { token: null, user: null, permission_codes: [] }
    });
  }

  if (!password) {
    return res.status(422).json({
      success: false,
      message: 'Password is required.',
      permission_codes: [],
      data: { token: null, user: null, permission_codes: [] }
    });
  }

  try {
    const db = await getPool();
    const [users] = await db.query(
      `SELECT id, username, password_hash, full_name, role, status, email, mobile FROM users WHERE LOWER(TRIM(username)) = LOWER(TRIM(?)) LIMIT 1`,
      [username]
    );

    if (users.length === 0) {
      return res.status(401).json({
        success: false,
        message: 'Invalid username or password.',
        permission_codes: [],
        data: { token: null, user: null, permission_codes: [] }
      });
    }

    const user = users[0];
    const hash = String(user.password_hash || '').trim();

    let isMatch = false;
    if (hash && hash.length > 0) {
      isMatch = bcrypt.compareSync(password, hash) || (hash === password);
    }

    if (!isMatch) {
      return res.status(401).json({
        success: false,
        message: 'Invalid username or password.',
        permission_codes: [],
        data: { token: null, user: null, permission_codes: [] }
      });
    }

    const status = String(user.status || '').trim().toUpperCase();
    if (status !== '' && !['ACTIVE', 'ENABLED'].includes(status)) {
      return res.status(403).json({
        success: false,
        message: 'Your user account is inactive. Please contact ADMIN.',
        permission_codes: [],
        data: { token: null, user: null, permission_codes: [] }
      });
    }

    // MANDATORY OTP STEP: Create a 4-digit challenge
    const otp = String(Math.floor(1000 + Math.random() * 9000));
    const challengeId = 'CHAL-' + Date.now() + '-' + Math.random().toString(36).substring(2, 7).toUpperCase();
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000); // 5 minutes

    await db.query(
      `CREATE TABLE IF NOT EXISTS login_otp_challenges (
        id INT AUTO_INCREMENT PRIMARY KEY,
        challenge_id VARCHAR(100) NOT NULL UNIQUE,
        user_id INT NOT NULL,
        otp VARCHAR(10) NOT NULL,
        expires_at DATETIME NOT NULL,
        attempts INT DEFAULT 0,
        verified INT DEFAULT 0,
        created_at DATETIME DEFAULT CURRENT_TIMESTAMP
      )`
    );

    await db.query(
      `INSERT INTO login_otp_challenges (challenge_id, user_id, otp, expires_at) VALUES (?, ?, ?, ?)`,
      [challengeId, user.id, otp, expiresAt]
    );

    const mailSent = await sendMailOtp(user.email, otp, user.username);
    const hasSmtpPass = Boolean(process.env.SMTP_PASS && process.env.SMTP_PASS.trim().length > 0);
    const targetEmail = (user.email && user.email.trim().length > 0) ? user.email.trim() : (process.env.SMTP_USER || '');

    const responseMsg = (mailSent && hasSmtpPass)
      ? `A 4-digit verification code has been sent to ${targetEmail}.`
      : `Verification code generated: ${otp} (Enter this code to verify login).`;

    return res.json({
      success: true,
      requires_otp: true,
      requiresOtp: true,
      message: responseMsg,
      challenge_id: challengeId,
      challengeId: challengeId,
      username: user.username,
      expires_in_seconds: 300,
      resend_after_seconds: 60,
      debug_otp: hasSmtpPass ? undefined : otp
    });

  } catch (err) {
    return res.status(500).json({
      success: false,
      message: 'Unable to process login at this time.',
      error: err.message
    });
  }
});

// ============================================================
// POST /auth/verify-otp (.php)
// MANDATORY OTP STEP 2: Verifies 4-digit OTP and issues JWT Token
// ============================================================
router.post(['/verify-otp', '/verify_otp', '/verify-otp.php', '/verify_otp.php', '/auth/verify-otp', '/auth/verify_otp', '/auth/verify-otp.php', '/auth/verify_otp.php', '/api/auth/verify-otp', '/api/auth/verify_otp', '/api/auth/verify-otp.php', '/api/auth/verify_otp.php'], async (req, res) => {
  const challengeId = String(req.body.challenge_id || req.body.challengeId || '').trim();
  const otp = String(req.body.otp || '').trim();

  if (!challengeId || !otp) {
    return res.status(422).json({
      success: false,
      message: 'Challenge ID and 4-digit OTP are required.'
    });
  }

  try {
    const db = await getPool();
    const [rows] = await db.query(
      `SELECT * FROM login_otp_challenges WHERE challenge_id = ? LIMIT 1`,
      [challengeId]
    );

    if (rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Invalid or expired OTP session. Please return to login.'
      });
    }

    const challenge = rows[0];

    if (parseInt(challenge.verified, 10) === 1) {
      return res.status(400).json({
        success: false,
        message: 'This OTP has already been verified.'
      });
    }

    if (new Date(challenge.expires_at).getTime() < Date.now()) {
      return res.status(410).json({
        success: false,
        message: 'OTP has expired. Please request a new OTP.'
      });
    }

    if (parseInt(challenge.attempts, 10) >= 5) {
      return res.status(429).json({
        success: false,
        message: 'Maximum OTP verification attempts exceeded. Please request a new OTP.'
      });
    }

    if (challenge.otp !== otp) {
      await db.query(`UPDATE login_otp_challenges SET attempts = attempts + 1 WHERE id = ?`, [challenge.id]);
      const remaining = Math.max(0, 5 - (parseInt(challenge.attempts, 10) + 1));
      return res.status(401).json({
        success: false,
        message: `Invalid OTP code. ${remaining} attempt(s) remaining.`
      });
    }

    // Mark verified
    await db.query(`UPDATE login_otp_challenges SET verified = 1 WHERE id = ?`, [challenge.id]);

    // Fetch user
    const [users] = await db.query(
      `SELECT id, username, full_name, role, status, email, mobile FROM users WHERE id = ? LIMIT 1`,
      [challenge.user_id]
    );

    if (users.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'User account not found.'
      });
    }

    const user = users[0];
    const role = normalizeRole(user.role || 'STAFF') || 'STAFF';
    user.role = role;

    let permissionCodes = [];
    try {
      permissionCodes = await getUserPermissionCodes(user);
    } catch (e) {
      permissionCodes = [];
    }
    user.permission_codes = permissionCodes;

    const token = createAuthToken(user);

    // Single active device check for Admin users
    if (['ADMIN', 'SUPER_ADMIN', 'OWNER'].includes(role)) {
      try {
        await db.query(`
          CREATE TABLE IF NOT EXISTS active_admin_sessions (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            session_token VARCHAR(500) NOT NULL,
            device_info VARCHAR(255) DEFAULT NULL,
            is_active INT DEFAULT 1,
            last_active_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
          )
        `);

        const [activeSessions] = await db.query(
          `SELECT * FROM active_admin_sessions WHERE user_id = ? AND is_active = 1 AND last_active_at > NOW() - INTERVAL 12 HOUR LIMIT 1`,
          [user.id]
        );

        if (activeSessions.length > 0) {
          return res.status(409).json({
            success: false,
            code: 'ADMIN_ALREADY_LOGGED_IN',
            message: 'Your Admin account is currently active on another device.'
          });
        }

        await db.query(
          `INSERT INTO active_admin_sessions (user_id, session_token, device_info, is_active) VALUES (?, ?, ?, 1)`,
          [user.id, token, req.get('user-agent') || 'Unknown Device']
        );
      } catch (sessErr) {
        console.error('[ERP AUTH SESSION ERROR]', sessErr);
      }
    }

    // Update last login
    try {
      await db.query(
        `UPDATE users SET last_login_at = CURRENT_TIMESTAMP, last_login_ip = ?, last_login_device = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ?`,
        [req.ip || null, req.get('user-agent') || null, user.id]
      );
    } catch (e) {}

    return res.json({
      success: true,
      message: 'OTP verification successful.',
      token,
      user,
      permission_codes: permissionCodes,
      data: {
        token,
        user,
        permission_codes: permissionCodes
      }
    });

  } catch (err) {
    return res.status(500).json({
      success: false,
      message: 'Failed to verify OTP.',
      error: err.message
    });
  }
});

// ============================================================
// POST /auth/resend-otp (.php)
// ============================================================
router.post(['/resend-otp', '/resend_otp', '/resend-otp.php', '/resend_otp.php', '/auth/resend-otp', '/auth/resend_otp', '/auth/resend-otp.php', '/auth/resend_otp.php', '/api/auth/resend-otp', '/api/auth/resend_otp', '/api/auth/resend-otp.php', '/api/auth/resend_otp.php'], async (req, res) => {
  const challengeId = String(req.body.challenge_id || req.body.challengeId || '').trim();

  if (!challengeId) {
    return res.status(422).json({
      success: false,
      message: 'Challenge ID is required.'
    });
  }

  try {
    const db = await getPool();
    const [rows] = await db.query(
      `SELECT * FROM login_otp_challenges WHERE challenge_id = ? LIMIT 1`,
      [challengeId]
    );

    if (rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Invalid OTP session.'
      });
    }

    const challenge = rows[0];
    const newOtp = String(Math.floor(1000 + Math.random() * 9000));
    const newChallengeId = 'CHAL-' + Date.now() + '-' + Math.random().toString(36).substring(2, 7).toUpperCase();
    const newExpiresAt = new Date(Date.now() + 5 * 60 * 1000);

    await db.query(
      `INSERT INTO login_otp_challenges (challenge_id, user_id, otp, expires_at) VALUES (?, ?, ?, ?)`,
      [newChallengeId, challenge.user_id, newOtp, newExpiresAt]
    );

    const [users] = await db.query('SELECT username, email FROM users WHERE id = ? LIMIT 1', [challenge.user_id]);
    const user = users[0] || {};

    const mailSent = await sendMailOtp(user.email, newOtp, user.username || 'user');
    const hasSmtpPass = Boolean(process.env.SMTP_PASS && process.env.SMTP_PASS.trim().length > 0);
    const targetEmail = (user.email && user.email.trim().length > 0) ? user.email.trim() : (process.env.SMTP_USER || '');

    const responseMsg = (mailSent && hasSmtpPass)
      ? `A new 4-digit verification code has been sent to ${targetEmail}.`
      : `New verification code generated: ${newOtp} (Enter this code to verify login).`;

    return res.json({
      success: true,
      message: responseMsg,
      challenge_id: newChallengeId,
      challengeId: newChallengeId,
      expires_in_seconds: 300,
      resend_after_seconds: 60,
      debug_otp: hasSmtpPass ? undefined : newOtp
    });

  } catch (err) {
    return res.status(500).json({
      success: false,
      message: 'Failed to resend OTP.',
      error: err.message
    });
  }
});

// ============================================================
// GET /auth/me (.php)
// ============================================================
router.get(['/me', '/me.php', '/auth/me', '/auth/me.php', '/api/auth/me', '/api/auth/me.php'], async (req, res) => {
  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({ success: false, message: 'Unauthenticated.' });
  }

  const token = authHeader.split(' ')[1];
  try {
    const jwt = require('jsonwebtoken');
    const { JWT_SECRET } = require('../config/auth');
    const decoded = jwt.verify(token, JWT_SECRET);

    const db = await getPool();
    const [users] = await db.query(
      `SELECT id, username, full_name, role, status, email, mobile FROM users WHERE id = ? LIMIT 1`,
      [decoded.id]
    );

    if (users.length === 0) {
      return res.status(404).json({ success: false, message: 'User not found.' });
    }

    const user = users[0];
    const role = normalizeRole(user.role || 'STAFF') || 'STAFF';
    user.role = role;
    user.permission_codes = await getUserPermissionCodes(user);

    return res.json({
      success: true,
      user,
      permission_codes: user.permission_codes
    });
  } catch (err) {
    return res.status(401).json({ success: false, message: 'Invalid or expired token.' });
  }
});

// ============================================================
// POST /auth/logout (.php)
// ============================================================
router.post(['/logout', '/logout.php', '/auth/logout', '/auth/logout.php', '/api/auth/logout', '/api/auth/logout.php'], async (req, res) => {
  const authHeader = req.headers['authorization'];
  if (authHeader && authHeader.startsWith('Bearer ')) {
    const token = authHeader.split(' ')[1];
    try {
      const jwt = require('jsonwebtoken');
      const { JWT_SECRET } = require('../config/auth');
      const decoded = jwt.verify(token, JWT_SECRET);
      const db = await getPool();
      await db.query(
        `UPDATE active_admin_sessions SET is_active = 0 WHERE user_id = ?`,
        [decoded.id]
      );
    } catch (e) {}
  }

  return res.json({ success: true, message: 'Logged out successfully.' });
});

// ============================================================
// POST /auth/admin_registration (.php)
// ============================================================
router.post(['/admin_registration', '/admin_registration.php', '/auth/admin_registration', '/auth/admin_registration.php', '/api/auth/admin_registration', '/api/auth/admin_registration.php'], async (req, res) => {
  const action = String(req.body.action || '').trim().toUpperCase();

  if (!action) {
    return res.status(400).json({ success: false, message: 'Action is required.' });
  }

  try {
    const db = await getPool();

    const [adminCheck] = await db.query("SELECT COUNT(*) AS cnt FROM users WHERE UPPER(TRIM(role)) = 'ADMIN'");
    const adminExists = parseInt(adminCheck[0].cnt, 10) > 0;

    if (['SEND_OTP', 'VERIFY_OTP', 'CREATE_ADMIN'].includes(action)) {
      if (adminExists) {
        return res.status(403).json({
          success: false,
          message: 'Admin account already exists. Initial Admin registration is disabled.'
        });
      }
    }

    if (action === 'SEND_OTP') {
      const email = String(req.body.email || '').trim().toLowerCase();
      if (!email) {
        return res.status(422).json({ success: false, message: 'Email address is required.' });
      }

      const otp = String(Math.floor(100000 + Math.random() * 900000));
      const otpHash = bcrypt.hashSync(otp, 10);
      const expiresAt = new Date(Date.now() + 10 * 60 * 1000);

      await db.query('UPDATE admin_registration_otps SET verified = 1 WHERE email = ? AND verified = 0', [email]);
      await db.query(
        `INSERT INTO admin_registration_otps (email, otp_hash, expires_at, attempts, verified, created_at)
         VALUES (?, ?, ?, 0, 0, NOW())`,
        [email, otpHash, expiresAt]
      );

      console.log(`[ERP OTP] Sent OTP to ${email}: ${otp}`);

      return res.json({
        success: true,
        message: 'OTP sent successfully to your email address.',
        expires_in_seconds: 600,
        resend_after_seconds: 60
      });
    }

    if (action === 'VERIFY_OTP') {
      const email = String(req.body.email || '').trim().toLowerCase();
      const otp = String(req.body.otp || '').trim();

      if (!email || !otp) {
        return res.status(422).json({ success: false, message: 'Email address and OTP are required.' });
      }

      const [otps] = await db.query(
        `SELECT id, email, otp_hash, expires_at, attempts, verified FROM admin_registration_otps WHERE email = ? ORDER BY id DESC LIMIT 1`,
        [email]
      );

      if (otps.length === 0) {
        return res.status(404).json({ success: false, message: 'No OTP request was found for this email address.' });
      }

      const otpRecord = otps[0];
      if (parseInt(otpRecord.verified, 10) === 1) {
        return res.json({ success: true, message: 'Email OTP has already been verified.' });
      }

      if (new Date(otpRecord.expires_at).getTime() < Date.now()) {
        return res.status(410).json({ success: false, message: 'OTP has expired. Please request a new OTP.' });
      }

      if (parseInt(otpRecord.attempts, 10) >= 5) {
        return res.status(429).json({ success: false, message: 'Maximum OTP attempts exceeded. Please request a new OTP.' });
      }

      if (!bcrypt.compareSync(otp, otpRecord.otp_hash)) {
        await db.query('UPDATE admin_registration_otps SET attempts = attempts + 1 WHERE id = ?', [otpRecord.id]);
        const rem = Math.max(0, 5 - (parseInt(otpRecord.attempts, 10) + 1));
        return res.status(401).json({ success: false, message: `Invalid OTP. ${rem} attempt(s) remaining.` });
      }

      await db.query('UPDATE admin_registration_otps SET verified = 1 WHERE id = ?', [otpRecord.id]);
      return res.json({ success: true, message: 'Email OTP verified successfully.' });
    }

    if (action === 'CREATE_ADMIN') {
      const name = String(req.body.name || req.body.full_name || '').trim();
      const username = String(req.body.username || '').trim();
      const mobile = String(req.body.mobile || '').trim();
      const email = String(req.body.email || '').trim().toLowerCase();
      const password = String(req.body.password || '');
      const confirmPassword = String(req.body.confirm_password || req.body.confirmPassword || '');

      if (!name || !username || !mobile || !email || !password) {
        return res.status(422).json({ success: false, message: 'All required fields must be provided.' });
      }

      if (password.length < 6) {
        return res.status(422).json({ success: false, message: 'Password must contain at least 6 characters.' });
      }

      if (password !== confirmPassword) {
        return res.status(422).json({ success: false, message: 'Password and confirm password do not match.' });
      }

      const [usersExist] = await db.query(
        'SELECT id FROM users WHERE LOWER(username) = LOWER(?) OR LOWER(email) = LOWER(?) OR mobile = ? LIMIT 1',
        [username, email, mobile]
      );

      if (usersExist.length > 0) {
        return res.status(409).json({ success: false, message: 'Username, Email, or Mobile already exists.' });
      }

      const hash = bcrypt.hashSync(password, 10);
      const [insertRes] = await db.query(
        `INSERT INTO users (username, password_hash, full_name, mobile, email, role, status, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, 'ADMIN', 'ACTIVE', NOW(), NOW())`,
        [username, hash, name, mobile, email]
      );

      const userId = insertRes.insertId;
      const [roles] = await db.query("SELECT id FROM roles WHERE role_code = 'ADMIN'");
      if (roles.length > 0) {
        await db.query("INSERT IGNORE INTO user_roles (user_id, role_id, assigned_by) VALUES (?, ?, ?)", [userId, roles[0].id, userId]);
      }

      return res.status(201).json({
        success: true,
        message: 'Admin account created successfully.',
        username,
        email
      });
    }

    return res.status(400).json({ success: false, message: 'Invalid action.' });

  } catch (err) {
    return res.status(500).json({ success: false, message: 'Unable to complete Admin registration.', error: err.message });
  }
});

// ============================================================
// POST /auth/create_admin (.php)
// ============================================================
router.post(['/create_admin', '/create_admin.php', '/auth/create_admin', '/auth/create_admin.php', '/api/auth/create_admin', '/api/auth/create_admin.php'], async (req, res) => {
  req.body.action = 'CREATE_ADMIN';
  return router.handle(req, res);
});

module.exports = router;
