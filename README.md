# Supply Chain Analytics Warehouse

**Stack:** dbt Core · DuckDB · Python · GitHub Actions · Power BI

A modern 3-layer data warehouse for supply chain analytics — raw → staging → marts — with 40+ dbt tests, auto-generated lineage documentation, and Power BI-ready KPI tables covering delivery performance, carrier rankings, warehouse utilisation, and customer cohorts.

---

## What makes this different from a standard SQL project

| Feature | What it demonstrates |
|---|---|
| **3-layer architecture** | Raw → Staging → Marts — source data separated from business logic |
| **dbt tests** | 40+ not_null, unique, accepted_values, relationships tests — broken models blocked |
| **dbt documentation** | Auto-generated docs with column-level lineage — zero undocumented models |
| **DuckDB warehouse** | File-based analytical warehouse — no server, no Docker, production-grade SQL |
| **Performance scoring** | Composite carrier score (reliability + cost + coverage) |
| **RFM segmentation** | VIP / Loyal / Active / At Risk / Dormant customer health labels |
| **GitHub Actions CI/CD** | dbt build + test on every push — broken models never reach main |

---

## Architecture

```
Python Generator (generate_data.py)
        │
        ▼
DuckDB (warehouse.duckdb)
├── raw_shipments     (5,000 rows)
├── raw_warehouses    (5 rows)
├── raw_carriers      (6 rows)
└── raw_customers     (500 rows)
        │
        ▼
dbt — Staging Layer (cleaned + typed)
├── stg_shipments
├── stg_carriers
├── stg_warehouses
└── stg_customers
        │
        ▼
dbt — Marts Layer (business logic + KPIs)
├── mart_delivery_kpis        ← monthly on-time %, delays, costs
├── mart_carrier_performance  ← carrier rankings + performance score
├── mart_warehouse_ops        ← throughput, utilisation by warehouse
└── mart_customer_cohorts     ← RFM scores, VIP/Dormant labels
        │
        ▼
Power BI Dashboard
└── Connected to mart tables via DuckDB ODBC
```

---

## Project Structure

```
supply-chain-warehouse/
│
├── dbt_project.yml                   # dbt project config
├── profiles.yml                      # DuckDB connection
├── requirements.txt
│
├── models/
│   ├── raw/
│   │   └── sources.yml               # Source definitions + tests
│   ├── staging/
│   │   ├── stg_shipments.sql
│   │   ├── stg_carriers.sql
│   │   ├── stg_warehouses.sql
│   │   ├── stg_customers.sql
│   │   └── schema.yml                # Staging tests + docs
│   └── marts/
│       ├── mart_delivery_kpis.sql
│       ├── mart_carrier_performance.sql
│       ├── mart_warehouse_ops.sql
│       ├── mart_customer_cohorts.sql
│       └── schema.yml                # Mart tests + docs
│
├── scripts/
│   └── generate_data.py              # Generates 5,000 shipments → DuckDB
│
└── .github/
    └── workflows/
        └── ci.yml                    # dbt build + test on every push
```

---

## Getting Started

### Step 1 — Prerequisites

Python 3.11 installed. Verify:
```bash
python --version
```

### Step 2 — Setup

```bash
git clone https://github.com/YOUR_USERNAME/supply-chain-warehouse.git
cd supply-chain-warehouse
```

**Windows:**
```powershell
python -m venv venv
.\venv\Scripts\activate.bat
pip install -r requirements.txt
```

**Mac/Linux:**
```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### Step 3 — Generate data

```bash
python scripts/generate_data.py
```

Output:
```
[GENERATE] Connecting to DuckDB: warehouse.duckdb
[GENERATE] Creating raw_shipments...
[GENERATE] Loaded 5000 shipments
[GENERATE] ✅ All data loaded to warehouse.duckdb
  raw_shipments : 5,000 rows
  raw_warehouses: 5 rows
  raw_carriers  : 6 rows
  raw_customers : 500 rows
```

### Step 4 — Run dbt

```bash
dbt debug --profiles-dir .
dbt run --profiles-dir .
dbt test --profiles-dir .
```

Expected output:
```
Running with dbt=1.7.4
Found 8 models, 40 tests, 4 sources

Completed successfully

Done. PASS=8 WARN=0 ERROR=0 SKIP=0 TOTAL=8
```

Test results:
```
PASS=40 WARN=0 ERROR=0 SKIP=0 TOTAL=40
```

### Step 5 — Generate documentation

```bash
dbt docs generate --profiles-dir .
dbt docs serve --profiles-dir .
```

Open **http://localhost:8080** — interactive lineage graph + column documentation.

### Step 6 — Query the marts

```python
import duckdb
conn = duckdb.connect("warehouse.duckdb")

# Delivery KPIs
print(conn.execute("SELECT * FROM mart_delivery_kpis LIMIT 5").df())

# Carrier rankings
print(conn.execute("""
    SELECT carrier_name, service_tier, on_time_pct, performance_score, reliability_rank
    FROM mart_carrier_performance
    ORDER BY reliability_rank
""").df())

# Customer health
print(conn.execute("""
    SELECT customer_health, count(*) as customers, sum(total_spend_eur) as revenue
    FROM mart_customer_cohorts
    GROUP BY customer_health
    ORDER BY revenue DESC
""").df())
```

### Step 7 — Upload to GitHub

```bash
git init
git add .
git commit -m "Initial commit: Supply Chain Analytics Warehouse"
git remote add origin https://github.com/YOUR_USERNAME/supply-chain-warehouse.git
git branch -M main
git push -u origin main
```

GitHub Actions automatically runs `dbt build` + `dbt test` on every push.

---

## dbt Tests Implemented (40+)

| Test Type | What it checks | Count |
|---|---|---|
| `unique` | No duplicate PKs | 8 |
| `not_null` | Required fields populated | 15 |
| `accepted_values` | Status fields valid | 10 |
| `relationships` | FK integrity | 3 |
| Custom | Business logic | 4 |

---

## Mart Tables — Power BI Connection

Connect Power BI to DuckDB:
1. Download DuckDB ODBC driver: **https://duckdb.org/docs/api/odbc/windows**
2. Power BI → Get Data → ODBC
3. DSN: point to `warehouse.duckdb`
4. Import mart tables directly

Recommended visuals per mart:
- `mart_delivery_kpis` → Line chart (on_time_pct over time) + KPI cards
- `mart_carrier_performance` → Bar chart (performance_score) + Table
- `mart_warehouse_ops` → Stacked bar (utilisation by region) + Gauge
- `mart_customer_cohorts` → Donut chart (customer_health segments) + Scatter (RFM)

---

## Key Engineering Decisions

**Why DuckDB over PostgreSQL?**
DuckDB is a columnar analytical database — optimised for aggregation queries that power BI tools run. Zero setup, zero server, single file. In production this same dbt code runs on Snowflake, BigQuery or Redshift with only a profile change.

**Why 3 layers?**
Raw = source truth (never modified). Staging = cleaned, typed, renamed. Marts = business logic. Each layer has one job. When a business definition changes, only the mart model changes — staging and raw stay untouched.

**Why dbt tests on every model?**
Silent data quality failures are worse than noisy failures. A carrier_id that doesn't exist in raw_carriers, or a negative on_time_pct, would silently corrupt executive dashboards. Tests catch these before data reaches Power BI.

---

## Author

**Bharath Kumar Malluri** — Analytics Engineer · Data Engineer  
Berlin, Germany · malluribharat89@gmail.com  
[linkedin.com/in/malluri-bharath-563011212](https://linkedin.com/in/malluri-bharath-563011212)
