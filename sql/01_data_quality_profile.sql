-- =============================================================
-- MISM 6405 | Assignment 3: Data-Quality Assessment
-- Part A: SQL Tasks (run each query in DBeaver, screenshot query + result)
-- =============================================================

-- Query 1: NULL and blank profile for customers
SELECT COUNT(*) AS total_rows,
       SUM(email IS NULL)            AS email_null,
       SUM(TRIM(email) = '')         AS email_blank,
       SUM(phone IS NULL)            AS phone_null,
       SUM(date_of_birth IS NULL)    AS dob_null,
       SUM(city IS NULL)             AS city_null,
       SUM(state IS NULL)            AS state_null,
       SUM(postal_code IS NULL)      AS postal_null,
       SUM(customer_segment IS NULL) AS segment_null
FROM customers;

-- Query 2: NULL and blank profile for customer_kyc
SELECT COUNT(*) AS total_rows,
       SUM(verification_status IS NULL) AS status_null,
       SUM(document_type IS NULL)       AS doc_type_null,
       SUM(TRIM(document_type) = '')    AS doc_type_blank,
       SUM(verified_date IS NULL)       AS verified_date_null,
       SUM(risk_rating IS NULL)         AS risk_null,
       SUM(TRIM(risk_rating) = '')      AS risk_blank,
       SUM(review_notes IS NULL)        AS notes_null
FROM customer_kyc;

-- Query 3: Repeated source_payment_id values (duplicate business keys)
SELECT source_payment_id,
       COUNT(*) AS times_repeated,
       GROUP_CONCAT(feed_id) AS feed_ids,
       COUNT(DISTINCT source_system) AS source_systems
FROM external_payment_feed
GROUP BY source_payment_id
HAVING COUNT(*) > 1
ORDER BY source_payment_id;

-- Query 4: Duplicate business keys vs. duplicate rows
-- A duplicate KEY = same source_payment_id. A duplicate ROW = every column the same (except feed_id).
SELECT 'Duplicate business keys (same source_payment_id)' AS check_type,
       COUNT(*) AS groups_found
FROM (SELECT source_payment_id FROM external_payment_feed
      GROUP BY source_payment_id HAVING COUNT(*) > 1)
UNION ALL
SELECT 'Duplicate full rows (all columns identical)',
       COUNT(*)
FROM (SELECT source_system, source_payment_id, payment_datetime, external_account_ref,
             amount_text, currency_code, merchant_label, feed_status
      FROM external_payment_feed
      GROUP BY source_system, source_payment_id, payment_datetime, external_account_ref,
               amount_text, currency_code, merchant_label, feed_status
      HAVING COUNT(*) > 1);

-- Query 5: Invalid or non-numeric payment amounts
SELECT CASE
         WHEN amount_text IS NULL OR TRIM(amount_text) = '' THEN 'Missing'
         WHEN amount_text LIKE '%N/A%'                        THEN 'Text N/A'
         WHEN amount_text LIKE '%$%'                          THEN 'Has $ sign (stored as text)'
         WHEN CAST(amount_text AS REAL) < 0                   THEN 'Negative amount'
         WHEN CAST(amount_text AS REAL) = 0                   THEN 'Zero amount'
         ELSE 'Valid number'
       END AS amount_check,
       COUNT(*) AS row_count,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM external_payment_feed), 1) AS pct_of_rows
FROM external_payment_feed
GROUP BY amount_check
ORDER BY row_count DESC;

-- Query 6: Suspicious email formats
SELECT customer_id, first_name, last_name, email
FROM customers
WHERE email IS NULL
   OR email NOT LIKE '%_@_%._%'
   OR email LIKE '% %'
   OR email LIKE '%@%@%'
ORDER BY customer_id;

-- Query 7: State code validity
SELECT '[' || state || ']' AS state_value,
       COUNT(*) AS customers,
       CASE
         WHEN state GLOB '[A-Z][A-Z]'  THEN 'Valid 2-letter code'
         WHEN LENGTH(TRIM(state)) = 2  THEN 'Invalid: lowercase or extra space'
         ELSE 'Invalid: full state name'
       END AS state_check
FROM customers
GROUP BY state
ORDER BY customers DESC;

-- Query 8: External payments that do not match a bank account
SELECT 'No match (exact join)' AS check_type, COUNT(*) AS payments
FROM external_payment_feed e
LEFT JOIN accounts a ON e.external_account_ref = a.account_number
WHERE a.account_id IS NULL
UNION ALL
SELECT 'Still no match after TRIM (truly unmatched)', COUNT(*)
FROM external_payment_feed e
LEFT JOIN accounts a ON TRIM(e.external_account_ref) = a.account_number
WHERE a.account_id IS NULL;

