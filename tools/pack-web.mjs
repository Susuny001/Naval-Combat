// Export the Godot Web preset, then run this once before committing.
// Keep the stock Godot binary losslessly compressed for Trae. This is not
// a JS game implementation: all scenes and gameplay are compiled in the PCK.
import {readFile, writeFile} from 'node:fs/promises';
import {brotliCompress,constants} from 'node:zlib';
import {promisify} from 'node:util';
import {createHash} from 'node:crypto';
const bytes=await readFile(new URL('../web/index.wasm',import.meta.url));
if(!WebAssembly.validate(bytes))throw Error('Not a valid Godot engine binary');
const out=await promisify(brotliCompress)(bytes,{params:{[constants.BROTLI_PARAM_QUALITY]:10}});
await writeFile(new URL('../web/index.wasm.br',import.meta.url),out);
console.log('Godot engine:',bytes.length,'->',out.length,createHash('sha256').update(bytes).digest('hex'));
