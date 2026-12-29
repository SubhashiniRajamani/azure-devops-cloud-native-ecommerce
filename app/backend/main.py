
from fastapi import FastAPI, HTTPException

app = FastAPI(
    title="CloudCart API",
    description="Cloud-native e-commerce backend",
    version="1.0.0"
)

products = [
    {"id": 1, "name": "Wireless Headphones", "price": 2499},
    {"id": 2, "name": "Mechanical Keyboard", "price": 3999},
    {"id": 3, "name": "Wireless Mouse", "price": 1299},
    {"id": 4, "name": "Smart Watch", "price": 4999}
]


@app.get("/")
def home():
    return {"message": "Welcome to CloudCart API"}


@app.get("/health")
def health():
    return {
        "status": "healthy",
        "service": "cloudcart-backend"
    }


@app.get("/api/products")
def get_products():
    return products


@app.get("/api/products/{product_id}")
def get_product(product_id: int):
    for product in products:
        if product["id"] == product_id:
            return product

    raise HTTPException(
        status_code=404,
        detail="Product not found"
    )