-- Query 8b: Examples of the truly unmatched account references
SELECT e.feed_id, e.source_payment_id, e.external_account_ref, e.amount_text, e.feed_status
FROM external_payment_feed e
LEFT JOIN accounts a ON TRIM(e.external_account_ref) = a.account_number
WHERE a.account_id IS NULL
ORDER BY e.feed_id
LIMIT 20;

-- Query 9: Justifying the large-transaction threshold (distribution by amount band)
SELECT CASE
         WHEN ABS(amount) = 0      THEN '1) $0'
         WHEN ABS(amount) < 500    THEN '2) $0.01 - $499'
         WHEN ABS(amount) < 1000   THEN '3) $500 - $999'
         WHEN ABS(amount) < 10000  THEN '4) $1,000 - $9,999'
         ELSE                           '5) $10,000+'
       END AS amount_band,
       COUNT(*) AS transactions,
       ROUND(MIN(ABS(amount)), 2) AS min_amount,
       ROUND(MAX(ABS(amount)), 2) AS max_amount
FROM transactions
GROUP BY amount_band
ORDER BY amount_band;

-- Query 10: Flag large transactions (absolute amount over $1,000)
SELECT transaction_id, account_id, transaction_type, amount, transaction_ts,
       CASE
         WHEN (transaction_type IN ('Deposit', 'Refund') AND amount < 0)
           OR (transaction_type NOT IN ('Deposit', 'Refund') AND amount > 0)
         THEN 'Large + wrong sign'
         ELSE 'Large'
       END AS flag
FROM transactions
WHERE ABS(amount) > 1000
ORDER BY ABS(amount) DESC;

-- Query 11: Completeness percentages for selected attributes
-- (NULLs, blanks, and placeholder text such as 'not-an-email' count as incomplete)
SELECT 'customers.email' AS attribute,
       ROUND(100.0 * SUM(email IS NOT NULL AND email <> 'not-an-email') / COUNT(*), 1) AS pct_complete
FROM customers
UNION ALL
SELECT 'customers.phone', ROUND(100.0 * SUM(phone IS NOT NULL AND TRIM(phone) <> '') / COUNT(*), 1) FROM customers
UNION ALL
SELECT 'customer_kyc.document_type', ROUND(100.0 * SUM(document_type IS NOT NULL AND TRIM(document_type) <> '') / COUNT(*), 1) FROM customer_kyc
UNION ALL
SELECT 'customer_kyc.risk_rating', ROUND(100.0 * SUM(risk_rating IS NOT NULL AND TRIM(risk_rating) <> '') / COUNT(*), 1) FROM customer_kyc
UNION ALL
SELECT 'customer_kyc.verified_date', ROUND(100.0 * SUM(verified_date IS NOT NULL AND verified_date <> 'not-a-date') / COUNT(*), 1) FROM customer_kyc
UNION ALL
SELECT 'customers with a KYC record', ROUND(100.0 * (SELECT COUNT(*) FROM customer_kyc) / COUNT(*), 1) FROM customers
UNION ALL
SELECT 'external_payment_feed.amount_text (valid number)',
       ROUND(100.0 * SUM(amount_text NOT LIKE '%N/A%' AND amount_text NOT LIKE '%$%' AND CAST(amount_text AS REAL) > 0) / COUNT(*), 1)
FROM external_payment_feed
ORDER BY pct_complete;

-- Query 12: Consistency checks across the database
SELECT 'Currency written as lowercase usd (transactions)' AS issue, COUNT(*) AS rows_affected
FROM transactions WHERE currency <> 'USD' AND UPPER(TRIM(currency)) = 'USD'
UNION ALL
SELECT 'Currency written as lowercase usd (payment feed)', COUNT(*)
FROM external_payment_feed WHERE currency_code = 'usd'
UNION ALL
SELECT 'KYC status VERIFIED vs Verified (uppercase variant)', COUNT(*)
FROM customer_kyc WHERE verification_status <> 'Verified' AND UPPER(TRIM(verification_status)) = 'VERIFIED'
UNION ALL
SELECT 'KYC verified_date earlier than submitted_date', COUNT(*)
FROM customer_kyc WHERE verified_date < submitted_date
UNION ALL
SELECT 'Massachusetts city but non-MA state', COUNT(*)
FROM customers WHERE UPPER(TRIM(state)) NOT IN ('MA', 'MASSACHUSETTS')
UNION ALL
SELECT 'Phone not in 617-555-0000 format', COUNT(*)
FROM customers WHERE phone NOT GLOB '[0-9][0-9][0-9]-[0-9][0-9][0-9]-[0-9][0-9][0-9][0-9]'
UNION ALL
SELECT 'Transaction sign does not match type', COUNT(*)
FROM transactions
WHERE (transaction_type IN ('Deposit', 'Refund') AND amount < 0)
   OR (transaction_type NOT IN ('Deposit', 'Refund') AND amount > 0)
ORDER BY rows_affected DESC;
