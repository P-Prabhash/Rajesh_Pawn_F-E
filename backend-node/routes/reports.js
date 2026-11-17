const express = require('express');
const router = express.Router();
const { getPool } = require('../config/database');
const { requirePermission } = require('../middleware/authMiddleware');

// ============================================================
// GET /reports/summary (.php)
// ============================================================
router.get(['/summary', '/summary.php'], requirePermission('report.view'), async (req, res) => {
  const startDate = String(req.query.start_date || '').trim();
  const endDate = String(req.query.end_date || '').trim();

  try {
    const db = await getPool();

    let dateLoanFilter = '';
    let datePmtFilter = '';
    const loanParams = [];
    const pmtParams = [];

    if (startDate && endDate) {
      dateLoanFilter = ' WHERE opened_date BETWEEN ? AND ?';
      datePmtFilter = ' WHERE DATE(payment_date) BETWEEN ? AND ?';
      loanParams.push(startDate, endDate);
      pmtParams.push(startDate, endDate);
    } else if (startDate) {
      dateLoanFilter = ' WHERE opened_date >= ?';
      datePmtFilter = ' WHERE DATE(payment_date) >= ?';
      loanParams.push(startDate);
      pmtParams.push(startDate);
    } else if (endDate) {
      dateLoanFilter = ' WHERE opened_date <= ?';
      datePmtFilter = ' WHERE DATE(payment_date) <= ?';
      loanParams.push(endDate);
      pmtParams.push(endDate);
    }

    // 1. Loan Disbursement Breakdown (by loan_type)
    const [loansSummary] = await db.query(`
      SELECT
        loan_type,
        COUNT(*) AS loan_count,
        COALESCE(SUM(principal_amount), 0) AS total_principal,
        COALESCE(SUM(remaining_balance), 0) AS total_remaining
      FROM loans
      ${dateLoanFilter}
      GROUP BY loan_type
      ORDER BY total_principal DESC
    `, loanParams);

    // 2. Collections by Payment Mode & Payment Type
    const [paymentsSummary] = await db.query(`
      SELECT
        payment_mode,
        payment_type,
        COUNT(*) AS payment_count,
        COALESCE(SUM(COALESCE(total_received, amount)), 0) AS total_amount
      FROM payments
      ${datePmtFilter}
      GROUP BY payment_mode, payment_type
      ORDER BY total_amount DESC
    `, pmtParams);

    // 3. Gold Collateral Inventory Status
    const [goldInventory] = await db.query(`
      SELECT
        status,
        COUNT(*) AS count,
        COALESCE(SUM(weight), 0) AS total_weight
      FROM gold_items
      GROUP BY status
      ORDER BY count DESC
    `);

    // 4. Top Outstanding Borrowers
    const [topBorrowers] = await db.query(`
      SELECT
        c.id,
        c.name,
        c.customer_code,
        c.mobile,
        COALESCE(SUM(l.remaining_balance), 0) AS total_outstanding
      FROM customers c
      JOIN loans l ON l.customer_id = c.id
      WHERE l.status != 'CLOSED' AND l.remaining_balance > 0
      GROUP BY c.id
      ORDER BY total_outstanding DESC
      LIMIT 10
    `);

    // Overall summary metrics
    const [loansAgg] = await db.query(`
      SELECT
        COUNT(*) AS total_loans,
        COALESCE(SUM(principal_amount), 0) AS total_principal,
        COALESCE(SUM(total_interest + manual_final_interest), 0) AS total_interest,
        COALESCE(SUM(remaining_balance), 0) AS total_outstanding
      FROM loans ${dateLoanFilter}
    `, loanParams);

    const [pmtsAgg] = await db.query(`
      SELECT
        COUNT(*) AS total_payments,
        COALESCE(SUM(COALESCE(total_received, amount)), 0) AS total_collected
      FROM payments ${datePmtFilter}
    `, pmtParams);

    const [relAgg] = await db.query(`
      SELECT
        COUNT(*) AS total_releases,
        COALESCE(SUM(total_weight_released), 0) AS total_released_weight
      FROM partial_releases
    `);

    return res.json({
      success: true,
      data: {
        loans_summary: loansSummary.map(row => ({
          loan_type: row.loan_type,
          loan_count: parseInt(row.loan_count || '0', 10),
          total_principal: parseFloat(row.total_principal || '0'),
          total_remaining: parseFloat(row.total_remaining || '0')
        })),
        payments_summary: paymentsSummary.map(row => ({
          payment_mode: row.payment_mode,
          payment_type: row.payment_type,
          payment_count: parseInt(row.payment_count || '0', 10),
          total_amount: parseFloat(row.total_amount || '0')
        })),
        gold_inventory: goldInventory.map(row => ({
          status: row.status,
          count: parseInt(row.count || '0', 10),
          total_weight: parseFloat(row.total_weight || '0')
        })),
        top_outstanding_customers: topBorrowers.map(row => ({
          id: row.id,
          name: row.name,
          customer_code: row.customer_code,
          mobile: row.mobile,
          total_outstanding: parseFloat(row.total_outstanding || '0')
        })),
        summary: {
          total_loans: parseInt(loansAgg[0].total_loans || '0', 10),
          total_principal: parseFloat(loansAgg[0].total_principal || '0'),
          total_interest: parseFloat(loansAgg[0].total_interest || '0'),
          total_outstanding: parseFloat(loansAgg[0].total_outstanding || '0'),
          total_payments: parseInt(pmtsAgg[0].total_payments || '0', 10),
          total_collected: parseFloat(pmtsAgg[0].total_collected || '0'),
          total_releases: parseInt(relAgg[0].total_releases || '0', 10),
          total_released_weight: parseFloat(relAgg[0].total_released_weight || '0')
        }
      }
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to load report summary.', error: err.message });
  }
});

// ============================================================
// GET /reports/staff-list (.php)
// ============================================================
router.get(['/staff-list', '/staff-list.php'], requirePermission('report.view'), async (req, res) => {
  try {
    const db = await getPool();
    const [users] = await db.query(`
      SELECT id, username, full_name, employee_id, role, status
      FROM users
      ORDER BY id ASC
    `);

    const staffList = [
      { id: 'ALL', name: 'All Staff', role: '' },
      ...users.map(u => ({
        id: u.employee_id || `STF-00${u.id}`,
        name: u.full_name || u.username,
        role: u.role || 'Staff',
      }))
    ];

    return res.json({
      success: true,
      data: staffList
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to load staff list.', error: err.message });
  }
});

// ============================================================
// GET /reports/central-ledger (.php)
// ============================================================
router.get(['/central-ledger', '/central-ledger.php'], requirePermission('report.view'), async (req, res) => {
  const search = String(req.query.search || '').trim();
  const staffId = String(req.query.staffId || req.query.staff_id || 'ALL').trim();
  const moduleName = String(req.query.moduleName || req.query.module || 'ALL').trim();
  const eventType = String(req.query.eventType || req.query.event_type || req.query.type || 'ALL').trim().toUpperCase();
  const fromDate = String(req.query.fromDate || req.query.from_date || req.query.start_date || '').trim();
  const toDate = String(req.query.toDate || req.query.to_date || req.query.end_date || '').trim();
  const sort = String(req.query.sort || 'latest').trim().toLowerCase();
  const page = Math.max(1, parseInt(req.query.page || '1', 10));
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '20', 10)));
  const offset = (page - 1) * limit;

  try {
    const db = await getPool();

    const unionSql = `
      SELECT
        CONCAT('TXN-CUST-', c.id) AS transaction_code,
        c.id AS original_record_id,
        'Customers' AS module_name,
        'CUSTOMER_CREATED' AS transaction_type,
        0.00 AS amount,
        0.000 AS weight,
        c.customer_code AS reference_id,
        DATE(c.created_at) AS date,
        TIME(c.created_at) AS time,
        'Admin' AS created_by,
        CONCAT('Customer ', c.name, ' (', c.customer_code, ') registered') AS remarks,
        c.created_at,
        c.id AS customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        0 AS loan_id,
        '-' AS loan_no,
        '' AS loan_type,
        'ACTIVE' AS loan_status,
        'CASH' AS payment_mode
      FROM customers c

      UNION ALL

      SELECT
        CONCAT('TXN-GOLD-', g.id) AS transaction_code,
        g.id AS original_record_id,
        'Gold' AS module_name,
        'GOLD_ITEM_ADDED' AS transaction_type,
        0.00 AS amount,
        g.weight AS weight,
        CONCAT('GOLD-', g.id) AS reference_id,
        DATE(g.created_at) AS date,
        TIME(g.created_at) AS time,
        'Admin' AS created_by,
        CONCAT('Gold item ', g.item_name, ' (', g.purity, ', ', g.weight, 'g) added') AS remarks,
        g.created_at,
        g.customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        0 AS loan_id,
        '-' AS loan_no,
        '' AS loan_type,
        g.status AS loan_status,
        'CASH' AS payment_mode
      FROM gold_items g
      JOIN customers c ON g.customer_id = c.id

      UNION ALL

      SELECT
        CONCAT('TXN-LOAN-', l.id) AS transaction_code,
        l.id AS original_record_id,
        'Loans' AS module_name,
        IF(l.loan_type = 'EXISTING_LOAN', 'EXISTING_LOAN_CREATED', IF(l.loan_type = 'ADDITIONAL_LOAN', 'ADDITIONAL_LOAN', 'LOAN_CREATED')) AS transaction_type,
        l.principal_amount AS amount,
        0.000 AS weight,
        l.loan_no AS reference_id,
        l.opened_date AS date,
        '10:00:00' AS time,
        'Admin' AS created_by,
        CONCAT('Pawn Loan ', l.loan_no, ' created for Rs ', l.principal_amount) AS remarks,
        l.created_at,
        l.customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        l.id AS loan_id,
        l.loan_no,
        l.loan_type,
        l.status AS loan_status,
        'CASH' AS payment_mode
      FROM loans l
      JOIN customers c ON l.customer_id = c.id

      UNION ALL

      SELECT
        CONCAT('TXN-CLOSE-', l.id) AS transaction_code,
        l.id AS original_record_id,
        'Loans' AS module_name,
        'LOAN_CLOSED' AS transaction_type,
        l.total_paid AS amount,
        0.000 AS weight,
        l.loan_no AS reference_id,
        COALESCE(l.closed_date, DATE(l.updated_at)) AS date,
        '17:00:00' AS time,
        'Admin' AS created_by,
        CONCAT('Pawn Loan ', l.loan_no, ' settled and closed') AS remarks,
        l.updated_at AS created_at,
        l.customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        l.id AS loan_id,
        l.loan_no,
        l.loan_type,
        l.status AS loan_status,
        'CASH' AS payment_mode
      FROM loans l
      JOIN customers c ON l.customer_id = c.id
      WHERE l.status = 'CLOSED'

      UNION ALL

      SELECT
        CONCAT('TXN-PMT-', p.id) AS transaction_code,
        p.id AS original_record_id,
        'Payments' AS module_name,
        IF(p.payment_type = 'PARTIAL', 'PARTIAL_PAYMENT', IF(p.payment_type = 'FINAL_SETTLEMENT', 'FINAL_SETTLEMENT', 'PAYMENT')) AS transaction_type,
        p.amount,
        0.000 AS weight,
        p.receipt_no AS reference_id,
        p.payment_date AS date,
        p.payment_time AS time,
        COALESCE(p.created_by, 'Admin') AS created_by,
        CONCAT('Payment of Rs ', p.amount, ' received via ', p.payment_mode, ' (Receipt ', p.receipt_no, ')') AS remarks,
        p.created_at,
        p.customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        p.loan_id,
        l.loan_no,
        l.loan_type,
        l.status AS loan_status,
        p.payment_mode
      FROM payments p
      JOIN customers c ON p.customer_id = c.id
      JOIN loans l ON p.loan_id = l.id

      UNION ALL

      SELECT
        CONCAT('TXN-REL-', r.id) AS transaction_code,
        r.id AS original_record_id,
        'Releases' AS module_name,
        'PARTIAL_RELEASE' AS transaction_type,
        0.00 AS amount,
        r.total_weight_released AS weight,
        r.release_no AS reference_id,
        r.release_date AS date,
        r.release_time AS time,
        COALESCE(r.created_by, 'Admin') AS created_by,
        CONCAT('Gold release of ', r.total_weight_released, 'g processed (Release No ', r.release_no, ')') AS remarks,
        r.created_at,
        r.customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        r.loan_id,
        l.loan_no,
        l.loan_type,
        l.status AS loan_status,
        'CASH' AS payment_mode
      FROM partial_releases r
      JOIN customers c ON r.customer_id = c.id
      JOIN loans l ON r.loan_id = l.id

      UNION ALL

      SELECT
        CONCAT('TXN-RCPT-', r.id) AS transaction_code,
        r.id AS original_record_id,
        'Receipts' AS module_name,
        CONCAT(r.receipt_type, '_RECEIPT') AS transaction_type,
        0.00 AS amount,
        0.000 AS weight,
        r.receipt_no AS reference_id,
        DATE(r.generated_at) AS date,
        TIME(r.generated_at) AS time,
        'Admin' AS created_by,
        CONCAT('Official A4 Receipt ', r.receipt_no, ' (', r.receipt_type, ') generated') AS remarks,
        r.generated_at AS created_at,
        r.customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        r.loan_id,
        l.loan_no,
        l.loan_type,
        l.status AS loan_status,
        'CASH' AS payment_mode
      FROM receipts r
      JOIN customers c ON r.customer_id = c.id
      JOIN loans l ON r.loan_id = l.id

      UNION ALL

      SELECT
        CONCAT('TXN-USER-', u.id) AS transaction_code,
        u.id AS original_record_id,
        'User Management' AS module_name,
        'USER_CREATED' AS transaction_type,
        0.00 AS amount,
        0.000 AS weight,
        COALESCE(u.employee_id, CONCAT('USER-', u.id)) AS reference_id,
        DATE(u.created_at) AS date,
        TIME(u.created_at) AS time,
        'Admin' AS created_by,
        CONCAT('Staff user ', u.full_name, ' (', u.role, ') registered') AS remarks,
        u.created_at,
        0 AS customer_id,
        'System Staff Account' AS customer_name,
        u.employee_id AS customer_code,
        u.mobile AS customer_mobile,
        0 AS loan_id,
        '-' AS loan_no,
        '' AS loan_type,
        u.status AS loan_status,
        'CASH' AS payment_mode
      FROM users u

      UNION ALL

      SELECT
        t.transaction_code,
        t.id AS original_record_id,
        'Loans' AS module_name,
        t.transaction_type,
        t.amount,
        t.weight,
        t.reference_id,
        t.date,
        t.time,
        t.created_by,
        t.remarks,
        t.created_at,
        t.customer_id,
        c.name AS customer_name,
        c.customer_code,
        c.mobile AS customer_mobile,
        t.loan_id,
        COALESCE(l.loan_no, '-') AS loan_no,
        COALESCE(l.loan_type, '') AS loan_type,
        COALESCE(l.status, 'ACTIVE') AS loan_status,
        'CASH' AS payment_mode
      FROM loan_transactions t
      LEFT JOIN customers c ON t.customer_id = c.id
      LEFT JOIN loans l ON t.loan_id = l.id
    `;

    let whereClause = ' WHERE 1=1';
    const params = [];

    // Search filter
    if (search) {
      whereClause += ` AND (
        t.transaction_code LIKE ? OR
        t.loan_no LIKE ? OR
        t.customer_name LIKE ? OR
        t.customer_code LIKE ? OR
        t.customer_mobile LIKE ? OR
        t.created_by LIKE ? OR
        t.module_name LIKE ? OR
        t.remarks LIKE ?
      )`;
      const term = `%${search}%`;
      params.push(term, term, term, term, term, term, term, term);
    }

    // Module Filter
    if (moduleName && moduleName !== 'ALL' && moduleName !== 'all') {
      whereClause += ` AND UPPER(t.module_name) = ?`;
      params.push(moduleName.toUpperCase());
    }

    // Staff Filter
    if (staffId && staffId !== 'ALL' && staffId !== 'all') {
      if (staffId === 'ADM-001' || staffId.toLowerCase().includes('admin')) {
        whereClause += ` AND (t.created_by LIKE '%Admin%' OR t.created_by LIKE '%ADM%')`;
      } else {
        whereClause += ` AND (t.created_by LIKE ? OR t.created_by LIKE ?)`;
        params.push(`%${staffId}%`, `%${staffId.replace('STF-00', '').replace('STF-0', '')}%`);
      }
    }

    // Event Type Filter
    if (eventType && eventType !== 'ALL' && eventType !== 'all') {
      whereClause += ` AND UPPER(t.transaction_type) = ?`;
      params.push(eventType);
    }

    // Date Range Filter
    if (fromDate && toDate) {
      whereClause += ` AND DATE(t.date) BETWEEN ? AND ?`;
      params.push(fromDate, toDate);
    } else if (fromDate) {
      whereClause += ` AND DATE(t.date) >= ?`;
      params.push(fromDate);
    } else if (toDate) {
      whereClause += ` AND DATE(t.date) <= ?`;
      params.push(toDate);
    }

    // Order By
    let orderBy = 'ORDER BY t.created_at DESC, t.transaction_code DESC';
    if (sort === 'oldest') {
      orderBy = 'ORDER BY t.created_at ASC, t.transaction_code ASC';
    } else if (sort === 'amount_high') {
      orderBy = 'ORDER BY t.amount DESC, t.created_at DESC';
    } else if (sort === 'amount_low') {
      orderBy = 'ORDER BY t.amount ASC, t.created_at DESC';
    }

    // 1. Total Records Count
    const countSql = `SELECT COUNT(*) AS total FROM (${unionSql}) t ${whereClause}`;
    const [countRows] = await db.query(countSql, params);
    const totalRecords = parseInt(countRows[0]?.total || '0', 10);
    const totalPages = Math.ceil(totalRecords / limit);

    // 2. Fetch Transactions Page
    const dataSql = `SELECT * FROM (${unionSql}) t ${whereClause} ${orderBy} LIMIT ? OFFSET ?`;
    const dataParams = [...params, limit, offset];
    const [txRows] = await db.query(dataSql, dataParams);

    // 3. Dynamic Summary Metrics
    let summaryDateWhere = '';
    const summaryParams = [];
    if (fromDate && toDate) {
      summaryDateWhere = ' WHERE DATE(created_at) BETWEEN ? AND ?';
      summaryParams.push(fromDate, toDate);
    } else if (fromDate) {
      summaryDateWhere = ' WHERE DATE(created_at) >= ?';
      summaryParams.push(fromDate);
    } else if (toDate) {
      summaryDateWhere = ' WHERE DATE(created_at) <= ?';
      summaryParams.push(toDate);
    }

    const [staffCountRows] = await db.query("SELECT COUNT(*) AS total FROM users WHERE status = 'ACTIVE'");
    const activeStaff = parseInt(staffCountRows[0]?.total || '0', 10);

    const custDateWhere = summaryDateWhere ? ` WHERE DATE(created_at) BETWEEN ? AND ?` : '';
    const [custAgg] = await db.query(`SELECT COUNT(*) AS total FROM customers ${custDateWhere}`, summaryParams);
    const customersCreated = parseInt(custAgg[0]?.total || '0', 10);

    const loanDateWhere = summaryDateWhere ? ` WHERE DATE(opened_date) BETWEEN ? AND ?` : '';
    const [loanAgg] = await db.query(`
      SELECT
        COUNT(*) AS loans_created,
        COALESCE(SUM(principal_amount), 0) AS amount_disbursed
      FROM loans ${loanDateWhere}
    `, summaryParams);
    const loansCreated = parseInt(loanAgg[0]?.loans_created || '0', 10);
    const amountDisbursed = parseFloat(loanAgg[0]?.amount_disbursed || '0');

    const closedDateWhere = summaryDateWhere ? `${summaryDateWhere} AND status = 'CLOSED'` : " WHERE status = 'CLOSED'";
    const [closedAgg] = await db.query(`SELECT COUNT(*) AS total FROM loans ${closedDateWhere}`, summaryParams);
    const loansClosed = parseInt(closedAgg[0]?.total || '0', 10);

    const pmtDateWhere = summaryDateWhere ? ` WHERE DATE(payment_date) BETWEEN ? AND ?` : '';
    const [pmtAgg] = await db.query(`SELECT COALESCE(SUM(amount), 0) AS total FROM payments ${pmtDateWhere}`, summaryParams);
    const totalCollection = parseFloat(pmtAgg[0]?.total || '0');

    return res.json({
      success: true,
      data: {
        transactions: txRows,
        pagination: {
          page,
          limit,
          totalRecords,
          totalPages,
        },
        summary: {
          activeStaff,
          customersCreated,
          loansCreated,
          loansClosed,
          amountDisbursed,
          totalCollection,
        }
      }
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to load central ledger.', error: err.message });
  }
});

module.exports = router;
