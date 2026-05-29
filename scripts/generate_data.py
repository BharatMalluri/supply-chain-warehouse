"""
generate_data.py
----------------
Generates realistic supply chain / logistics data and loads into DuckDB.

Telugu lo:
    Real world lo DHL/DB Schenker systems నుండి data వస్తుంది.
    Here we simulate చేస్తున్నాం — same structure, same problems.

Tables generated:
    raw_shipments   → shipment events (created, in_transit, delivered, delayed)
    raw_warehouses  → warehouse locations and capacity
    raw_carriers    → carrier companies (DHL, FedEx, UPS etc)
    raw_customers   → customer orders
"""

import random
import uuid
from datetime import datetime, timedelta
import duckdb
import os

# ── Config ────────────────────────────────────────────────────────────────────
DB_PATH = "warehouse.duckdb"
SEED = 42
random.seed(SEED)

# German cities — realistic for German logistics company
GERMAN_CITIES = [
    "Berlin", "Hamburg", "Munich", "Cologne", "Frankfurt",
    "Stuttgart", "Düsseldorf", "Leipzig", "Dortmund", "Bremen",
    "Dresden", "Hannover", "Nuremberg", "Duisburg", "Bochum"
]

CARRIERS = [
    {"carrier_id": "C001", "name": "DHL Express", "country": "DE", "tier": "premium"},
    {"carrier_id": "C002", "name": "DB Schenker", "country": "DE", "tier": "standard"},
    {"carrier_id": "C003", "name": "Hermes", "country": "DE", "tier": "economy"},
    {"carrier_id": "C004", "name": "DPD Germany", "country": "DE", "tier": "standard"},
    {"carrier_id": "C005", "name": "GLS Germany", "country": "DE", "tier": "economy"},
    {"carrier_id": "C006", "name": "UPS Germany", "country": "DE", "tier": "premium"},
]

WAREHOUSES = [
    {"warehouse_id": "W001", "name": "Berlin Central Hub", "city": "Berlin", "capacity": 50000, "region": "East"},
    {"warehouse_id": "W002", "name": "Hamburg Port Hub", "city": "Hamburg", "capacity": 75000, "region": "North"},
    {"warehouse_id": "W003", "name": "Munich South Hub", "city": "Munich", "capacity": 60000, "region": "South"},
    {"warehouse_id": "W004", "name": "Frankfurt Air Hub", "city": "Frankfurt", "capacity": 80000, "region": "West"},
    {"warehouse_id": "W005", "name": "Cologne Rhine Hub", "city": "Cologne", "capacity": 45000, "region": "West"},
]

PRODUCT_CATEGORIES = ["Electronics", "Clothing", "Food", "Automotive", "Medical", "Industrial"]
SHIPMENT_STATUSES = ["DELIVERED", "DELIVERED", "DELIVERED", "DELAYED", "IN_TRANSIT", "CANCELLED"]


def random_date(start_days_ago: int = 365, end_days_ago: int = 0) -> datetime:
    delta = random.randint(end_days_ago, start_days_ago)
    return datetime.utcnow() - timedelta(days=delta)


def generate_shipments(n: int = 5000) -> list[dict]:
    """
    Generates shipment records.
    Telugu lo: Every shipment has origin, destination, carrier, warehouse, delivery status.
    ~15% delayed rate — realistic for German logistics.
    """
    shipments = []
    base_date = datetime.utcnow() - timedelta(days=365)

    for i in range(n):
        created_at = base_date + timedelta(days=random.uniform(0, 365))
        carrier = random.choice(CARRIERS)
        warehouse = random.choice(WAREHOUSES)

        # Delivery time varies by carrier tier
        if carrier["tier"] == "premium":
            expected_days = random.randint(1, 3)
        elif carrier["tier"] == "standard":
            expected_days = random.randint(2, 5)
        else:
            expected_days = random.randint(3, 7)

        expected_delivery = created_at + timedelta(days=expected_days)

        # ~15% delayed
        status = random.choice(SHIPMENT_STATUSES)
        if status == "DELIVERED":
            # Some delivered early, some late
            delay_days = random.choice([-1, 0, 0, 0, 1, 2, 3])
            actual_delivery = expected_delivery + timedelta(days=delay_days)
            is_on_time = actual_delivery <= expected_delivery
        elif status == "DELAYED":
            actual_delivery = None
            is_on_time = False
            delay_days = random.randint(1, 10)
        else:
            actual_delivery = None
            is_on_time = None
            delay_days = 0

        weight_kg = round(random.uniform(0.1, 500.0), 2)
        distance_km = random.randint(50, 2000)
        cost_eur = round(weight_kg * 0.5 + distance_km * 0.1 + random.uniform(5, 50), 2)

        shipments.append({
            "shipment_id": f"SHP{str(i+1).zfill(6)}",
            "customer_id": f"CUST{random.randint(1, 500):04d}",
            "carrier_id": carrier["carrier_id"],
            "origin_warehouse_id": warehouse["warehouse_id"],
            "origin_city": warehouse["city"],
            "destination_city": random.choice(GERMAN_CITIES),
            "product_category": random.choice(PRODUCT_CATEGORIES),
            "weight_kg": weight_kg,
            "distance_km": distance_km,
            "cost_eur": cost_eur,
            "status": status,
            "created_at": created_at.isoformat(),
            "expected_delivery_date": expected_delivery.date().isoformat(),
            "actual_delivery_date": actual_delivery.date().isoformat() if actual_delivery else None,
            "is_on_time": is_on_time,
            "delay_days": delay_days if status in ["DELAYED", "DELIVERED"] else None,
            "expected_delivery_days": expected_days,
        })

    return shipments


