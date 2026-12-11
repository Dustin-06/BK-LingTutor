import sql from 'mssql';

export { sql };
let poolPromise;

export function databaseConfig(env = process.env) {
  for (const name of ['DB_SERVER', 'DB_DATABASE', 'DB_USER', 'DB_PASSWORD']) {
    if (!env[name] || env[name] === 'CHANGE_ME') throw new Error(`Thiếu cấu hình ${name}.`);
  }
  const port = Number(env.DB_PORT || 1433);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('DB_PORT không hợp lệ.');
  return {
    server: env.DB_SERVER, port, database: env.DB_DATABASE,
    user: env.DB_USER, password: env.DB_PASSWORD,
    options: {
      encrypt: env.DB_ENCRYPT !== 'false',
      trustServerCertificate: env.DB_TRUST_SERVER_CERTIFICATE === 'true',
      useUTC: true,
    },
    pool: { min: 0, max: 5, idleTimeoutMillis: 30000 },
    connectionTimeout: 15000,
    requestTimeout: 15000,
  };
}

export async function getPool() {
  if (!poolPromise) {
    const pool = new sql.ConnectionPool(databaseConfig());
    pool.on('error', error => console.error('Lỗi kết nối SQL:', error.code || 'UNKNOWN'));
    poolPromise = pool.connect().catch(error => {
      poolPromise = undefined;
      throw error;
    });
  }
  return poolPromise;
}

export async function closePool() {
  const current = poolPromise;
  poolPromise = undefined;
  if (current) await (await current).close();
}
