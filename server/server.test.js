import { brotliCompressSync } from 'node:zlib';
import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp,mkdir,writeFile,rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { WebSocket } from 'ws';
import { openStorage } from './storage.js';

test('malformed NAVAL_DATABASE_URL fails before attempting any connection', async () => {
  await assert.rejects(openStorage('/unused-in-postgres-mode', 'not-a-url'), /Invalid NAVAL_DATABASE_URL/);
  await assert.rejects(openStorage('/unused-in-postgres-mode', 'postgresql://db.invalid/incomplete'), /Invalid NAVAL_DATABASE_URL/);
});

test('deployment entrypoint: static Godot, room, 10Hz play, resume, settlement and restart', {timeout:25000}, async t=>{
  const tmp=await mkdtemp(join(tmpdir(),'naval-test-'));
  const web=join(tmp,'web');
  await mkdir(web);
  await writeFile(join(web,'index.html'),'<h1>Test</h1>');
  await writeFile(join(web,'demo.wasm'),Buffer.alloc(2048,42));
  await writeFile(join(web,'demo.pck'),Buffer.alloc(2048,77));
  await writeFile(join(web,'index.wasm.br'),brotliCompressSync(Buffer.alloc(2048,44)));
  const children=new Set(),sockets=new Set();
  t.after(async()=>{
    for(const ws of sockets)ws.terminate();
    await Promise.all([...children].map(async p=>{p.kill();await once(p,'exit');}));
    await rm(tmp,{recursive:true,force:true});
  });
  const childEnv={...process.env};
  delete childEnv.NAVAL_DATABASE_URL;
  async function run(){
    const p=spawn(process.execPath,['server/index.js'],{
      env:{...childEnv,PORT:'0',HOST:'127.0.0.1',PUBLIC_ORIGIN:'',DATA_DIR:join(tmp,'data'),WEB_DIR:web},
      stdio:['ignore','pipe','inherit']
    });
    children.add(p);p.once('exit',()=>children.delete(p));
    const [buf]=await once(p.stdout,'data'), port=Number(String(buf).match(/listening on (\d+)/)?.[1]);
    assert(port);
    return {p,url:'http://127.0.0.1:'+port,ws:'ws://127.0.0.1:'+port+'/play'};
  }
  async function peer(url){
    const ws=new WebSocket(url);
    sockets.add(ws);ws.once('close',()=>sockets.delete(ws));ws.on('error',()=>{});
    const messages=[];
    ws.on('message',x=>messages.push(JSON.parse(x)));
    await once(ws,'open');
    return {
      send:m=>ws.send(JSON.stringify(m)),
      close:async()=>{ws.close();await once(ws,'close');},
      get:async (type,fn=()=>true)=>{
        for(let i=0;i<450;i++){
          const idx=messages.findIndex(m=>m.t===type&&fn(m));
          if(idx>=0)return messages.splice(idx,1)[0];
          await new Promise(r=>setTimeout(r,10));
        }
        assert.fail('missing message: '+type+'; last='+JSON.stringify(messages.slice(-5)));
      }
    };
  }
  const host=await run();
  assert.equal((await fetch(host.url+'/')).status,200);
  for(const [asset,type] of [['demo.wasm','application/wasm'],['demo.pck','application/octet-stream']]){
    const res=await fetch(host.url+'/'+asset,{headers:{'Accept-Encoding':'gzip'}});
    assert.equal(res.headers.get('content-type'),type);
    assert.equal(res.headers.get('content-encoding'),'gzip');
    assert.equal((await res.arrayBuffer()).byteLength,2048);
    const raw=await fetch(host.url+'/'+asset,{method:'HEAD',headers:{'Accept-Encoding':'gzip;q=0'}});
    assert.equal(raw.headers.get('content-encoding'),null);
    assert.equal(raw.headers.get('content-length'),'2048');
  }
  for(const encoding of ['br','identity','br;q=0']) {
    const result=await fetch(host.url+'/index.wasm',{headers:{'Accept-Encoding':encoding}});
    assert.equal(result.headers.get('content-type'),'application/wasm');
    assert.equal(result.headers.get('content-encoding'),encoding==='br'?'br':null);
    assert.deepEqual(Buffer.from(await result.arrayBuffer()),Buffer.alloc(2048,44));
  }
  const a=await peer(host.ws),b=await peer(host.ws);
  a.send({t:'register',name:'First',pass:'one'});const ua=await a.get('user');assert.equal(ua.id,1);assert.equal(ua.inRoom,false);
  b.send({t:'register',name:'Second',pass:'two'});assert.equal((await b.get('user')).id,2);
  a.send({t:'profile',nick:'Red',badge:3});assert.equal((await a.get('user')).nick,'Red');
  const map={name:'Islet',points:[[1,2.5,0],[9,8,1]]};
  a.send({t:'publish',map:{...map,points:[[1,1,0]]}});
  await a.get('error',x=>x.message.includes('基地'));
  a.send({t:'publish',map:{...map,points:[[4,4,0],[5,5,1]]}});
  await a.get('error',x=>x.message.includes('间距'));
  a.send({t:'host',map,rules:{badKey:1},pass:'lock'});
  await a.get('error',x=>x.message.includes('规则'));
  a.send({t:'publish',map});
  assert.deepEqual((await b.get('list',x=>x.maps.length===1)).maps,[map]);
  a.send({t:'host',map,rules:{round:1},pass:'lock'});const {id}=await a.get('waiting');
  assert.equal((await b.get('list',x=>x.rooms.length===1)).rooms[0].locked,true);
  b.send({t:'join',id,pass:'wrong'});await b.get('error');
  b.send({t:'join',id,pass:'lock'});
  assert.equal((await a.get('start')).side,0);assert.equal((await b.get('start')).side,1);
  a.send({t:'play',cmd:['move',[2],5,6,17]});
  await a.get('error',x=>x.message.includes('指令'));
  a.send({t:'play',cmd:['buy',1]});
  const f=await a.get('frame',x=>x.cmds.length>0);
  assert.deepEqual(f.cmds,[[0,['buy',1]]]);
  assert.deepEqual(await b.get('frame',x=>x.tick===f.tick),f);
  await a.close();
  const a2=await peer(host.ws);a2.send({t:'auth',token:ua.token});assert.equal((await a2.get('user')).inRoom,true);
  const resume=await a2.get('start');assert(resume.tick>=f.tick);assert.deepEqual(resume.history,[[f.tick,0,['buy',1]]]);
  assert.equal((await a2.get('frame')).tick,resume.tick+1);
  a2.send({t:'end',winner:1});b.send({t:'end',winner:0});await a2.get('error');await b.get('error');
  b.send({t:'list'});await b.get('list',x=>x.replays.length===0);
  a2.send({t:'end',winner:1});b.send({t:'end',winner:1});
  assert.equal((await a2.get('over')).winner,1);
  const rep=(await b.get('list',x=>x.replays.length===1)).replays[0];
  assert.deepEqual(rep.names,['Red','Second']);
  await a2.close();await b.close();
  host.p.kill();await once(host.p,'exit');
  const host2=await run();
  const a3=await peer(host2.ws);
  a3.send({t:'login',name:'First',pass:'one'});assert.equal((await a3.get('user')).id,1);
  a3.send({t:'replay',id:rep.id});
  const replay=await a3.get('start');
  assert.equal(replay.replay,true);assert.equal(replay.winner,1);assert.deepEqual(replay.history,resume.history);
  a3.send({t:'list'});
  assert.deepEqual((await a3.get('list')).maps,[map]);
});
