const db = require("../config/db");
const logger = require("../config/logger");

/**
 * Sends (inserts) a notification for a single user.
 * Accepts an optional MySQL transaction `connection`; falls back to `db`.
 */
async function sendNotification({
  userId,
  title,
  body,
  type = "general",
  priority = "high",
  orderId = null,
  connection = null,
}) {
  if (!userId) return;
  const executor = connection || db;
  try {
    await executor.execute(
      `INSERT INTO notifications (id, user_id, title, body, type, priority, order_id)
       VALUES (UUID(), ?, ?, ?, ?, ?, ?)`,
      [userId, title, body, type, priority, orderId],
    );
  } catch (err) {
    logger.error("Failed to send notification", {
      userId,
      type,
      orderId,
      error: err.message,
    });
  }
}

/**
 * Sends a notification to all users matching a given role (e.g. 'superadmin')
 * in a single INSERT ... SELECT query.
 */
async function notifyRole({
  role,
  title,
  body,
  type = "general",
  priority = "high",
  orderId = null,
  connection = null,
}) {
  const executor = connection || db;
  try {
    await executor.execute(
      `INSERT INTO notifications (id, user_id, title, body, type, priority, order_id)
       SELECT UUID(), id, ?, ?, ?, ?, ?
       FROM users
       WHERE role = ?`,
      [title, body, type, priority, orderId, role],
    );
  } catch (err) {
    logger.error("Failed to notify role", {
      role,
      type,
      error: err.message,
    });
  }
}

module.exports = {
  sendNotification,
  notifyRole,
};
