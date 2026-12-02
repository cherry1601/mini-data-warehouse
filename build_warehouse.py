"""build_warehouse.py - builds warehouse.duckdb from the Parquet files."""

from pathlib import Path

import duckdb

con = duckdb.connect("warehouse.duckdb")
con.execute(Path("sql/schema.sql").read_text(encoding="utf-8"))

print("Warehouse built. Row counts:")
for table in ["dim_customer", "dim_product", "dim_seller", "dim_date", "fact_orders"]:
    n = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
    print(f"  {table:<14} {n:>8,}")

con.close()