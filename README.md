# mini-data-warehouse
End-to-end mini data warehouse: Python ETL on Olist e-commerce data → Parquet → DuckDB star schema → SQL analytics with window functions.
dim_customer ─┐
dim_product  ─┼─ fact_orders ─ dim_date
dim_seller   ─┘