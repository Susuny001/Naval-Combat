import { mkdir, readFile, writeFile, rename } from 'node:fs/promises';
import { resolve } from 'node:path';

const initial = () => ({ next: 1, users: [], maps: [], replays: [] });

export async function openStorage(dir, url) {
  if (!url) {
    const file = resolve(dir, 'state.json');
    await mkdir(dir, { recursive: true, mode: 0o700 });
    let state;
    try { state = JSON.parse(await readFile(file, 'utf8')); }
    catch (e) {
      if (e.code !== 'ENOENT') throw e;
      state = initial();
    }
    return { state, async save(next) {
      const tmp = file + '.tmp';
      await writeFile(tmp, JSON.stringify(next), { mode: 0o600 });
      await rename(tmp, file);
    } };
  }
  return openPostgres(url);
}

async function openPostgres(value) {
  const invalid = () => new Error('Invalid NAVAL_DATABASE_URL: use a complete PostgreSQL URL');
  let url;
  try { url = new URL(value); } catch { throw invalid(); }
  if (!['postgres:', 'postgresql:'].includes(url.protocol) || !url.hostname ||
      !url.username || !url.password || !/^\/[^/]+$/.test(url.pathname)) throw invalid();
  const sslMode = url.searchParams.get('sslmode') || 'verify-full';
  if (!['require', 'verify-full', 'disable'].includes(sslMode)) throw invalid();
  const { default: postgres } = await import('postgres');
  const sql = postgres({
    host: url.hostname.replace(/^\[|\]$/g,''), port: url.port ? Number(url.port) : 5432,
    username: decodeURIComponent(url.username), password: decodeURIComponent(url.password),
    database: decodeURIComponent(url.pathname.slice(1)),
    ssl: sslMode === 'disable' ? false : { rejectUnauthorized: true },
    max: 1, connect_timeout: 8, idle_timeout: 30,
    connection: { application_name: 'naval-combat', statement_timeout: 10000 },
  });
  try {
    await sql`CREATE TABLE IF NOT EXISTS naval_combat_state_v1 (
      singleton smallint PRIMARY KEY CHECK (singleton = 1),
      data jsonb NOT NULL,
      rev bigint NOT NULL DEFAULT 0
    )`;
    await sql`INSERT INTO naval_combat_state_v1 (singleton, data) VALUES (1, ${sql.json(initial())})
      ON CONFLICT (singleton) DO NOTHING`;
    const [loaded] = await sql`SELECT data, rev FROM naval_combat_state_v1 WHERE singleton = 1`;
    let rev = loaded.rev;
    return { state: loaded.data, async save(next) {
      const [updated] = await sql`UPDATE naval_combat_state_v1 SET data = ${sql.json(next)}, rev = rev + 1
        WHERE singleton = 1 AND rev = ${rev}::bigint RETURNING rev`;
      if (!updated) throw new Error('Naval PostgreSQL state changed by another writer; restart with one instance');
      rev = updated.rev;
    } };
  } catch (e) {
    await sql.end({ timeout: 2 });
    throw new Error('Naval PostgreSQL storage initialization failed (' + (e.code || 'unknown') + ')');
  }
}
