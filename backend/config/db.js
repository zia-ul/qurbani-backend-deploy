require("dotenv").config();

if (process.env.DATABASE_URL) {
  const { Pool } = require("pg");
  const pgPool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ssl: { rejectUnauthorized: false },
  });

  function convertSql(sql) {
    let idx = 0;
    return sql
      .replace(/UUID\(\)/gi, "gen_random_uuid()::text")
      .replace(/\?/g, () => `$${++idx}`);
  }

  function wrapClient(client) {
    return {
      async query(sql, params = []) {
        const res = await client.query(convertSql(sql), params);
        return [res.rows, { affectedRows: res.rowCount, insertId: res.rows?.[0]?.id }];
      },
      async execute(sql, params = []) {
        const res = await client.query(convertSql(sql), params);
        return [res.rows, { affectedRows: res.rowCount, insertId: res.rows?.[0]?.id }];
      },
      async beginTransaction() {
        await client.query("BEGIN");
      },
      async commit() {
        await client.query("COMMIT");
      },
      async rollback() {
        await client.query("ROLLBACK");
      },
      release() {
        client.release();
      },
    };
  }

  module.exports = {
    async query(sql, params = []) {
      const res = await pgPool.query(convertSql(sql), params);
      return [res.rows, { affectedRows: res.rowCount, insertId: res.rows?.[0]?.id }];
    },
    async execute(sql, params = []) {
      const res = await pgPool.query(convertSql(sql), params);
      return [res.rows, { affectedRows: res.rowCount, insertId: res.rows?.[0]?.id }];
    },
    async getConnection() {
      const client = await pgPool.connect();
      return wrapClient(client);
    },
    on() {},
  };
} else {
  const mysql = require("mysql2/promise");
  const db = mysql.createPool({
    host: process.env.DB_HOST || "localhost",
    user: process.env.DB_USER || "root",
    password: process.env.DB_PASSWORD || "",
    database: process.env.DB_NAME || "qurbani",
    port: process.env.DB_PORT ? Number(process.env.DB_PORT) : 3306,
    waitForConnections: true,
    connectionLimit: 10,
    queueLimit: 0,
    ssl:
      process.env.DB_HOST &&
      process.env.DB_HOST !== "localhost" &&
      process.env.DB_HOST !== "127.0.0.1"
        ? { rejectUnauthorized: false }
        : undefined,
  });

  db.on("connection", (connection) => {
    connection.query(
      "SET SESSION sql_mode=(SELECT REPLACE(@@sql_mode,'ONLY_FULL_GROUP_BY',''))",
    );
  });

  module.exports = db;
}
