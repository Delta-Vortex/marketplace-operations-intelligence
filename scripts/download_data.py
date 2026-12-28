"""Download the Olist dataset from Kaggle and verify the checksum of every file used."""
import hashlib
import io
import urllib.request
import zipfile
from pathlib import Path

URL = "https://www.kaggle.com/api/v1/datasets/download/olistbr/brazilian-ecommerce"
TARGET = Path(__file__).resolve().parents[1] / "data" / "raw"
SHA256 = {
    "olist_customers_dataset.csv": "983a422239e1712ded753b3bf9ecf47dc73f144d306029dcfa99e70a226883d2",
    "olist_order_items_dataset.csv": "0bc4d068c4fe38cbb01bd90e8746e3c613fe7b4baef75fab7b0e329701c3e279",
    "olist_order_payments_dataset.csv": "4f713964f2815dbbaa40b9488268c55aac3627bfce5aa96cf58d1f3616de3cc0",
    "olist_order_reviews_dataset.csv": "012b61c7593e34f51fa614efdf802b9c7056ce6aae5307ddb93236e7cfc797d7",
    "olist_orders_dataset.csv": "8df58ef3d2d7e9944010f7beecd9b75367f5588ec6e3c91cec19ae3345ef9ecf",
    "olist_products_dataset.csv": "3e6569628a17fbc75fd206ee357b59e20364b9afa90f5b6cd5b4d624c58aa9cc",
    "olist_sellers_dataset.csv": "1f643d2b950373b85735e7794b20986f528d7a000432e7c6f9bcbb44d0846a0e",
    "product_category_name_translation.csv": "a81f0d1f27b27e7293f761bc79e3ce8f348ee39c4b3ed3e49bde38f478586278",
}


def wrong_files() -> list[str]:
    return [name for name, expected in SHA256.items()
            if not (TARGET / name).exists()
            or hashlib.sha256((TARGET / name).read_bytes()).hexdigest() != expected]


def main() -> None:
    if not wrong_files():
        print(f"Already present, {len(SHA256)} checksums OK: {TARGET}")
        return
    print(f"Downloading {URL}")
    with urllib.request.urlopen(URL, timeout=300) as response:
        archive = zipfile.ZipFile(io.BytesIO(response.read()))
    TARGET.mkdir(parents=True, exist_ok=True)
    for name in SHA256:
        (TARGET / name).write_bytes(archive.read(name))
    if wrong_files():
        raise SystemExit(f"Checksum mismatch, the source differs from the version this project was built on: {wrong_files()}")
    print(f"Saved, {len(SHA256)} checksums OK: {TARGET}")


if __name__ == "__main__":
    main()
