"""
etl.py - Extract, Transform, Load for the Olist e-commerce dataset.

Extract:   read raw CSVs from data/raw/
Transform: remove duplicates, handle nulls, fix data types, add derived columns
Load:      write cleaned tables as Parquet files to data/clean/

Run:  python etl.py
"""

from pathlib import Path

import pandas as pd

RAW_DIR = Path("data/raw")
CLEAN_DIR = Path("data/clean")


# ---------------------------------------------------------------- helpers
def extract(filename: str) -> pd.DataFrame:
    """Read one raw CSV."""
    path = RAW_DIR / filename
    if not path.exists():
        raise FileNotFoundError(
            f"{path} not found. Check that the CSVs are directly inside data/raw/"
        )
    return pd.read_csv(path)


def report(name: str, before: pd.DataFrame, after: pd.DataFrame) -> None:
    """Print a small data-quality summary."""
    print(
        f"[{name:<12}] rows {len(before):>7,} -> {len(after):>7,} "
        f"| duplicates removed: {len(before) - len(after):,} "
        f"| nulls left: {int(after.isna().sum().sum()):,}"
    )


def load(df: pd.DataFrame, name: str) -> None:
    """Write a cleaned table to Parquet."""
    CLEAN_DIR.mkdir(parents=True, exist_ok=True)
    df.to_parquet(CLEAN_DIR / f"{name}.parquet", index=False)


# -------------------------------------------------------------- transforms
def transform_orders(raw: pd.DataFrame) -> pd.DataFrame:
    df = raw.drop_duplicates(subset="order_id").copy()

    date_cols = [
        "order_purchase_timestamp",
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "order_estimated_delivery_date",
    ]
    for col in date_cols:
        df[col] = pd.to_datetime(df[col], errors="coerce")

    df["order_status"] = df["order_status"].str.lower().str.strip()

    delivered = df["order_delivered_customer_date"]
    df["delivery_days"] = (delivered - df["order_purchase_timestamp"]).dt.days
    df["delivery_delay_days"] = (
        delivered - df["order_estimated_delivery_date"]
    ).dt.days  # positive = late
    df["is_late"] = delivered > df["order_estimated_delivery_date"]
    df["purchase_year"] = df["order_purchase_timestamp"].dt.year
    df["purchase_month"] = df["order_purchase_timestamp"].dt.month

    # Undelivered orders legitimately have no delivery date, so those NULLs stay.
    return df


def transform_customers(raw: pd.DataFrame) -> pd.DataFrame:
    df = raw.drop_duplicates(subset="customer_id").copy()
    df["customer_city"] = df["customer_city"].str.title().str.strip()
    df["customer_state"] = df["customer_state"].str.upper().str.strip()
    df["customer_zip_code_prefix"] = df["customer_zip_code_prefix"].astype(str).str.zfill(5)
    return df


def transform_order_items(raw: pd.DataFrame) -> pd.DataFrame:
    df = raw.drop_duplicates(subset=["order_id", "order_item_id"]).copy()
    df["shipping_limit_date"] = pd.to_datetime(df["shipping_limit_date"], errors="coerce")
    df["price"] = df["price"].astype("float64")
    df["freight_value"] = df["freight_value"].astype("float64")
    df["total_item_value"] = df["price"] + df["freight_value"]
    return df


def transform_payments(raw: pd.DataFrame) -> pd.DataFrame:
    df = raw.drop_duplicates(subset=["order_id", "payment_sequential"]).copy()
    df["payment_type"] = df["payment_type"].str.lower().str.strip()
    df["payment_value"] = df["payment_value"].astype("float64")
    df = df[df["payment_type"] != "not_defined"]
    return df


def transform_reviews(raw: pd.DataFrame) -> pd.DataFrame:
    df = raw.drop_duplicates(subset="review_id").copy()
    df["review_creation_date"] = pd.to_datetime(df["review_creation_date"], errors="coerce")
    df["review_answer_timestamp"] = pd.to_datetime(df["review_answer_timestamp"], errors="coerce")
    df["review_comment_title"] = df["review_comment_title"].fillna("")
    df["review_comment_message"] = df["review_comment_message"].fillna("")
    df["has_comment"] = df["review_comment_message"].str.len() > 0
    return df


def transform_products(raw: pd.DataFrame, translation: pd.DataFrame) -> pd.DataFrame:
    df = raw.drop_duplicates(subset="product_id").copy()

    # The source has a typo ("lenght"); fix the column names
    df = df.rename(
        columns={
            "product_name_lenght": "product_name_length",
            "product_description_lenght": "product_description_length",
        }
    )

    df = df.merge(translation, on="product_category_name", how="left")
    df["product_category_name_english"] = df["product_category_name_english"].fillna(
        df["product_category_name"]
    )
    df["product_category_name_english"] = df["product_category_name_english"].fillna("unknown")

    for col in ["product_weight_g", "product_length_cm", "product_height_cm", "product_width_cm"]:
        df[col] = df[col].fillna(df[col].median())

    return df


def transform_sellers(raw: pd.DataFrame) -> pd.DataFrame:
    df = raw.drop_duplicates(subset="seller_id").copy()
    df["seller_city"] = df["seller_city"].str.title().str.strip()
    df["seller_state"] = df["seller_state"].str.upper().str.strip()
    df["seller_zip_code_prefix"] = df["seller_zip_code_prefix"].astype(str).str.zfill(5)
    return df


# -------------------------------------------------------------------- main
def main() -> None:
    print("=== EXTRACT ===")
    raw = {
        "orders": extract("olist_orders_dataset.csv"),
        "customers": extract("olist_customers_dataset.csv"),
        "order_items": extract("olist_order_items_dataset.csv"),
        "payments": extract("olist_order_payments_dataset.csv"),
        "reviews": extract("olist_order_reviews_dataset.csv"),
        "products": extract("olist_products_dataset.csv"),
        "sellers": extract("olist_sellers_dataset.csv"),
        "translation": extract("product_category_name_translation.csv"),
    }

    print("\n=== TRANSFORM ===")
    clean = {
        "orders": transform_orders(raw["orders"]),
        "customers": transform_customers(raw["customers"]),
        "order_items": transform_order_items(raw["order_items"]),
        "payments": transform_payments(raw["payments"]),
        "reviews": transform_reviews(raw["reviews"]),
        "products": transform_products(raw["products"], raw["translation"]),
        "sellers": transform_sellers(raw["sellers"]),
    }
    for name, df in clean.items():
        report(name, raw[name], df)

    print("\n=== LOAD ===")
    for name, df in clean.items():
        load(df, name)
        print(f"saved {CLEAN_DIR / (name + '.parquet')}")

    print("\nDone. Next step: design the star schema in DuckDB.")


if __name__ == "__main__":
    main()