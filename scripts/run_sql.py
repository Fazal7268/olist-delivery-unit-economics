"""Load Olist CSVs into PostgreSQL and execute SQL scripts."""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import sys

import pandas as pd
import psycopg

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
SCHEMA_SQL = ROOT / "sql" / "00_schema.sql"

# Load parent tables before child tables to satisfy foreign key constraints.
LOAD_ORDER = [
    ("olist_customers_dataset", "olist_customers_dataset.csv"),
    ("olist_sellers_dataset", "olist_sellers_dataset.csv"),
    ("olist_products_dataset", "olist_products_dataset.csv"),
    ("product_category_name_translation", "product_category_name_translation.csv"),
    ("olist_geolocation_dataset", "olist_geolocation_dataset.csv"),
    ("olist_orders_dataset", "olist_orders_dataset.csv"),
    ("olist_order_items_dataset", "olist_order_items_dataset.csv"),
    ("olist_order_payments_dataset", "olist_order_payments_dataset.csv"),
    ("olist_order_reviews_dataset", "olist_order_reviews_dataset.csv"),
]


def get_dsn() -> str:
    dsn = os.getenv("DATABASE_URL")
    if not dsn:
        print("ERROR: DATABASE_URL environment variable is not set.")
        print('Example (PowerShell): $env:DATABASE_URL="postgresql://postgres:your_password@localhost:5432/olist"')
        sys.exit(1)
    return dsn


def init_db() -> None:
    """Create schema and bulk-load all 9 Olist CSV files into PostgreSQL via COPY."""
    missing = [csv for _, csv in LOAD_ORDER if not (DATA_DIR / csv).exists()]
    if missing:
        print("Missing CSV files in data/:")
        for m in missing:
            print(f"  - {m}")
        sys.exit(1)

    dsn = get_dsn()
    schema_sql = SCHEMA_SQL.read_text(encoding="utf-8")

    with psycopg.connect(dsn) as conn:
        with conn.cursor() as cur:
            cur.execute(schema_sql)
            for table_name, csv_name in LOAD_ORDER:
                csv_path = DATA_DIR / csv_name
                with csv_path.open("rb") as f:
                    with cur.copy(f"COPY {table_name} FROM STDIN WITH (FORMAT CSV, HEADER TRUE)") as copy:
                        while chunk := f.read(1024 * 1024):
                            copy.write(chunk)
                cur.execute(f"SELECT COUNT(*) FROM {table_name};")
                count = cur.fetchone()[0]
                print(f"Loaded {table_name}: {count:,} rows")
        conn.commit()
    print("\nPostgreSQL database initialized successfully.")


def run_sql_file(sql_path: Path) -> None:
    """Execute semicolon-delimited statements in a SQL file and print query results."""
    dsn = get_dsn()
    sql_text = sql_path.read_text(encoding="utf-8")
    statements = [s.strip() for s in sql_text.split(";") if s.strip()]

    with psycopg.connect(dsn) as conn:
        with conn.cursor() as cur:
            for idx, stmt in enumerate(statements, start=1):
                lines = [line for line in stmt.splitlines() if not line.strip().startswith("--")]
                if not lines:
                    continue
                print(f"\n--- Statement {idx} ---")
                cur.execute(stmt)
                if cur.description is not None:
                    cols = [desc[0] for desc in cur.description]
                    rows = cur.fetchall()
                    df = pd.DataFrame(rows, columns=cols)
                    print(df.to_string(index=False))
                else:
                    print("OK")
        conn.commit()


def main() -> None:
    parser = argparse.ArgumentParser(description="Olist PostgreSQL runner")
    parser.add_argument("--init", action="store_true", help="Create schema and load CSVs from data/ into PostgreSQL")
    parser.add_argument("sql_file", nargs="?", help="Path to SQL file to execute")
    args = parser.parse_args()

    if args.init:
        init_db()
    if args.sql_file:
        run_sql_file(Path(args.sql_file))
    if not args.init and not args.sql_file:
        parser.print_help()


if __name__ == "__main__":
    main()
