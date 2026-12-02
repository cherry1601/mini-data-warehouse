"""run_queries.py - runs every query in SQL/queries.sql and prints the results."""

from pathlib import Path

import duckdb
import pandas as pd

pd.set_option("display.width", 200)
pd.set_option("display.max_columns", 20)

con = duckdb.connect("warehouse.duckdb", read_only=True)
text = Path("SQL/queries.sql").read_text(encoding="utf-8")

for chunk in text.split(";"):
    query = chunk.strip()
    if not query:
        continue
    title = query.splitlines()[0]
    print("\n" + "=" * 70)
    print(title)
    print("=" * 70)
    print(con.execute(query).df().head(15).to_string(index=False))

con.close()