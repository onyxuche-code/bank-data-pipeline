-- =============================================================
-- MISM 6405 | Assignment 4: Data Cleansing and Staging
-- Part A: SQL validation queries (run in DBeaver)
-- Note: these queries only READ the source tables. Query 6 creates a VIEW,
-- which stores a saved query, not new data, so the original records are unchanged.
-- =============================================================

-- Query 1: Malformed emails by issue type
SELECT CASE
         WHEN email IS NULL OR TRIM(email) = ''             THEN 'Missing (NULL/blank)'
         WHEN LOWER(TRIM(email)) = 'not-an-email'           THEN 'Placeholder text'
         WHEN email NOT LIKE '%_@_%._%' OR email LIKE '% %' THEN 'Bad format'
         WHEN email <> LOWER(TRIM(email))                   THEN 'Valid but uppercase'
         ELSE 'Valid'
       END AS email_issue,
       COUNT(*) AS customers
FROM customers
GROUP BY email_issue
ORDER BY customers DESC;

-- Query 2: Inconsistent state values (brackets show hidden spaces)
SELECT '[' || state || ']' AS raw_state,
       COUNT(*) AS customers,
       CASE
         WHEN state GLOB '[A-Z][A-Z]' THEN 'OK'
         WHEN LENGTH(state) > 3       THEN 'Full name instead of code'
         ELSE 'Lowercase / extra space'
       END AS issue
FROM customers
GROUP BY state
ORDER BY customers DESC;

-- Query 3: Missing customer attributes (customers + KYC key fields)
SELECT 'customers.email (NULL or placeholder)' AS attribute,
       SUM(email IS NULL OR TRIM(email) = '' OR LOWER(TRIM(email)) = 'not-an-email') AS missing,
       COUNT(*) AS total_rows
FROM customers
UNION ALL
SELECT 'customers with no KYC record',
       SUM(k.customer_id IS NULL), COUNT(*)
FROM customers c LEFT JOIN customer_kyc k ON c.customer_id = k.customer_id
UNION ALL
SELECT 'customer_kyc.risk_rating (NULL or blank)',
       SUM(risk_rating IS NULL OR TRIM(risk_rating) = ''), COUNT(*) FROM customer_kyc
UNION ALL
SELECT 'customer_kyc.document_type (NULL or blank)',
       SUM(document_type IS NULL OR TRIM(document_type) = ''), COUNT(*) FROM customer_kyc
UNION ALL
SELECT 'customer_kyc.verified_date invalid (not-a-date)',
       SUM(verified_date = 'not-a-date'), COUNT(*) FROM customer_kyc;

-- Query 4: Duplicates
SELECT 'customers: duplicate customer_id' AS check_type, COUNT(*) AS duplicate_groups
FROM (SELECT customer_id FROM customers GROUP BY customer_id HAVING COUNT(*) > 1)
UNION ALL
SELECT 'customers: same name + date of birth', COUNT(*)
FROM (SELECT LOWER(first_name), LOWER(last_name), date_of_birth FROM customers
      GROUP BY 1, 2, 3 HAVING COUNT(*) > 1)
UNION ALL
SELECT 'payments: same source_system + source_payment_id', COUNT(*)
FROM (SELECT source_system, source_payment_id FROM external_payment_feed
      GROUP BY 1, 2 HAVING COUNT(*) > 1)
UNION ALL
SELECT 'payments: same ID used by two different systems', COUNT(*)
FROM (SELECT source_payment_id FROM external_payment_feed
      GROUP BY 1 HAVING COUNT(DISTINCT source_system) > 1);

-- Query 4b: The within-system duplicate payments (the ones to deduplicate)
SELECT e.feed_id, e.source_system, e.source_payment_id, e.payment_datetime,
       e.amount_text, e.feed_status, e.ingested_at
FROM external_payment_feed e
JOIN (SELECT source_system, source_payment_id FROM external_payment_feed
      GROUP BY 1, 2 HAVING COUNT(*) > 1) d
  ON e.source_system = d.source_system AND e.source_payment_id = d.source_payment_id
ORDER BY e.source_system, e.source_payment_id, e.feed_id;

-- Query 5: Invalid payment amounts
SELECT CASE
         WHEN amount_text IS NULL OR TRIM(amount_text) = '' THEN 'Missing'
         WHEN amount_text LIKE '%N/A%'                        THEN 'Text N/A (cannot convert)'
         WHEN amount_text LIKE '%$%'                          THEN 'Has $ sign (fixable)'
         WHEN CAST(amount_text AS REAL) < 0                   THEN 'Negative (needs review)'
         ELSE 'Valid number'
       END AS amount_issue,
       COUNT(*) AS payments
FROM external_payment_feed
GROUP BY amount_issue
ORDER BY payments DESC;

