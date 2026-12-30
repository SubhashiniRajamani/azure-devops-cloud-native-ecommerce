
CREATE TABLE IF NOT EXISTS products (
    id SERIAL PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    price NUMERIC(10, 2) NOT NULL
);

INSERT INTO products (id, name, price)
VALUES
    (1, 'Wireless Headphones', 2499),
    (2, 'Mechanical Keyboard', 3999),
    (3, 'Wireless Mouse', 1299),
    (4, 'Smart Watch', 4999),
    (5, 'Bluetooth Speaker', 1999),
    (6, 'USB-C Hub', 1599)
ON CONFLICT (id) DO NOTHING;

SELECT setval(
    pg_get_serial_sequence('products', 'id'),
    (SELECT MAX(id) FROM products)
);