def generate_customers(n: int = 500) -> list[dict]:
    """Generates customer records."""
    customers = []
    customer_types = ["B2B", "B2B", "B2C"]  # More B2B — German market reality

    for i in range(n):
        customer_type = random.choice(customer_types)
        customers.append({
            "customer_id": f"CUST{str(i+1).zfill(4)}",
            "customer_name": f"{'Company' if customer_type == 'B2B' else 'Customer'} {i+1}",
            "customer_type": customer_type,
            "city": random.choice(GERMAN_CITIES),
            "country": "DE",
            "segment": random.choice(["Enterprise", "SMB", "Individual"]),
            "created_at": random_date(730, 30).isoformat(),
        })

    return customers


def load_to_duckdb():
    """
    Loads all data into DuckDB.
    Telugu lo: DuckDB అంటే file-based warehouse —
    PostgreSQL లాగా server అక్కర్లేదు, just one .duckdb file.
    """
    print(f"\n[GENERATE] Connecting to DuckDB: {DB_PATH}")
    conn = duckdb.connect(DB_PATH)

    # ── Raw Shipments ─────────────────────────────────────────────────────────
    print("[GENERATE] Creating raw_shipments...")
    shipments = generate_shipments(5000)

    conn.execute("DROP TABLE IF EXISTS raw_shipments")
    conn.execute("""
        CREATE TABLE raw_shipments (
            shipment_id             VARCHAR PRIMARY KEY,
            customer_id             VARCHAR,
            carrier_id              VARCHAR,
            origin_warehouse_id     VARCHAR,
            origin_city             VARCHAR,
            destination_city        VARCHAR,
            product_category        VARCHAR,
            weight_kg               DOUBLE,
            distance_km             INTEGER,
            cost_eur                DOUBLE,
            status                  VARCHAR,
            created_at              VARCHAR,
            expected_delivery_date  VARCHAR,
            actual_delivery_date    VARCHAR,
            is_on_time              BOOLEAN,
            delay_days              INTEGER,
            expected_delivery_days  INTEGER
        )
    """)

    conn.executemany("""
        INSERT INTO raw_shipments VALUES (
            ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
        )
    """, [list(s.values()) for s in shipments])

    print(f"[GENERATE] Loaded {len(shipments)} shipments")

    # ── Raw Warehouses ────────────────────────────────────────────────────────
    print("[GENERATE] Creating raw_warehouses...")
    conn.execute("DROP TABLE IF EXISTS raw_warehouses")
    conn.execute("""
        CREATE TABLE raw_warehouses (
            warehouse_id    VARCHAR PRIMARY KEY,
            name            VARCHAR,
            city            VARCHAR,
            capacity        INTEGER,
            region          VARCHAR
        )
    """)
    conn.executemany(
        "INSERT INTO raw_warehouses VALUES (?, ?, ?, ?, ?)",
        [list(w.values()) for w in WAREHOUSES]
    )

    # ── Raw Carriers ──────────────────────────────────────────────────────────
    print("[GENERATE] Creating raw_carriers...")
    conn.execute("DROP TABLE IF EXISTS raw_carriers")
    conn.execute("""
        CREATE TABLE raw_carriers (
            carrier_id  VARCHAR PRIMARY KEY,
            name        VARCHAR,
            country     VARCHAR,
            tier        VARCHAR
        )
    """)
    conn.executemany(
        "INSERT INTO raw_carriers VALUES (?, ?, ?, ?)",
        [list(c.values()) for c in CARRIERS]
    )

    # ── Raw Customers ─────────────────────────────────────────────────────────
    print("[GENERATE] Creating raw_customers...")
    customers = generate_customers(500)
    conn.execute("DROP TABLE IF EXISTS raw_customers")
    conn.execute("""
        CREATE TABLE raw_customers (
            customer_id     VARCHAR PRIMARY KEY,
            customer_name   VARCHAR,
            customer_type   VARCHAR,
            city            VARCHAR,
            country         VARCHAR,
            segment         VARCHAR,
            created_at      VARCHAR
        )
    """)
    conn.executemany(
        "INSERT INTO raw_customers VALUES (?, ?, ?, ?, ?, ?, ?)",
        [list(c.values()) for c in customers]
    )

    conn.close()

    print(f"\n[GENERATE] ✅ All data loaded to {DB_PATH}")
    print(f"  raw_shipments : {len(shipments):,} rows")
    print(f"  raw_warehouses: {len(WAREHOUSES)} rows")
    print(f"  raw_carriers  : {len(CARRIERS)} rows")
    print(f"  raw_customers : {len(customers):,} rows")


if __name__ == "__main__":
    load_to_duckdb()
