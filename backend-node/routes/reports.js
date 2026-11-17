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
  const eventType = String(req.query.eventType || req.query.event_type || req.query.type || 'ALL').trim().toUpperCase();
  const fromDate = String(req.query.fromDate || req.query.from_date || req.query.start_date || '').trim();
  const toDate = String(req.query.toDate || req.query.to_date || req.query.end_date || '').trim();
  const page = Math.max(1, parseInt(req.query.page || '1', 10));
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit || '20', 10)));
  const offset = (page - 1) * limit;

  try {
    const db = await getPool();

    let whereClause = ' WHERE 1=1';
    const params = [];

    // Search filter
    if (search) {
      whereClause += ` AND (
        t.transaction_code LIKE ? OR
        l.loan_no LIKE ? OR
        c.name LIKE ? OR
        c.customer_code LIKE ? OR
        c.mobile LIKE ? OR
        t.created_by LIKE ? OR
        t.remarks LIKE ?
      )`;
      const term = `%${search}%`;
      params.push(term, term, term, term, term, term, term);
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

    // 1. Total Records Count
    const countSql = `
      SELECT COUNT(*) AS total
      FROM loan_transactions t
      LEFT JOIN customers c ON t.customer_id = c.id
      LEFT JOIN loans l ON t.loan_id = l.id
      ${whereClause}
    `;
    const [countRows] = await db.query(countSql, params);
    const totalRecords = parseInt(countRows[0]?.total || '0', 10);
    const totalPages = Math.ceil(totalRecords / limit);

    // 2. Fetch Transactions Page
    const dataSql = `
      SELECT t.*,
             c.name AS customer_name,
             c.customer_code,
             c.mobile AS customer_mobile,
             l.loan_no,
             l.loan_type,
             l.status AS loan_status
      FROM loan_transactions t
      LEFT JOIN customers c ON t.customer_id = c.id
      LEFT JOIN loans l ON t.loan_id = l.id
      ${whereClause}
      ORDER BY t.id DESC
      LIMIT ? OFFSET ?
    `;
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
