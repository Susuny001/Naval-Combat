import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { brotliDecompressSync } from 'node:zlib';
import test from 'node:test';
import assert from 'node:assert/strict';
import { assemble, partURL } from '../web/boot.mjs';

const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const web = new URL('../web/', import.meta.url);
const base = new URL('https://example.test/');
const bytes = [[91, 92], [5, 6, 7], [11, 12, 13], [14]].map(x => Buffer.from(x));
const mini = {
  format: 1, release: '1234567890abcdef12345678',
  assets: Object.fromEntries(['wasm','pck'].map((name, i) => {
    const parts = bytes.slice(i * 2, i * 2 + 2);
    const all = Buffer.concat(parts);
    return [name, { size: all.length, sha256: hash(all), parts: parts.map(x => ({size:x.length,sha256:hash(x)})) }];
  })),
};
const expected = { wasm: 5, pck: 4 };
const keyBytes = new Map(bytes.map((data, i) => ['/' + partURL(mini.release, i < 2 ? 'wasm' : 'pck', i % 2), data]));

test('retry only the incomplete part; sort the scene and engine to their original byte positions', async () => {
  const requested = new Map(), progress = [];
  const fail = '/' + partURL(mini.release, 'pck', 1);
  const ack = await assemble(mini, expected, {
    base, backoff: 0, progress: (done, total) => progress.push([done,total]),
    request: async (url, cfg) => {
      const n = requested.get(url.pathname) || 0;
      requested.set(url.pathname,n + 1);
      const value = keyBytes.get(url.pathname);
      assert.equal(cfg.cache, n === 0 ? 'default' : 'reload');
      if (url.pathname === fail && n === 0) return new Response(value.subarray(0, value.length - 1));
      return new Response(value);
    },
  });
  assert.equal(requested.get(fail), 2);
  assert.equal([...requested.values()].reduce((a,b)=>a+b, 0), 5);
  assert.deepEqual(progress.at(-1), [9,9]);
  assert.deepEqual(Buffer.from(ack.wasm), Buffer.concat(bytes.slice(0,2)));
  assert.deepEqual(Buffer.from(ack.pck), Buffer.concat(bytes.slice(2,4)));
});

test('bounded errors for permanent corruption of the same length, and mismatch of full pack hash', async () => {
  const fail = '/' + partURL(mini.release, 'wasm', 0);
  let n = 0;
  await assert.rejects(assemble(mini, expected, {
    base, backoff: 0, request: async url => {
      const value = keyBytes.get(url.pathname);
      if (url.pathname !== fail) return new Response(value);
      n++;
      return new Response(Buffer.alloc(value.length, 9));
    },
  }), /Godot wasm part 1: checksum mismatch/);
  assert.equal(n, 3);
  const modified = structuredClone(mini);
  modified.assets.pck.sha256 = 'A'.toLowerCase().repeat(64);
  await assert.rejects(assemble(modified, expected, {
    base, backoff: 0, request: async url => new Response(keyBytes.get(url.pathname)),
  }), /pck assembled checksum mismatch/);
});

test('the checked-in distribution is exactly the Godot engine and game pack', async () => {
  const manifest = JSON.parse(await readFile(new URL('assets-manifest.json', web), 'utf8'));
  const originals = {
    wasm: brotliDecompressSync(await readFile(new URL('index.wasm.br', web))),
    pck: await readFile(new URL('index.pck', web)),
  };
  assert(WebAssembly.validate(originals.wasm));
  assert.equal(originals.pck.toString('ascii',0,4),'GDPC');
  const expected = Object.fromEntries(Object.entries(originals).map(([k,v])=>[k,v.length]));
  const result = await assemble(manifest, expected, {
    base, backoff:0, request: async url => {
      const compressed = url.pathname.includes('/wasm-');
      const payload = await readFile(new URL('.'+url.pathname+(compressed?'.br':''), web));
      assert(payload.length <= 900 * 1024);
      return new Response(compressed ? brotliDecompressSync(payload) : payload);
    },
  });
  for (const key of ['wasm', 'pck']) assert.deepEqual(Buffer.from(result[key]), originals[key]);
});
