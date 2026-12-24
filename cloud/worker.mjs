// Neither the recovery code nor the local encryption/signing keys leave the device.
const reply = (status, value = {}) => Response.json(value, {status, headers: {'Cache-Control':'no-store'}});
const hex = bytes => Array.from(new Uint8Array(bytes), b=>b.toString(16).padStart(2,'0')).join('');
export default {
 async fetch(request, env) {
  const url = new URL(request.url);
  if (url.pathname !== '/v1/backup' || url.search || url.protocol !== 'https:') return reply(404);
  const auth = request.headers.get('Authorization') || '';
  if (!/^Bearer [0-9a-f]{64}$/.test(auth)) return reply(401);
  const ip = request.headers.get('CF-Connecting-IP') || 'unknown';
  if (!(await env.LIMIT.limit({key:ip})).success) return reply(429);
  const slot = hex(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(auth)));
  const db = env.SAVES;
  if (request.method === 'GET') {
   const record = await db.prepare('SELECT revision,blob,updated FROM backups WHERE slot=?').bind(slot).first();
   return record ? reply(200,record) : reply(404);
  }
  const rev = request.headers.get('X-Save-Revision');
  if (!rev || !/^(new|[a-f0-9]{32})$/.test(rev)) return reply(428);
  if (request.method === 'DELETE') {
   const result = await db.prepare('DELETE FROM backups WHERE slot=? AND revision=?').bind(slot,rev).run();
   return reply(result.meta.changes===1?200:409);
  }
  if (request.method !== 'PUT') return reply(405);
  const size = Number(request.headers.get('Content-Length'));
  if (!size || size > 1200000) return reply(413);
  const data = await request.text();
  if (data.length !== size || data.length < 128 || !/^[0-9a-f]{64}:[a-zA-Z0-9+/]+=*$/.test(data)) return reply(400);
  const revision = hex(crypto.getRandomValues(new Uint8Array(16)));
  const updated = Date.now();
  const result = rev==='new'
    ? await db.prepare('INSERT OR IGNORE INTO backups (revision,blob,updated,slot) VALUES (?,?,?,?)').bind(revision,data,updated,slot).run()
    : await db.prepare('UPDATE backups SET revision=?,blob=?,updated=? WHERE slot=? AND revision=?').bind(revision,data,updated,slot,rev).run();
  return result.meta.changes===1?reply(200,{revision,updated}):reply(409);
 }
};
