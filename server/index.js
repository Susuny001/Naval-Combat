import { createServer } from 'node:http';
import { createReadStream } from 'node:fs';
import { stat, realpath } from 'node:fs/promises';
import { resolve, extname, sep } from 'node:path';
import { createGzip, createBrotliDecompress } from 'node:zlib';
import { randomBytes, randomUUID, scryptSync, timingSafeEqual, createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import { openStorage } from './storage.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const web = resolve(process.env.WEB_DIR || resolve(root, 'web'));
const data = resolve(process.env.DATA_DIR || resolve(root, 'server/data'));
const storage = await openStorage(data, process.env.NAVAL_DATABASE_URL);
let db = storage.state;
let queue = Promise.resolve();
function mutate(fn) {
  const run = queue.then(async () => {
    const copy = structuredClone(db);
    const result = fn(copy);
    await storage.save(copy);
    db = copy;
    return result;
  });
  queue = run.catch(() => {});
  return run;
}
const mime = {
  '.html':'text/html; charset=utf-8', '.js':'text/javascript; charset=utf-8',
  '.mjs':'text/javascript; charset=utf-8', '.css':'text/css; charset=utf-8',
  '.wasm':'application/wasm', '.pck':'application/octet-stream', '.json':'application/json',
  '.png':'image/png', '.svg':'image/svg+xml', '.ico':'image/x-icon', '.webmanifest':'application/manifest+json',
};
const server = createServer(async (req, res) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  if (!['GET', 'HEAD'].includes(req.method)) { res.writeHead(405, {Allow:'GET, HEAD'}).end(); return; }
  try {
    const pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
    if (pathname === '/health') { res.writeHead(200, {'Content-Type':'application/json'}).end(req.method === 'HEAD' ? '' : '{"ok":true}'); return; }
    const path = resolve(web, '.' + (pathname === '/' ? '/index.html' : pathname));
    if (!path.startsWith(web + sep)) { res.writeHead(404).end(); return; }
    // The checked-in Godot runtime is losslessly precompressed; clients
    // that do not advertise Brotli get the original WebAssembly bytes.
    const part = /^\/assets\/[a-f0-9]{24}\/(?:wasm|pck)-\d{3}\.bin$/.test(pathname);
    const wasmPart = part && pathname.includes('/wasm-');
    const prepacked = (pathname === '/index.wasm' || wasmPart) && await stat(path+'.br').then(s=>s.isFile(),()=>false);
    const [base, target] = await Promise.all([realpath(web), realpath(prepacked ? path+'.br' : path)]);
    if (!target.startsWith(base + sep)) { res.writeHead(404).end(); return; }
    const st = await stat(target);
    if (!st.isFile()) { res.writeHead(404).end(); return; }
    const ext = extname(path);
    res.setHeader('Content-Type', mime[ext] || 'application/octet-stream');
    res.setHeader('Cache-Control',part ? 'public, max-age=31536000, immutable' : 'no-cache');
    const compressible = /^(?:\.html|\.m?js|\.wasm|\.pck|\.css|\.json|\.svg)$/.test(ext);
    if (compressible || prepacked) res.setHeader('Vary', 'Accept-Encoding');
    const accepted = String(req.headers['accept-encoding'] || '').split(',').map(v=>v.trim().split(/\s*;\s*/));
    if (prepacked) {
      const br = accepted.find(v=>v[0] === 'br');
      const direct = br && (!br[1] || Number(br[1].replace(/^q=/, '')) > 0);
      if (direct) {
        res.setHeader('Content-Encoding', 'br');
        res.setHeader('Content-Length', st.size);
      }
      if (req.method === 'HEAD') { res.end(); return; }
      const source = createReadStream(target);
      source.on('error', () => res.destroy());
      res.on('close', () => source.destroy());
      if (direct) source.pipe(res);
      else {
        const decoder = createBrotliDecompress();
        decoder.on('error', () => res.destroy());
        res.on('close', () => decoder.destroy());
        source.pipe(decoder).pipe(res);
      }
      return;
    }
    const enc = accepted.find(v=>v[0] === 'gzip') || accepted.find(v=>v[0] === '*');
    const gzip = compressible && st.size > 1024 && enc && (!enc[1] || Number(enc[1].replace(/^q=/, '')) > 0);
    if (gzip) res.setHeader('Content-Encoding', 'gzip'); else res.setHeader('Content-Length', st.size);
    if (req.method === 'HEAD') { res.end(); return; }
    const stream = createReadStream(target);
    stream.on('error', () => res.destroy());
    res.on('close', () => stream.destroy());
    if (gzip) {
      const zip = createGzip({ level: 4 });
      zip.on('error', () => res.destroy());
      res.on('close', () => zip.destroy());
      stream.pipe(zip).pipe(res);
    } else stream.pipe(res);
  } catch { if (!res.headersSent) res.writeHead(404).end('Not found'); else res.destroy(); }
});

