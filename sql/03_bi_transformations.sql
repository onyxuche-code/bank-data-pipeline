-- =============================================================
-- MISM 6405 | Assignment 5: Transforming Financial Transactions into BI Metrics
-- Part A: SQL transformations (run in DBeaver)
-- Sign convention in this database: positive amount = money INTO the account
-- (deposits, refunds); negative amount = money OUT (purchases, fees, withdrawals, transfers).
-- =============================================================

-- Query 1: Account transactions aggregated by month
SELECT account_id,
       strftime('%Y-%m', transaction_ts)                         AS month,
       COUNT(*)                                                  AS transaction_count,
       ROUND(SUM(CASE WHEN amount > 0 THEN amount ELSE 0 END), 2) AS money_in,
       ROUND(SUM(CASE WHEN amount < 0 THEN amount ELSE 0 END), 2) AS money_out,
       ROUND(SUM(amount), 2)                                     AS net_flow
FROM transactions
GROUP BY account_id, month
ORDER BY account_id, month;

-- Query 1b: Check that the monthly account table adds back to the raw total
SELECT (SELECT COUNT(*) FROM transactions)                          AS raw_transactions,
       (SELECT SUM(transaction_count) FROM (
            SELECT COUNT(*) AS transaction_count FROM transactions
            GROUP BY account_id, strftime('%Y-%m', transaction_ts))) AS monthly_table_total,
       (SELECT COUNT(*) FROM (SELECT 1 FROM transactions
            GROUP BY account_id, strftime('%Y-%m', transaction_ts))) AS account_month_rows;

-- Query 2: Customer transaction count, total and average recorded amounts
SELECT c.customer_id,
       c.first_name || ' ' || c.last_name   AS customer_name,
       c.customer_segment,
       COUNT(t.transaction_id)              AS transaction_count,
       ROUND(SUM(t.amount), 2)              AS total_recorded_amount,
       ROUND(AVG(t.amount), 2)              AS avg_recorded_amount,
       ROUND(AVG(ABS(t.amount)), 2)         AS avg_transaction_size
FROM customers c
JOIN accounts a          ON c.customer_id = a.customer_id
LEFT JOIN transactions t ON a.account_id  = t.account_id
GROUP BY c.customer_id, customer_name, c.customer_segment
ORDER BY transaction_count DESC, c.customer_id;

-- Query 3: Rank merchant categories by activity (account transactions)
SELECT m.merchant_category,
       COUNT(*)                                       AS transaction_count,
       COUNT(DISTINCT t.account_id)                   AS accounts_using,
       ROUND(SUM(CASE WHEN t.transaction_type = 'Purchase' THEN -t.amount ELSE 0 END), 2) AS purchase_spend,
       ROUND(SUM(CASE WHEN t.transaction_type = 'Refund'   THEN  t.amount ELSE 0 END), 2) AS refunds,
       RANK() OVER (ORDER BY COUNT(*) DESC)           AS activity_rank
FROM transactions t
JOIN merchants m ON t.merchant_id = m.merchant_id
GROUP BY m.merchant_category
ORDER BY activity_rank;

-- Query 3b: Merchant category spending from card transactions (approved only)
SELECT m.merchant_category,
       COUNT(*)                                  AS approved_card_txns,
       ROUND(SUM(ct.amount), 2)                  AS card_spend,
       ROUND(AVG(ct.amount), 2)                  AS avg_card_txn,
       RANK() OVER (ORDER BY SUM(ct.amount) DESC) AS spend_rank
FROM card_transactions ct
JOIN merchants m ON ct.merchant_id = m.merchant_id
WHERE ct.authorization_status = 'Approved'
GROUP BY m.merchant_category
ORDER BY spend_rank;

-- Query 4: Original loan principal aggregated by customer
-- (principal is the amount originally borrowed, NOT the current outstanding balance)
SELECT l.customer_id,
       c.first_name || ' ' || c.last_name AS customer_name,
       COUNT(*)                           AS loan_count,
       ROUND(SUM(l.principal), 2)         AS total_original_principal,
       ROUND(AVG(l.principal), 2)         AS avg_principal,
       GROUP_CONCAT(DISTINCT l.loan_type) AS loan_types,
       SUM(l.loan_status = 'Late')        AS late_loans
FROM loans l
JOIN customers c ON l.customer_id = c.customer_id
GROUP BY l.customer_id, customer_name
ORDER BY total_original_principal DESC;

-- Query 5: View with monthly financial KPIs
-- ASSUMPTIONS:
--  A1. All amounts are treated as USD. Every transaction is 'USD' or 'usd ' (same currency, different spelling).
--  A2. Amounts are used as recorded. Positive = money in, negative = money out. The 95 transactions whose
--      sign does not match their type are NOT corrected here (they were escalated in Assignment 4).
--  A3. Month = calendar month of transaction_ts as stored (no time-zone adjustment).
--  A4. February 2025 and September 2026 are partial months (data starts 2025-02-04, ends 2026-09-26).
--  A5. These are FLOWS (money moving during the month), not account BALANCES.
--  A6. The 143 transactions over $10,000 are included; large_txn_count shows how many fall in each month.
--  A7. Fee revenue = fees charged to customers (the negative of Fee amounts).
DROP VIEW IF EXISTS v_monthly_kpis;
CREATE VIEW v_monthly_kpis AS
SELECT strftime('%Y-%m', transaction_ts)                              AS month,
       COUNT(*)                                                       AS transaction_count,
       COUNT(DISTINCT account_id)                                     AS active_accounts,
       ROUND(SUM(CASE WHEN amount > 0 THEN amount ELSE 0 END), 2)      AS money_in,
       ROUND(-SUM(CASE WHEN amount < 0 THEN amount ELSE 0 END), 2)     AS money_out,
       ROUND(SUM(amount), 2)                                          AS net_flow,
       ROUND(AVG(ABS(amount)), 2)                                     AS avg_transaction_size,
       ROUND(-SUM(CASE WHEN transaction_type = 'Purchase' THEN amount ELSE 0 END), 2) AS purchase_spend,
       ROUND(-SUM(CASE WHEN transaction_type = 'Fee'      THEN amount ELSE 0 END), 2) AS fee_revenue,
       SUM(ABS(amount) > 1000)                                        AS large_txn_count,
       CASE WHEN strftime('%Y-%m', transaction_ts) IN ('2025-02', '2026-09')
            THEN 'Partial month' ELSE 'Full month' END                AS month_note
FROM transactions
GROUP BY month;

-- Query 5b: Read the KPI view
SELECT * FROM v_monthly_kpis ORDER BY month;