-- Query 6: Create a view that standardizes customer text values
DROP VIEW IF EXISTS v_customers_std;
CREATE VIEW v_customers_std AS
SELECT customer_id,
       external_customer_id,
       UPPER(SUBSTR(TRIM(first_name), 1, 1)) || LOWER(SUBSTR(TRIM(first_name), 2)) AS first_name,
       UPPER(SUBSTR(TRIM(last_name), 1, 1))  || LOWER(SUBSTR(TRIM(last_name), 2))  AS last_name,
       date_of_birth,
       CASE
         WHEN email IS NULL OR TRIM(email) = '' OR LOWER(TRIM(email)) = 'not-an-email' THEN NULL
         ELSE LOWER(TRIM(email))
       END AS email,
       CASE
         WHEN email IS NULL OR TRIM(email) = '' OR LOWER(TRIM(email)) = 'not-an-email' THEN 'MISSING'
         WHEN LOWER(TRIM(email)) LIKE '%_@_%._%' AND email NOT LIKE '% %'             THEN 'VALID'
         ELSE 'INVALID'
       END AS email_status,
       CASE
         WHEN phone GLOB '([0-9][0-9][0-9]) [0-9][0-9][0-9] [0-9][0-9][0-9][0-9]'
           THEN SUBSTR(phone, 2, 3) || '-' || SUBSTR(phone, 7, 3) || '-' || SUBSTR(phone, 11, 4)
         ELSE TRIM(phone)
       END AS phone,
       TRIM(city) AS city,
       CASE UPPER(TRIM(state))
         WHEN 'MASSACHUSETTS' THEN 'MA'
         WHEN 'CONNECTICUT'   THEN 'CT'
         WHEN 'RHODE ISLAND'  THEN 'RI'
         WHEN 'NEW YORK'      THEN 'NY'
         ELSE UPPER(TRIM(state))
       END AS state,
       postal_code,
       TRIM(customer_segment) AS customer_segment,
       created_at
FROM customers;

-- Query 6b: Preview standardized records that changed
SELECT v.customer_id, c.email AS raw_email, v.email AS clean_email, v.email_status,
       c.phone AS raw_phone, v.phone AS clean_phone,
       '[' || c.state || ']' AS raw_state, v.state AS clean_state
FROM customers c
JOIN v_customers_std v ON c.customer_id = v.customer_id
WHERE IFNULL(c.email, '') <> IFNULL(v.email, '') OR c.phone <> v.phone OR c.state <> v.state
ORDER BY v.customer_id;

-- Query 7: Compare raw vs. cleaned values (how many records changed per column)
SELECT COUNT(*) AS total_rows,
       SUM(c.first_name <> v.first_name OR c.last_name <> v.last_name) AS names_changed,
       SUM(IFNULL(c.email, '') <> IFNULL(v.email, ''))                 AS emails_changed,
       SUM(c.phone <> v.phone)                                         AS phones_changed,
       SUM(c.state <> v.state)                                         AS states_changed,
       SUM(c.customer_segment <> v.customer_segment)                   AS segments_changed
FROM customers c
JOIN v_customers_std v ON c.customer_id = v.customer_id;

-- Query 8: Validate the cleaned view
SELECT 'Row count: raw table' AS check_name, (SELECT COUNT(*) FROM customers) AS result
UNION ALL SELECT 'Row count: cleaned view', (SELECT COUNT(*) FROM v_customers_std)
UNION ALL SELECT 'States not a 2-letter code after cleaning',
       (SELECT COUNT(*) FROM v_customers_std WHERE state NOT GLOB '[A-Z][A-Z]')
UNION ALL SELECT 'Emails not lowercase after cleaning',
       (SELECT COUNT(*) FROM v_customers_std WHERE email <> LOWER(email))
UNION ALL SELECT 'Phones not in 617-555-0000 format after cleaning',
       (SELECT COUNT(*) FROM v_customers_std
        WHERE phone NOT GLOB '[0-9][0-9][0-9]-[0-9][0-9][0-9]-[0-9][0-9][0-9][0-9]')
UNION ALL SELECT 'Emails set to NULL (missing or placeholder)',
       (SELECT COUNT(*) FROM v_customers_std WHERE email_status = 'MISSING')
UNION ALL SELECT 'Raw source table still has original values (Massachusetts rows)',
       (SELECT COUNT(*) FROM customers WHERE state = 'Massachusetts');

-- Query 9: State distribution before vs. after cleaning
SELECT v.state AS cleaned_state,
       COUNT(*) AS customers,
       GROUP_CONCAT(DISTINCT '[' || c.state || ']') AS raw_values_merged
FROM customers c
JOIN v_customers_std v ON c.customer_id = v.customer_id
GROUP BY v.state
ORDER BY customers DESC;
