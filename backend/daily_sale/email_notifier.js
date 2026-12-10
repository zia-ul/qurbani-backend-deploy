const { dispatchEmail } = require("../src/email_service");

/**
 * Sends a Daily Meat Sale order confirmation email via the self-hosted
 * email relay (`aiconfidencecure.com`) to both the center admin and customer.
 */
async function sendDailySaleOrderEmail({
  adminEmail,
  customerEmail,
  orderId,
  animalType,
  cutType,
  weightKg,
  totalPrice,
}) {
  const shortId = orderId.slice(0, 8);
  const subject = `🥩 New Daily Meat Order #${shortId} (${weightKg} kg ${animalType})`;
  const text = `Order #${shortId}\nItem: ${weightKg} kg ${animalType} (${cutType})\nTotal: ${totalPrice}\nZabiha Verified Fresh Meat.`;
  const html = `
    <div style="font-family: Arial, sans-serif; padding: 16px;">
      <h2 style="color: #1B5E20;">🥩 Daily Meat Order #${shortId}</h2>
      <p><strong>Item:</strong> ${weightKg} kg ${animalType} (${cutType})</p>
      <p><strong>Total Price:</strong> ${totalPrice}</p>
      <p><strong>Status:</strong> Zabiha Verified · Fresh Daily Stock</p>
    </div>
  `;

  const recipients = [adminEmail, customerEmail].filter(Boolean);
  for (const to of recipients) {
    try {
      await dispatchEmail({ to, subject, html, text });
    } catch (err) {
      console.error("Daily sale email failed for", to, err.message);
    }
  }
}

module.exports = { sendDailySaleOrderEmail };