const wss = new WebSocketServer({ noServer: true, maxPayload: 32 * 1024 });
const clients = new Map(), rooms = new Map(), membership = new Map();
const send = (ws, msg) => {
  if (ws?.readyState !== 1) return;
  if (ws.bufferedAmount > 4e6) ws.terminate(); else ws.send(JSON.stringify(msg));
};
const fail = (message) => { throw Object.assign(new Error(message), { public: true }); };
const str = (x, max, min=0) => typeof x === 'string' && [...x].length >= min && [...x].length <= max && !/[\u0000-\u001F\u007F]/.test(x);
const num = (x, lo, hi) => typeof x === 'number' && Number.isFinite(x) && x >= lo && x <= hi;
const int = (x, lo, hi) => Number.isInteger(x) && num(x,lo,hi);
const digest = token => createHash('sha256').update(token).digest('hex');
const password = (pass, salt) => scryptSync(pass, salt, 32).toString('hex');
const matches = (a,b) => timingSafeEqual(Buffer.from(a,'hex'), Buffer.from(b,'hex'));
const profile = (u,token) => ({t:'user',id:u.id,name:u.name,nick:u.nick,badge:u.badge,token,inRoom:membership.has(u.id)});
const byId = id => db.users.find(u=>u.id === id);
const label = id => { const u = byId(id); return u.nick || u.name; };
function checkMap(m) {
  if (!m || !str(m.name,40,1) || !m.name.trim() || !Array.isArray(m.points) ||
      !int(m.points.length,1,15) || m.points.some(p=>!Array.isArray(p) || p.length!==3 ||
       !num(p[0],1,12)||!Number.isInteger(p[0]*2)||!num(p[1],1,12)||!Number.isInteger(p[1]*2)||!int(p[2],0,1))) fail('地图格式不正确');
  for (const [i,[x,z]] of m.points.entries()) {
    if (x+z < 3 || x+z > 23) fail('地图据点距离基地过近');
    if (m.points.slice(0,i).some(([u,v])=>(x-u)**2+(z-v)**2 < 2.25)) fail('地图据点间距不足 1.5 米');
  }
  return {name:m.name.trim(),points:m.points};
}
function checkRules(r) {
  if (!r || Array.isArray(r) || typeof r !== 'object' || Object.keys(r).length>100 ||
      Object.entries(r).some(([k,v])=>!/^[a-z_]{1,20}$/.test(k)||!num(v,0,1e6))) fail('规则格式不正确');
  return r;
}
function checkCmd(c) {
  if (!Array.isArray(c)) return false;
  if (c[0]==='buy') return c.length===2 && int(c[1],0,2);
  if (c[0]==='build') return c.length===3 && int(c[1],0,16) && int(c[2],0,2);
  return c[0]==='move' && c.length===5 && Array.isArray(c[1]) && c[1].length<=128 &&
    c[1].every(i=>int(i,0,1e9)) && num(c[2],0,13) && num(c[3],0,13) && int(c[4],-1,16);
}
function list(ws) {
  send(ws,{t:'list',rooms:[...rooms.values()].filter(r=>!r.started).map(r=>({
    id:r.id,name:label(r.players[0]),locked:!!r.pass,map:r.map.name
  })),maps:db.maps.map(({name,points})=>({name,points})),replays:db.replays.slice(-50).reverse().map(({id,names,winner})=>({id,names,winner}))});
}
const refresh = () => { for (const ws of clients.values()) list(ws); };
const start = (ws,r,side,replay=false) => send(ws,{t:'start',side,map:r.map,rules:r.rules,
  names:r.names,history:r.history,tick:r.tick,replay,...(replay ? {winner:r.winner} : {})});
