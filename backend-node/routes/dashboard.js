const express = require('express');
const router = express.Router();
const { getPool } = require('../config/database');
const { requirePermission } = require('../middleware/authMiddleware');

// ============================================================
// Helper: Format Date to YYYY-MM-DD
// ============================================================
function formatDate(d) {
  const yyyy = d.getFullYear();
  const mm = String(d.getMonth() + 1).padStart(2, '0');
  const dd = String(d.getDate()).padStart(2, '0');
  return `${yyyy}-${mm}-${dd}`;
}

// ============================================================
// GET /dashboard/summary (.php)
// ============================================================
router.get(['/summary', '/summary.php', '/overview'], requirePermission('dashboard.view'), async (req, res) => {
  let startDate = String(req.query.start_date || req.query.fromDate || req.query.startDate || '').trim();
  let endDate = String(req.query.end_date || req.query.toDate || req.query.endDate || '').trim();
  let type = String(req.query.type || '').trim().toLowerCase();

  const now = new Date();

  // Calculate preset ranges ONLY if start/end dates are missing
  if ((!startDate || !endDate) && type && type !== 'custom') {
    if (type === 'today') {
      startDate = formatDate(now);
      endDate = formatDate(now);
    } else if (type === 'yesterday') {
      const yest = new Date(now);
      yest.setDate(yest.getDate() - 1);
      startDate = formatDate(yest);
      endDate = formatDate(yest);
    } else if (type === 'this week' || type === 'this_week') {
      const day = now.getDay();
      const diff = now.getDate() - day + (day === 0 ? -6 : 1);
      const monday = new Date(now.getFullYear(), now.getMonth(), diff);
      startDate = formatDate(monday);
      endDate = formatDate(new Date());
    } else if (type === 'last week' || type === 'last_week') {
      const day = now.getDay();
      const diff = now.getDate() - day - 6;
      const monday = new Date(now.getFullYear(), now.getMonth(), diff);
      const sunday = new Date(monday);
      sunday.setDate(sunday.getDate() + 6);
      startDate = formatDate(monday);
      endDate = formatDate(sunday);
    } else if (type === 'this month' || type === 'this_month') {
      const firstDay = new Date(now.getFullYear(), now.getMonth(), 1);
      startDate = formatDate(firstDay);
      endDate = formatDate(new Date());
    } else if (type === 'last month' || type === 'last_month') {
      const firstDay = new Date(now.getFullYear(), now.getMonth() - 1, 1);
      const lastDay = new Date(now.getFullYear(), now.getMonth(), 0);
      startDate = formatDate(firstDay);
      endDate = formatDate(lastDay);
    } else if (type === 'this year' || type === 'this_year') {
      const firstDay = new Date(now.getFullYear(), 0, 1);
      startDate = formatDate(firstDay);
      endDate = formatDate(new Date());
    }
  }

  try {
    const db = await getPool();

    let loanDateWhere = '';
    let pmtDateWhere = '';
    let relDateWhere = '';
    let custDateWhere = "status = 'ACTIVE'";
    const loanParams = [];
    const pmtParams = [];
    const relParams = [];
    const custParams = [];

    if (startDate && endDate) {
      loanDateWhere = ' WHERE DATE(opened_date) BETWEEN ? AND ?';
      pmtDateWhere = ' WHERE DATE(payment_date) BETWEEN ? AND ?';
      relDateWhere = ' WHERE DATE(created_at) BETWEEN ? AND ?';
      custDateWhere += ' AND DATE(created_at) BETWEEN ? AND ?';
      loanParams.push(startDate, endDate);
      pmtParams.push(startDate, endDate);
      relParams.push(startDate, endDate);
      custParams.push(startDate, endDate);
    } else if (startDate) {
      loanDateWhere = ' WHERE DATE(opened_date) >= ?';
      pmtDateWhere = ' WHERE DATE(payment_date) >= ?';
      relDateWhere = ' WHERE DATE(created_at) >= ?';
      custDateWhere += ' AND DATE(created_at) >= ?';
      loanParams.push(startDate);
      pmtParams.push(startDate);
      relParams.push(startDate);
      custParams.push(startDate);
    } else if (endDate) {
      loanDateWhere = ' WHERE DATE(opened_date) <= ?';
      pmtDateWhere = ' WHERE DATE(payment_date) <= ?';
      relDateWhere = ' WHERE DATE(created_at) <= ?';
      custDateWhere += ' AND DATE(created_at) <= ?';
      loanParams.push(endDate);
      pmtParams.push(endDate);
      relParams.push(endDate);
      custParams.push(endDate);
    }

    // 1. Total Customers (Filtered by date if specified)
    const [custRows] = await db.query(`SELECT COUNT(*) AS total FROM customers WHERE ${custDateWhere}`, custParams);
    const totalCustomers = parseInt(custRows[0]?.total || '0', 10);

    // 2. Gold Stats
    const [goldRows] = await db.query(`
      SELECT
          COUNT(*) AS total,
          SUM(CASE WHEN status = 'AVAILABLE' THEN 1 ELSE 0 END) AS available_count,
          SUM(CASE WHEN status = 'PLEDGED' THEN 1 ELSE 0 END) AS pledged_count,
          SUM(CASE WHEN status = 'RELEASED' THEN 1 ELSE 0 END) AS released_count,
          COALESCE(SUM(weight), 0) AS total_weight,
          COALESCE(SUM(CASE WHEN status = 'AVAILABLE' THEN weight ELSE 0 END), 0) AS available_weight,
          COALESCE(SUM(CASE WHEN status = 'PLEDGED' THEN weight ELSE 0 END), 0) AS pledged_weight,
          COALESCE(SUM(CASE WHEN status = 'RELEASED' THEN weight ELSE 0 END), 0) AS released_weight
      FROM gold_items
    `);
    const goldStats = goldRows[0] || {};
    const totalGoldItems = parseInt(goldStats.total || '0', 10);

    // 3. Total Given Loan (In selected date range)
    const [loanRows] = await db.query(`SELECT COALESCE(SUM(principal_amount), 0) AS total FROM loans ${loanDateWhere}`, loanParams);
    const totalGivenLoan = parseFloat(loanRows[0]?.total || '0');

    // 4. Today / Period Given Loans Count & Amount
    const [todayLoanRows] = await db.query(`
      SELECT
          COALESCE(SUM(principal_amount), 0) AS today_amount,
          COUNT(*) AS today_count
      FROM loans
      ${loanDateWhere}
    `, loanParams);
    const todayGivenLoanAmount = parseFloat(todayLoanRows[0]?.today_amount || '0');
    const todayGivenLoanCount = parseInt(todayLoanRows[0]?.today_count || '0', 10);

    // 5. Closed Loans (In selected date range)
    const closedWhere = loanDateWhere ? `${loanDateWhere} AND status = 'CLOSED'` : " WHERE status = 'CLOSED'";
    const [todayClosedRows] = await db.query(`
      SELECT
          COUNT(*) AS closed_count,
          COALESCE(SUM(principal_amount), 0) AS closed_amount
      FROM loans
      ${closedWhere}
    `, loanParams);
    const todayClosedLoansCount = parseInt(todayClosedRows[0]?.closed_count || '0', 10);
    const todayClosedAmount = parseFloat(todayClosedRows[0]?.closed_amount || '0');

    const [totalClosedRows] = await db.query(`SELECT COUNT(*) AS total FROM loans ${closedWhere}`, loanParams);
    const totalClosedLoans = parseInt(totalClosedRows[0]?.total || '0', 10);

    // 7. Total Collection (In selected date range)
    const [collRows] = await db.query(`SELECT COALESCE(SUM(amount), 0) AS total FROM payments ${pmtDateWhere}`, pmtParams);
    const totalCollection = parseFloat(collRows[0]?.total || '0');

    // 8. Total Outstanding (Active loans balance as of selected period end date)
    let outQuery = "SELECT COALESCE(SUM(remaining_balance), 0) AS total FROM loans WHERE status != 'CLOSED'";
    let outParams = [];
    if (endDate) {
      outQuery = "SELECT COALESCE(SUM(remaining_balance), 0) AS total FROM loans WHERE status != 'CLOSED' AND DATE(opened_date) <= ?";
      outParams = [endDate];
    }
    const [outRows] = await db.query(outQuery, outParams);
    const totalOutstanding = parseFloat(outRows[0]?.total || '0');

    // 9. Total Partial Payments
    const partWhere = pmtDateWhere ? `${pmtDateWhere} AND payment_type = 'PARTIAL'` : " WHERE payment_type = 'PARTIAL'";
    const [partRows] = await db.query(`
      SELECT
          COALESCE(SUM(amount), 0) AS partial_amount,
          COUNT(*) AS partial_count
      FROM payments
      ${partWhere}
    `, pmtParams);
    const totalPartialAmount = parseFloat(partRows[0]?.partial_amount || '0');
    const totalPartialCount = parseInt(partRows[0]?.partial_count || '0', 10);

    // 10. Total Releases (In selected date range)
    const [relRows] = await db.query(`
      SELECT
          COUNT(*) AS total_count,
          COALESCE(SUM(total_weight_released), 0) AS total_weight
      FROM partial_releases
      ${relDateWhere}
    `, relParams);
    const totalReleasesCount = parseInt(relRows[0]?.total_count || '0', 10);
    const totalReleasedWeight = parseFloat(relRows[0]?.total_weight || '0');

    // Feeds
    const [recentLoans] = await db.query(`
      SELECT l.*, c.name AS customer_name, c.customer_code, c.mobile
      FROM loans l
      JOIN customers c ON l.customer_id = c.id
      ORDER BY l.id DESC
      LIMIT 6
    `);

    const [recentPayments] = await db.query(`
      SELECT p.*, l.loan_no, c.name AS customer_name, c.customer_code
      FROM payments p
      JOIN loans l ON p.loan_id = l.id
      JOIN customers c ON p.customer_id = c.id
      ORDER BY p.id DESC
      LIMIT 6
    `);

    const [recentReleases] = await db.query(`
      SELECT r.*, l.loan_no, c.name AS customer_name, c.customer_code
      FROM partial_releases r
      JOIN loans l ON r.loan_id = l.id
      JOIN customers c ON r.customer_id = c.id
      ORDER BY r.id DESC
      LIMIT 6
    `);

    return res.json({
      success: true,
      data: {
        total_customers: totalCustomers,
        total_gold_items: totalGoldItems,
        gold_available_count: parseInt(goldStats.available_count || '0', 10),
        gold_pledged_count: parseInt(goldStats.pledged_count || '0', 10),
        gold_released_count: parseInt(goldStats.released_count || '0', 10),
        total_gold_weight: parseFloat(goldStats.total_weight || '0'),
        pledged_gold_weight: parseFloat(goldStats.pledged_weight || '0'),
        released_gold_weight: parseFloat(goldStats.released_weight || '0'),
        available_gold_weight: parseFloat(goldStats.available_weight || '0'),

        total_given_loan: totalGivenLoan,
        today_given_loan: todayGivenLoanAmount,
        today_given_loan_count: todayGivenLoanCount,
        today_closed_loans: todayClosedLoansCount,
        today_closed_amount: todayClosedAmount,
        total_closed_loans: totalClosedLoans,
        total_collection: totalCollection,
        total_outstanding: totalOutstanding,
        total_partial: totalPartialAmount,
        total_partial_count: totalPartialCount,
        total_releases: totalReleasesCount,
        total_released_weight: totalReleasedWeight,

        recent_loans: recentLoans,
        recent_payments: recentPayments,
        recent_releases: recentReleases,
      }
    });

  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to load dashboard summary.', error: err.message });
  }
});

module.exports = router;
