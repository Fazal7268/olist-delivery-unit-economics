# Olist E-Commerce: Delivery Root-Cause & Unit Economics

This project analyzes **99,441 Brazilian e-commerce orders** (`112,650` order items) from Olist in PostgreSQL to answer a practical operations question: when customers leave 1-star reviews, is it because sellers ship late, or because carriers miss the delivery window? It also measures how freight costs weigh on remote states and heavy categories, and identifies which high-revenue sellers pose the biggest SLA risk.

## 1. Business Questions
1. **Delay Attribution (Seller vs. Carrier):** How much of the review-score drop comes from seller dispatch delays (`order_delivered_carrier_date > shipping_limit_date`) compared to carrier transit delays (`order_delivered_customer_date > order_estimated_delivery_date`)?
2. **Freight Burden & Unit Economics:** Which Brazilian states and product categories carry the highest freight-to-price ratio (`freight_value / price`), and how does that relate to order value and customer ratings?
3. **Seller Pareto & SLA Risk:** How concentrated is revenue across sellers, and which high-volume sellers have the worst dispatch-SLA breach rates?

## 2. Key Findings
- **Carrier delays drive the 1-star cliff, not seller handoff delays alone:**
  - `On Time` (`81,633` orders, `85.19%`): **4.31** avg review, **8.84%** low reviews (≤ 2 stars).
  - `Seller Late Only` (`6,530` orders, `6.81%`): **4.08** avg review, **13.54%** low reviews (-0.24 stars when the carrier still delivers on time).
  - `Carrier Late Only` (`5,581` orders, `5.82%`): **2.58** avg review, **53.38%** low reviews (**-1.73 stars** vs. on-time).
  - `Both Late` (`2,079` orders, `2.17%`): **2.52** avg review, **55.65%** low reviews.
  - Reviews fall off sharply at **4+ days late**: `1–3 days late` averages **3.77** (`13.69%` 1-star), while `4–7 days late` drops to **2.32** (`53.05%` 1-star).
- **High-volume transit bottlenecks:** `SP -> RJ` (`8,188` orders) has a **14.85%** carrier-late rate and **3.79** avg review, while `SP -> AL` (`25.27%`) and `SP -> MA` (`22.22%`) have the highest failure rates among major corridors.
- **Freight burden hits remote states and bulky categories:**
  - `SP` (`40,493` orders, `5.07M` BRL GMV) averages **13.85%** freight-to-GMV and **4.25** avg review, compared to `MA` (**26.32%** freight, **3.83** review) and `RR` (**28.08%** freight, **3.90** review).
  - Among top categories, `office_furniture` carries the highest freight ratio (**25.01%**) and lowest avg review (**3.51**), whereas `health_beauty` leads GMV (`1.23M` BRL) at **14.51%** freight and **4.19** avg review.
- **Retention reality check:** Only **3.26%** of unique customers (`3,056` of `93,604`) placed more than one order (`96.74%` bought once). Because 97% of customers share `Frequency = 1`, a standard `NTILE(5)` RFM Frequency split would be arbitrary; instead, repeat vs. one-time buyers are compared directly on first-order metrics.
- **Seller Pareto:** **532 of 2,970 sellers (`17.91%`)** generate **80% of total GMV** (`10.57M` BRL). Targeting dispatch SLAs on high-volume offenders (e.g., sellers with ≥ 30 orders and >45% late dispatch) addresses concentrated pockets of 30–54 low reviews per seller.

## 3. Recommendations
1. **Prioritize carrier SLA renegotiation on top corridors:** Focus on `SP -> RJ` (`8,188` orders, `14.85%` carrier-late) and `SP -> BA/CE/MA` to prevent orders from crossing the **4-day late** cliff where 1-star rates jump from `13.69%` to `53.05%`.
2. **Enforce 48-hour dispatch alerts for top-20% GMV sellers:** Monitor the `532` sellers driving 80% of revenue and intervene on high-volume, >45%-late-dispatch accounts where single sellers generate up to `54` preventable low reviews.
3. **Adjust shipping pricing/bundling for heavy categories and North/Northeast states:** Revisit freight subsidies or minimum-basket thresholds in `office_furniture` (`25.01%` freight ratio) and states above `24%` freight-to-GMV (`MA`, `RR`, `RO`, `AM`).

