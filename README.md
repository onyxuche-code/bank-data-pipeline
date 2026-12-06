# Bank Data Quality & BI Pipeline

**SQL · Python · pandas · SQLite · matplotlib**

An end-to-end data wrangling project on a fictional bank's database: profiling data quality, cleansing records **without altering the source**, and transforming transactions into business intelligence metrics for management.

Completed as part of *MISM 6405: Data Wrangling for Business* at Northeastern University (Fall 2026).

---

## Business problem

Management received complaints about inconsistent customer information and payment records, and needed dependable analytical tables to evaluate customer activity, transaction patterns, loans, and merchant spending. The project answers three questions:

1. **How bad is the data?** Profile completeness, uniqueness, validity, and consistency.
2. **How do we fix it safely?** Correct what is clear, quarantine what is risky, and escalate what needs a business decision, while keeping the original data untouched.
3. **What does the clean data tell us?** Build monthly KPIs and explain what they mean and how transformation choices could bias decisions.

## Pipeline

```
Source database (read-only)
        │
        ▼
1. Data-quality profiling ──► scorecard + top 5 issues ranked by impact × frequency
        │
        ▼
2. Cleansing & staging ─────► stg_* tables (clean)  +  exc_* tables (quarantined / escalated)
        │
        ▼
3. BI transformations ──────► fact_* and agg_* analytic tables  +  monthly KPI view  +  memo
```

## Repository structure

```
├── sql/
│   ├── 01_data_quality_profile.sql   NULL profiling, duplicates, invalid formats, completeness %
│   ├── 02_cleansing_validation.sql   standardization view + raw vs. cleaned validation
│   └── 03_bi_transformations.sql     monthly, customer, merchant, loan aggregations + KPI view
├── notebooks/
│   ├── 01_data_quality_assessment.ipynb   descriptive stats, IQR outliers, scorecard
│   ├── 02_cleansing_and_staging.ipynb     cleansing rules, dedup tie-breaking, staging tables
│   └── 03_bi_metrics.ipynb                calendar attributes, spending bands, FX conversion, plots
├── images/        charts used below
├── reports/       full write-ups for each stage (PDF)
└── data/          data description (database not included)
```

## Key results

### 1. Data quality
| Table | Overall score | Main problem |
|---|---|---|
| transactions | 98.7% | 143 extreme transactions ($10K–$30K); 95 with signs that don't match their type |
| external_payment_feed | 95.0% | 53 payments to unknown accounts, 216 unreadable amounts, 36 reused payment IDs |
| customers | 90.0% | 345 city/state mismatches, 33 unusable emails, inconsistent state codes |
| customer_kyc | 75.2% | 30% missing risk ratings, 391 records "verified" before submission, 109 customers with no KYC |

![Quality scorecard](images/02_quality_scorecard.png)

### 2. Cleansing without altering the source
- Source database opened **read-only**; a test write was blocked.
- 13 documented cleansing rules: format fixes applied automatically, financial and identity issues never guessed.
- Every one of 5,500 payments is accounted for: **5,284 staged, 216 quarantined** with a reason code.
- Duplicate payments resolved on `source_system + source_payment_id` with explicit tie-breaking (best status → valid amount → latest ingested → highest ID).
- KYC consistency improved from **22.5% to 56.7%**. Completeness was intentionally left unchanged rather than filled with invented values.

![Before and after cleansing](images/03_before_after_scores.png)

### 3. BI metrics
- **Net flow:** −$905K over 20 months, negative in 15 of them. All 143 extreme transactions are recorded as money *in* (~$2.9M); without them, every month shows a steady outflow of $160K–$227K.
- **Fee revenue:** $1.52M total, swinging from $38.6K to $106.2K per month while transaction volume stays flat.
- **Purchase spend:** Insurance ($242K) and Grocery ($227K) lead, and card transactions confirm the same top five categories.
- Payments converted to USD using same-day exchange rates, with missing rates flagged rather than estimated.

![Monthly flows](images/04_monthly_flows.png)

## Skills demonstrated
- **SQL:** JOINs, GROUP BY/HAVING, CASE WHEN, window functions (RANK), views, validation queries
- **Python/pandas:** groupby/agg, merges, safe type conversion, regex validation, IQR outlier detection, deduplication logic
- **Data quality:** completeness, uniqueness, validity, consistency scoring; correct / quarantine / escalate framework
- **Communication:** KPI interpretation, flow vs. balance, documenting assumptions and transformation bias

## How to run
1. Place the course database in `data/` (see [data/README.md](data/README.md)).
2. Run the SQL files in DBeaver or any SQLite client.
3. Open the notebooks in Jupyter or Google Colab and run them in order (01 → 03).

## Author
**Uche Ekwugha** · Northeastern University · [LinkedIn](https://www.linkedin.com/in/uekwugha/)