function remove(r) {
  rooms.delete(r.id);
  for (const id of r.players) membership.delete(id);
}
function leave(r) {
  remove(r);
  for (const id of r.players) send(clients.get(id),{t:'left'});
  refresh();
}
function auth(ws,u,token) {
  if (ws.readyState!==1) return;
  if (ws.uid && ws.uid !== u.id) fail('请重新连接后切换账号');
  const old = clients.get(u.id);
  clients.set(u.id,ws);
  ws.uid=u.id;
  ws.token=token;
  if (old && old!==ws) old.close(4000,'Replaced');
  send(ws,profile(u,token));
  list(ws);
  const r=membership.get(u.id);
  if (r) {
    if (r.started) start(ws,r,r.players.indexOf(u.id));
    else send(ws,{t:'waiting',id:r.id});
  }
}
async function handle(ws,m) {
  if (!m || typeof m.t !== 'string') fail('消息格式不正确');
  const {t,name,pass,token,id} = m;
  if (t==='register'||t==='login') {
    if (ws.uid) fail('当前连接已登录');
    if (!str(name,32,1)||!name.trim()||!str(pass,128,1)) fail('用户名或密码格式不正确');
    const key=name.trim().normalize('NFKC').toLowerCase();
    const fresh=randomBytes(32).toString('hex'), hash=digest(fresh);
    let u;
    if (t==='register') {
      const salt=randomBytes(16).toString('hex');
      const p=password(pass,salt);
      u=await mutate(d=>{
        if (d.users.some(a=>a.key===key)) fail('用户名已存在');
        const u={id:d.next++,name:name.trim(),key,nick:name.trim(),badge:0,salt,password:p,token:hash};
        d.users.push(u); return u;
      });
    } else {
      const existing=db.users.find(a=>a.key===key);
      const computed=password(pass,existing?.salt || 'fake-salt');
      if (!existing||!matches(computed,existing.password)) fail('用户名或密码错误');
      u=await mutate(d=>{const record=d.users.find(a=>a.id===existing.id); record.token=hash; return record;});
    }
    auth(ws,u,fresh);return;
  }
  if (t==='auth') {
    if (typeof token!=='string'||!(/^[0-9a-f]{64}$/.test(token))) fail('登录已失效');
    const u=db.users.find(a=>a.token===digest(token));
    if (!u) fail('登录已失效');
    auth(ws,u,token);return;
  }
  if (t==='list') { list(ws);return; }
  if (!ws.uid||clients.get(ws.uid)!==ws) fail('请先登录');
  const uid=ws.uid,r=membership.get(uid);
  if (t==='profile') {
    if (!str(m.nick,32,1)||!m.nick.trim()||!int(m.badge,0,5)) fail('昵称或徽章格式不正确');
    const u=await mutate(d=>{const u=d.users.find(u=>u.id===uid);u.nick=m.nick.trim();u.badge=m.badge;return u;});
    send(ws,profile(u,ws.token)); refresh(); return;
  }
  if (t==='publish') {
    const map=checkMap(m.map);
    await mutate(d=>{
      if (d.maps.some(v=>v.name===map.name&&v.owner!==uid)) fail('地图名称已被占用');
      if (!d.maps.some(v=>v.name===map.name)&&d.maps.length>=100) fail('已达地图数量上限');
      d.maps=d.maps.filter(v=>v.name!==map.name);d.maps.push({...map,owner:uid});
    });
    refresh(); return;
  }
  if (t==='host'||t==='join') {
    if (r) fail('请先离开当前房间');
    if (!str(pass ?? '',64)) fail('房间密码太长');
    if (t==='host') {
      if (rooms.size>=100) fail('房间已满');
      const room={id:randomUUID().slice(0,8),pass:pass||'',map:checkMap(m.map),rules:checkRules(m.rules===undefined ? {} : m.rules),
        players:[uid],history:[],tick:0,pending:[[],[]],votes:new Map(),offline:new Map(),started:false};
      rooms.set(room.id,room);membership.set(uid,room);
      send(ws,{t:'waiting',id:room.id});
    } else {
      const room=rooms.get(id);
      if (!room||room.started) fail('房间不存在或已开局');
      if (!clients.has(room.players[0])) fail('房主已掉线');
      if (room.pass!==(pass||'')) fail('房间密码错误');
      room.players.push(uid);membership.set(uid,room);
      room.started=true;room.names=room.players.map(label);
      room.players.forEach((p,side)=>start(clients.get(p),room,side));
    }
    refresh();return;
  }
  if (t==='leave') { if (r&&!r.settling) leave(r);else if(!r) send(ws,{t:'left'});return; }
  if (t==='replay') {
    if (r) fail('请先离开当前房间');
    const replay=db.replays.find(v=>v.id===id);
    if (!replay) fail('回放不存在');
    start(ws,replay,0,true);return;
  }
  if (!r?.started || r.settling) fail('没有进行中的对局');
  const side=r.players.indexOf(uid);
  if (t==='play') {
    if (!checkCmd(m.cmd)) fail('游戏指令格式不正确');
    if (r.pending[side].length<6 && r.history.length<15000) r.pending[side].push(m.cmd);
    return;
  }
  if (t==='end') {
    if (!int(m.winner,0,1)) fail('胜方格式不正确');
    r.votes.set(uid,m.winner);
    if (r.votes.size!==2) return;
    if (![...r.votes.values()].every(v=>v===m.winner)) { r.votes.clear();for(const p of r.players) send(clients.get(p),{t:'error',message:'双方结果不一致，未结算'}); return; }
    r.settling=true;
    try {
      const replay={id:randomUUID(),map:r.map,rules:r.rules,names:r.names,history:r.history,tick:r.tick,winner:m.winner};
      await mutate(d=>{d.replays.push(replay);if(d.replays.length>50)d.replays.shift();});
    } catch(e) { r.settling=false;r.votes.clear();throw e; }
    remove(r);
    for(const p of r.players) send(clients.get(p),{t:'over',winner:m.winner});
    refresh();return;
  }
  fail('未知消息');
}

