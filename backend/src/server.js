import dotenv from 'dotenv';
import { fileURLToPath } from 'node:url';
import { createApp } from './app.js';
import { closePool, getPool } from './db.js';

dotenv.config({ path: fileURLToPath(new URL('../.env', import.meta.url)), quiet: true });
const port = Number(process.env.PORT || 3001);
if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('PORT không hợp lệ.');
await getPool();
const server = createApp().listen(port, '127.0.0.1');
server.once('listening', () => console.log(`Backend: http://127.0.0.1:${port}`));
server.once('error', async error => {
  console.error('Không mở được cổng HTTP:', error.code);
  await closePool();
  process.exitCode = 1;
});
for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, () => server.close(async () => { await closePool(); }));
}
