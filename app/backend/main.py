
import os
import psycopg

from fastapi import FastAPI, HTTPException
from psycopg.rows import dict_row

app = FastAPI(
    title="CloudCart API",
    version="2.0.0"
)


def get_connection():
    return psycopg.connect(
        host=os.getenv("DB_HOST", "db"),
        port=int(os.getenv("DB_PORT", "5432")),
        dbname=os.getenv("DB_NAME", "cloudcart"),
        user=os.getenv("DB_USER", "cloudcart"),
        password=os.environ["DB_PASSWORD"],
        connect_timeout=5,
        row_factory=dict_row
    )


@app.get("/")
def home():
    return {"message": "Welcome to CloudCart API"}


@app.get("/health")
def health():
    return {
        "status": "healthy",
        "service": "cloudcart-backend"
    }


@app.get("/ready")
def ready():
    try:
        with get_connection() as conn:
            with conn.cursor() as cursor:
                cursor.execute("SELECT 1")

        return {"status": "ready", "database": "connected"}

    except psycopg.Error:
        raise HTTPException(
            status_code=503,
            detail="Database unavailable"
        )


@app.get("/api/products")
def get_products():
    with get_connection() as conn:
        with conn.cursor() as cursor:
            cursor.execute(
                "SELECT id, name, price FROM products ORDER BY id"
            )
            return cursor.fetchall()


@app.get("/api/products/{product_id}")
def get_product(product_id: int):
    with get_connection() as conn:
        with conn.cursor() as cursor:
            cursor.execute(
                "SELECT id, name, price FROM products WHERE id = %s",
                (product_id,)
            )
            product = cursor.fetchone()

    if product is None:
        raise HTTPException(
            status_code=404,
            detail="Product not found"
        )

    return product