server.on('upgrade',(req,socket,head)=>{
  const origin=req.headers.origin;
  let allowed=!origin;
  try {
    if(origin) allowed=process.env.PUBLIC_ORIGIN ? origin===process.env.PUBLIC_ORIGIN :
      ['http:','https:'].includes(new URL(origin).protocol)&&new URL(origin).host===req.headers.host;
  } catch {}
  if (req.url!=='/play'||!allowed||wss.clients.size>=250) {socket.destroy();return;}
  wss.handleUpgrade(req,socket,head,ws=>wss.emit('connection',ws));
});
wss.on('connection',ws=>{
  ws.alive=true;
  ws.on('pong',()=>{ws.alive=true;});
  ws.on('error',()=>{});
  let last=Date.now(), count=0, queued=0, pending=Promise.resolve();
  ws.on('message',(raw,binary)=>{
    if(Date.now()-last>=1000){last=Date.now();count=0;}
    if (++count>90 || queued>=60 || binary) {ws.close(1008,'Invalid or excessive input');return;}
    queued++;
    pending=pending.then(async()=>{
      if(ws.readyState!==1)return;
      let msg;
      try{msg=JSON.parse(raw.toString());}catch{fail('消息格式不正确');}
      await handle(ws,msg);
    }).catch(e=>{
      if(!e.public) console.error(e);
      send(ws,{t:'error',message:e.public ? e.message : '服务器暂时无法处理请求'});
    }).finally(()=>{queued--;});
  });
  ws.on('close',()=>{
    if (clients.get(ws.uid)!==ws) return;
    clients.delete(ws.uid);
    const r=membership.get(ws.uid);
    if(r) r.offline.set(ws.uid,Date.now());
    refresh();
  });
});
const heartbeat=setInterval(()=>{
  for(const ws of wss.clients) {
    if(!ws.alive){ws.terminate();continue;}
    ws.alive=false;ws.ping();
  }
},15000);
const frames=setInterval(()=>{
  for(const r of rooms.values()){
    if(r.settling)continue;
    const now=Date.now();
    if(r.players.some(p=>!clients.has(p)&&now-(r.offline.get(p)||now)>120000) || r.tick>=24000 || r.cmdBytes>=750000) {leave(r);continue;}
    if(!r.started)continue;
    r.tick++;
    const cmds=r.pending.flatMap((items,side)=>items.map(cmd=>[side,cmd]));
    r.pending=[[],[]];
    for(const [side,cmd] of cmds) {
      const item=[r.tick,side,cmd];
      r.history.push(item);
      r.cmdBytes=(r.cmdBytes||0)+Buffer.byteLength(JSON.stringify(item))+1;
    }
    for(const uid of r.players)send(clients.get(uid),{t:'frame',tick:r.tick,cmds});
  }
},100);
server.on('close',()=>{clearInterval(frames);clearInterval(heartbeat);});
server.listen(Number(process.env.PORT||3000),process.env.HOST||'0.0.0.0',()=>{
  console.log('Naval Combat listening on '+server.address().port);
});
