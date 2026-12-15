// Godot Web export post-processing. Scene, renderer and simulation remain native Godot.
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import { brotliCompress as compress, constants } from 'node:zlib';
import { promisify } from 'node:util';

const web = new URL('../web/', import.meta.url);
const read = path => readFile(new URL(path, web));
const write = (path, value) => writeFile(new URL(path, web), value);
const hash = data => createHash('sha256').update(data).digest('hex');
const brotli = promisify(compress);
const params = quality => ({ params: { [constants.BROTLI_PARAM_QUALITY]: quality } });
const format = 1;
const [wasm, pck] = await Promise.all([read('index.wasm'), read('index.pck')]);
if (!WebAssembly.validate(wasm) || pck.toString('ascii', 0, 4) !== 'GDPC') {
  throw Error('Export Godot Web first; missing or invalid WASM/PCK');
}
const sources = { wasm, pck };
const sizes = { wasm: 1572864, pck: 786432 };
const hashes = { wasm: hash(wasm), pck: hash(pck) };
const release = hash(JSON.stringify([format, sizes, hashes])).slice(0, 24);
const directory = 'assets/' + release;
await mkdir(new URL(directory + '/', web), { recursive: true });
const assets = {};
for (const [name, bytes] of Object.entries(sources)) {
  const parts = [];
  for (let offset = 0; offset < bytes.length; offset += sizes[name]) {
    const part = bytes.subarray(offset, offset + sizes[name]);
    const path = directory + '/' + name + '-' + String(parts.length).padStart(3, '0') + '.bin';
    const transport = name === 'wasm' ? await brotli(part, params(6)) : part;
    if (transport.length > 900 * 1024) throw Error('Asset part is larger than 900 KiB');
    await write(path + (name === 'wasm' ? '.br' : ''), transport);
    parts.push({ size: part.length, sha256: hash(part) });
  }
  assets[name] = { size: bytes.length, sha256: hashes[name], parts };
}
// Existing direct download paths are retained for older clients and tools.
await write('index.wasm.br', await brotli(wasm, params(10)));
const stock = (await read('index.js')).toString();
const anchor = "\tSafeEngine['load'] = Engine.load;";
const begin = '\t// BEGIN TIDEFRONT MEMORY LOADER\n';
const end = '\t// END TIDEFRONT MEMORY LOADER\n';
const first = stock.indexOf(begin);
let shimless = stock;
if (first !== -1) {
  const last = stock.indexOf(end, first);
  if (last === -1) throw Error('Incomplete Godot bootstrap adaptation');
  shimless = stock.slice(0, first) + stock.slice(last + end.length);
}
if (shimless.split(anchor).length !== 2) throw Error('Unsupported Godot Web bootstrap; expected 4.7.x export');
const shim = begin +
"\t// Feed verified bytes into the stock WebAssembly initialization path.\n" +
"\tSafeEngine['loadFromBuffer'] = function (basePath, bytes) {\n" +
"\t\tif (loadPromise != null || !(bytes instanceof ArrayBuffer)) throw new Error('Invalid buffered engine load');\n" +
"\t\tloadPath = basePath;\n" +
"\t\tloadPromise = Promise.resolve(new Response(bytes, {headers: {'Content-Type': 'application/wasm'}}));\n" +
"\t};\n" + end;
await write('index.js', shimless.replace(anchor, shim + anchor));
let html = (await read('index.html')).toString();
html = html.replace(/(index\.js|boot\.mjs)\?v=[a-f0-9]{24}/g, '$1').replace(/(index\.js|boot\.mjs)(?=["'])/g, '$1?v=' + release);
if (!html.includes('index.js?v=' + release) || !html.includes('boot.mjs?v=' + release)) throw Error('Export this project with its custom loader.html shell');
await write('index.html', html);
await write('assets-manifest.json', JSON.stringify({ format, release, assets }) + '\n');
for (const [key, asset] of Object.entries(assets)) {
  console.log(key, asset.size, asset.parts.length + ' parts', asset.sha256);
}
console.log('Web delivery', release);
