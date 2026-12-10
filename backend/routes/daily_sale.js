const express = require("express");
const router = express.Router();
const crypto = require("crypto");
const db = require("../config/db");
const authMiddleware = require("../middleware/authmiddleware");
const { sendNotification } = require("../utils/notificationHelper");
const { sendDailySaleOrderEmail } = require("../daily_sale/email_notifier");

// GET /api/daily-sale/items?admin_id=...
router.get("/items", authMiddleware, async (req, res) => {
  try {
    const { admin_id } = req.query;
    let query = `
      SELECT d.*, u.name AS center_name, u.city, u.address AS center_address
      FROM daily_meat_items d
      JOIN users u ON u.id = d.admin_id
      WHERE d.is_active = 1 AND d.available_kg > 0
    `;
    const params = [];
    if (admin_id) {
      query += " AND d.admin_id = ?";
      params.push(admin_id);
    }
    query += " ORDER BY d.created_at DESC";
    const [rows] = await db.query(query, params);
    res.json({ items: rows });
  } catch (err) {
    console.error("Failed to fetch daily sale items:", err);
    res.status(500).json({ message: "Failed to fetch daily sale items" });
  }
});

// POST /api/daily-sale/items (Admin adds fresh Zabiha meat stock)
router.post("/items", authMiddleware, async (req, res) => {
  try {
    const adminId = req.user.id;
    const { animal_type, cut_type, price_per_kg, available_kg, slaughter_date } =
      req.body;

    if (!animal_type || !cut_type || !price_per_kg || !available_kg) {
      return res.status(400).json({
        message:
          "animal_type, cut_type, price_per_kg, and available_kg are required",
      });
    }

    const id = crypto.randomUUID();
    const date = slaughter_date || new Date().toISOString().slice(0, 10);

    await db.execute(
      `INSERT INTO daily_meat_items
       (id, admin_id, animal_type, cut_type, price_per_kg, available_kg, slaughter_date, zabiha_verified, is_active)
       VALUES (?, ?, ?, ?, ?, ?, ?, 1, 1)`,
      [id, adminId, animal_type, cut_type, price_per_kg, available_kg, date],
    );

    res.status(201).json({ message: "Daily meat item added", id });
  } catch (err) {
    console.error("Failed to add daily sale item:", err);
    res.status(500).json({ message: "Failed to add daily sale item" });
  }
});

// POST /api/daily-sale/orders (User buys exact weight after slaughter - no Gharar)
router.post("/orders", authMiddleware, async (req, res) => {
  const userId = req.user.id;
  const { item_id, weight_kg, payment_method = "Cash", address = "" } = req.body;

  if (!item_id || !weight_kg || Number(weight_kg) <= 0) {
    return res
      .status(400)
      .json({ message: "Valid item_id and positive weight_kg are required" });
  }

  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();

    const [items] = await conn.execute(
      "SELECT * FROM daily_meat_items WHERE id = ? AND is_active = 1 FOR UPDATE",
      [item_id],
    );

    if (!items.length) {
      await conn.rollback();
      return res.status(404).json({ message: "Meat item not found" });
    }

    const item = items[0];
    if (Number(item.available_kg) < Number(weight_kg)) {
      await conn.rollback();
      return res.status(400).json({
        message: `Only ${item.available_kg} kg available`,
      });
    }

    const totalPrice = Number(item.price_per_kg) * Number(weight_kg);
    const orderId = crypto.randomUUID();

    await conn.execute(
      `UPDATE daily_meat_items SET available_kg = available_kg - ? WHERE id = ?`,
      [weight_kg, item_id],
    );

    await conn.execute(
      `INSERT INTO daily_meat_orders
       (id, user_id, admin_id, item_id, weight_kg, total_price, payment_method, address)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [orderId, userId, item.admin_id, item_id, weight_kg, totalPrice, payment_method, address],
    );

    await sendNotification({
      userId: item.admin_id,
      title: "🥩 New Daily Meat Order",
      body: `Order #${orderId.slice(0, 8)}: ${weight_kg} kg ${item.animal_type} (${item.cut_type})`,
      type: "daily_sale_order",
      orderId,
      connection: conn,
    });

    await conn.commit();

    // Fetch admin & customer emails and send via self-hosted email server (non-blocking)
    db.query("SELECT id, email FROM users WHERE id IN (?, ?)", [
      item.admin_id,
      userId,
    ])
      .then(([users]) => {
        const adminEmail = users.find((u) => u.id === item.admin_id)?.email;
        const customerEmail = users.find((u) => u.id === userId)?.email;
        return sendDailySaleOrderEmail({
          adminEmail,
          customerEmail,
          orderId,
          animalType: item.animal_type,
          cutType: item.cut_type,
          weightKg: weight_kg,
          totalPrice,
        });
      })
      .catch((e) => console.error("Daily sale email lookup failed:", e.message));

    res.status(201).json({
      message: "Daily meat order placed successfully",
      orderId,
      totalPrice,
    });
  } catch (err) {
    await conn.rollback();
    console.error("Failed to place daily meat order:", err);
    res.status(500).json({ message: "Failed to place daily meat order" });
  } finally {
    conn.release();
  }
});

// GET /api/daily-sale/orders/my
router.get("/orders/my", authMiddleware, async (req, res) => {
  try {
    const [rows] = await db.query(
      `SELECT o.*, d.animal_type, d.cut_type, d.price_per_kg, u.name AS center_name
       FROM daily_meat_orders o
       JOIN daily_meat_items d ON d.id = o.item_id
       JOIN users u ON u.id = o.admin_id
       WHERE o.user_id = ?
       ORDER BY o.created_at DESC`,
      [req.user.id],
    );
    res.json({ orders: rows });
  } catch (err) {
    console.error("Failed to fetch daily meat orders:", err);
    res.status(500).json({ message: "Failed to fetch daily meat orders" });
  }
});

module.exports = router;
