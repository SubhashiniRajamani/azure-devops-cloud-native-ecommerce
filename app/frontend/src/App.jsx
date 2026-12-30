
import { useEffect, useState } from "react";
import "./App.css";

function App() {
  const [products, setProducts] = useState([]);
  const [cart, setCart] = useState([]);
  const [error, setError] = useState("");

  useEffect(() => {
    fetch("/api/products")
      .then((response) => {
        if (!response.ok) {
          throw new Error("Unable to load products");
        }
        return response.json();
      })
      .then(setProducts)
      .catch((err) => setError(err.message));
  }, []);

  const total = cart.reduce(
    (sum, product) => sum + Number(product.price), 0
  );

  return (
    <main>
      <header>
        <h1>CloudCart</h1>
        <span>Cart ({cart.length})</span>
      </header>

      <section className="hero">
        <h2>Discover your next favourite gadget</h2>
        <p>Explore our electronics collection.</p>
      </section>

      <h2>Featured Products</h2>

      {error && <p className="error">{error}</p>}

      <section className="products">
        {products.map((product) => (
          <article className="product" key={product.id}>
            <h3>{product.name}</h3>
            <p className="price">₹{product.price}</p>
            <button onClick={() =>
              setCart([...cart, product])
            }>
              Add to Cart
            </button>
          </article>
        ))}
      </section>

      <section className="cart">
        <h2>Shopping Cart</h2>
        {cart.map((product, index) => (
          <div className="cart-item" key={index}>
            <span>{product.name} — ₹{product.price}</span>
            <button onClick={() =>
              setCart(cart.filter((_, i) => i !== index))
            }>
              Remove
            </button>
          </div>
        ))}
        <h3>Total: ₹{total}</h3>
      </section>
    </main>
  );
}

export default App;