## 4. Data Cleaning & Grain Decisions (Audit Log)
All checks were run via [`sql/01_data_audit.sql`](sql/01_data_audit.sql) against the 9 raw Kaggle CSVs (`99,441` orders, `112,650` items, `103,886` payments, `99,224` reviews, `1,000,163` geolocation rows):
- **Delivered scope:** Filtered analytical views to the `96,478` `delivered` orders (`97.02%`), excluding `2` rows missing `order_delivered_carrier_date` and `8` rows missing `order_delivered_customer_date`.
- **Date-logic anomalies:** `0` orders had delivery before purchase; `23` had delivery before carrier handoff and `165` had carrier handoff before purchase.
- **Fan-out prevention:** `9,803` orders have multiple items, `2,961` have multiple payments, and `547` have multiple reviews. [`sql/02_clean_views.sql`](sql/02_clean_views.sql) aggregates payments (`vw_order_payments_agg`) and reviews (`vw_order_reviews_agg`) to `order_id` grain before joining so GMV and order counts are never double-counted.
- **Geolocation deduplication:** `olist_geolocation_dataset` (`1,000,163` rows) contains multiple coordinates per zip prefix; `vw_geo_clean` averages `lat`/`lng` to 1 row per zip prefix.
- **Customer identity:** `customer_id` is unique per order; `customer_unique_id` is used for all customer and repeat-buyer counts.
- **Boundary months:** Incomplete edge months in `2016-09`–`2016-12` (`329` orders) and `2018-09`–`2018-10` (`20` orders) are excluded from MoM growth (`2017-01` to `2018-08`).

## 5. Limitations
- **Correlation vs. causation:** Observational order data shows strong associations between delivery delays and low ratings, not a controlled experiment.
- **Sample window:** Data covers 2016–2018 and reflects Olist's marketplace and Brazilian carrier network during that period.
- **Conservative delivery estimates:** `order_estimated_delivery_date` includes buffer, so `seller_dispatch_delay_days > 0` does not always result in a missed customer deadline.

## 6. Power BI Dashboard & Visuals
Built in Power BI Desktop (`dashboard/olist_dashboard.pbix`) connected directly to the clean PostgreSQL views.  
**[Read the 1-Page Executive Case Study (PDF)](docs/case_study.pdf)**

### Page 1 — Executive Summary
![Executive Summary](dashboard/screenshots/01_executive_summary.png)

### Page 2 — Delivery Root-Cause Analysis
![Delivery Root-Cause Analysis](dashboard/screenshots/02_delivery_root_cause.png)

### Page 3 — Seller Pareto & Freight Economics
![Seller Pareto & Freight Economics](dashboard/screenshots/03_seller_pareto_freight.png)

### Data Model (ERD)
![Olist ERD](docs/erd.png)

## 7. Setup & How to Run
1. Download the **Brazilian E-Commerce Public Dataset by Olist** from Kaggle and place the 9 CSVs in `data/` (ignored by git).
2. Create a PostgreSQL database named `olist` (`CREATE DATABASE olist;`).
3. Install Python dependencies and run the loader + SQL scripts:
```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
$env:DATABASE_URL="postgresql://postgres:YOUR_PASSWORD@localhost:5432/olist"

.\.venv\Scripts\python.exe scripts/run_sql.py --init
.\.venv\Scripts\python.exe scripts/run_sql.py sql/01_data_audit.sql
.\.venv\Scripts\python.exe scripts/run_sql.py sql/02_clean_views.sql
.\.venv\Scripts\python.exe scripts/run_sql.py sql/03_delay_attribution.sql
.\.venv\Scripts\python.exe scripts/run_sql.py sql/04_freight_unit_economics.sql
.\.venv\Scripts\python.exe scripts/run_sql.py sql/05_seller_pareto_sla.sql
```

## 8. Repository Structure
- `sql/` — Schema (`00`), data audit (`01`), grain-safe views (`02`), and analytical queries (`03`–`05`)
- `scripts/` — PostgreSQL bulk loader and SQL runner (`run_sql.py`)
- `data/` — Local Kaggle CSV folder (gitignored)
- `dashboard/` — Power BI `.pbix` workbook and exported page screenshots
- `docs/` — ERD diagram (`erd.png`) and 1-page case study (`case_study.pdf`)
