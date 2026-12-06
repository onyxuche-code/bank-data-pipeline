# Data

The source database (`MISM6405_Financial_data_wrangling.db`) was provided for the MISM 6405 course and is **not included** in this repository.

It is a SQLite database with 16 tables describing a fictional bank, including:

| Table | Rows | Description |
|---|---|---|
| customers | 1,200 | Customer profile and contact details |
| customer_kyc | 1,091 | Know Your Customer verification records |
| accounts | 2,000 | Checking, savings, and money market accounts |
| transactions | 26,000 | Deposits, purchases, fees, refunds, transfers, withdrawals |
| external_payment_feed | 5,500 | Raw payments from two payment gateways |
| merchants | 150 | Merchant names and categories |
| exchange_rates | 1,200 | Daily EUR/GBP/CAD to USD rates |
| loans | 600 | Loan principal, type, and status |

To run the notebooks, place the database file in this `data/` folder. The notebooks write their outputs (`MISM6405_staging.db`, `MISM6405_analytics.db`) to this folder as well.
