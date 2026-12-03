# Mini Data Warehouse

An end-to-end data engineering project. Raw e-commerce data is cleaned with
Python, stored as Parquet, modeled into a star schema in DuckDB, and analyzed
with SQL.

## Problem
The Olist dataset is spread across 9 CSV files with duplicates, nulls and text
dates. This project turns it into a clean, query-ready warehouse that answers
business questions.

## Tech stack
Python, pandas, DuckDB, SQL, Parquet, Git

## Architecture
Raw CSV -> Python ETL -> Parquet -> DuckDB (star schema) -> SQL analysis

## Schema
Grain of the fact table: one row per order item.

```
dim_customer ─┐
dim_product  ─┼─ fact_orders ─ dim_date
dim_seller   ─┘
```

## How to run
1. Download the Olist dataset from Kaggle into `data/raw/`
2. `python -m pip install -r requirements.txt`
3. `python etl.py`
4. `python build_warehouse.py`
5. `python run_queries.py`

## Key insights
1. **<Insight 1>**
2. **<Insight 2>**
3. **<Insight 3>**

## Design decisions
- Kept NULL delivery dates for undelivered orders, because the missing value carries meaning.
- Used `customer_unique_id` (not `customer_id`) to count repeat customers, since `customer_id` changes with every order.