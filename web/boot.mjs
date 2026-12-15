// Download transport only. All game UI, rendering and input live in the Godot engine.
const KEYS = ['wasm', 'pck'];
const HEX = /^[a-f0-9]{64}$/;
const MAX_SPEED_PARTS = 6;
const attempts = 3;
const downloadMs = 45000;

export const partURL = (release, key, index) => 'assets/' + release + '/' + key + '-' + String(index).padStart(3, '0') + '.bin';

const digest = async bytes => {
  const sum = await globalThis.crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(sum), n => n.toString(16).padStart(2, '0')).join('');
};

function jobsFor(manifest, expected) {
  if (manifest?.format !== 1 || !/^[a-f0-9]{24}$/.test(manifest.release)) throw Error('asset manifest format');
  const output = {}, jobs = [];
  let total = 0;
  for (const key of KEYS) {
    const asset = manifest.assets?.[key];
    if (!asset || !Number.isInteger(asset.size) || asset.size < 1 || asset.size > 65 * 1024 * 1024 ||
        asset.size !== expected[key] || !HEX.test(asset.sha256) || !Array.isArray(asset.parts) ||
        asset.parts.length < 1 || asset.parts.length > 99) throw Error('asset manifest ' + key);
    let offset = 0;
    for (const [index, part] of asset.parts.entries()) {
    if (!Number.isInteger(part?.size) || part.size < 1 || part.size > 1600 * 1024 ||
          offset + part.size > asset.size || !HEX.test(part.sha256)) throw Error('asset manifest part ' + key + ':' + index);
    jobs.push({ key, index, offset, size: part.size, sha256: part.sha256 });
    offset += part.size;
    }
    if (offset !== asset.size) throw Error('asset manifest length ' + key);
    output[key] = new Uint8Array(asset.size);
    total += asset.size;
  }
  return { jobs, output, total };
}

export async function assemble(manifest, expected, {
  request = globalThis.fetch, base = new URL('.', import.meta.url),
  progress = () => {}, deadline = downloadMs, backoff = 275,
} = {}) {
  const { jobs, output, total } = jobsFor(manifest, expected);
  const session = new AbortController();
  let head = 0, arrived = 0;
  const worker = async () => {
    while (head < jobs.length && !session.signal.aborted) {
    const job = jobs[head++];
    const url = new URL(partURL(manifest.release, job.key, job.index), base);
    let lastFailure, done = false;
    for (let attempt = 0; attempt < attempts && !session.signal.aborted; ++attempt) {
        const controller = new AbortController();
        const abort = () => controller.abort();
        session.signal.addEventListener('abort', abort, { once: true });
        const timer = setTimeout(abort, deadline);
        try {
          const response = await request(url, { signal: controller.signal, cache: attempt === 0 ? 'default' : 'reload' });
          if (!response.ok) throw Error('HTTP ' + response.status);
          const bytes = await response.arrayBuffer();
          if (bytes.byteLength !== job.size) throw Error('incomplete length');
          if (await digest(bytes) !== job.sha256) throw Error('checksum mismatch');
          output[job.key].set(new Uint8Array(bytes), job.offset);
          arrived += job.size;
          progress(arrived, total);
          done = true;
          break;
        } catch (err) {
          lastFailure = err;
        } finally {
          clearTimeout(timer);
          session.signal.removeEventListener('abort', abort);
        }
        if (attempt + 1 < attempts && !session.signal.aborted) {
          await new Promise(resolve => setTimeout(resolve, backoff * (attempt + 1)));
        }
    }
      if (!done && !session.signal.aborted) {
        throw new Error('Godot ' + job.key + ' part ' + (job.index + 1) + ': ' + (lastFailure?.message || 'download interrupted'), { cause: lastFailure });
      }
    }
  };
  try {
    await Promise.all(Array.from({ length: Math.min(MAX_SPEED_PARTS, jobs.length) }, worker));
  } catch (err) {
    session.abort();
    throw err;
  }
  for (const key of KEYS) {
    if (await digest(output[key]) !== manifest.assets[key].sha256) throw Error('Godot ' + key + ' assembled checksum mismatch');
  }
  return { wasm: output.wasm.buffer, pck: output.pck.buffer };
}

export async function bootTidefront(config, releaseHint) {
  const boot = document.getElementById('voyage');
  const notice = document.getElementById('notice');
  const progress = document.getElementById('wake');
  const canvas = document.getElementById('canvas');
  canvas.addEventListener('contextmenu', event => event.preventDefault());
  let stage = '下载';
  let startTimer;
  try {
    if (typeof Engine !== 'function') throw Error('Godot loader missing');
    if (Engine.getMissingFeatures({ threads: false }).length || !globalThis.crypto?.subtle) {
      notice.textContent = '请用支持 WebGL 2 的浏览器通过 HTTPS 打开';
      return;
    }
    const engine = new Engine(config);
    if (typeof Engine.loadFromBuffer !== 'function') throw Error('Godot delivery version mismatch');
    notice.textContent = '正在下载海域 0%';
    const controller = new AbortController();
    const getTimer = setTimeout(() => controller.abort(), downloadMs);
    let manifest;
    try {
      const response = await fetch(new URL('assets-manifest.json?v=' + releaseHint, import.meta.url), {
        cache: 'no-cache', signal: controller.signal,
      });
      if (!response.ok) throw Error('asset manifest HTTP ' + response.status);
      manifest = await response.json();
    } finally { clearTimeout(getTimer); }
    if (manifest.release !== releaseHint) throw Error('Inconsistent deployment assets: reload');
    const files = config.fileSizes;
    const exe = config.executable;
    const pack = config.mainPack || exe + '.pck';
    const buffers = await assemble(manifest, { pck: files[pack], wasm: files[exe + '.wasm'] }, {
      progress(done, total) {
        const completed = Math.floor(done * 98 / total);
        progress.setAttribute('stroke-dashoffset', Math.max(0, 210 - 210 * completed / 100));
        notice.textContent = '正在下载海域 ' + completed + '%';
      },
    });
    stage = '启动';
    notice.textContent = '正在启动 3D 海域';
    Engine.loadFromBuffer(exe, buffers.wasm);
    await engine.preloadFile(buffers.pck, pack);
    // Detected errors from Emscripten initialization may not reject Godot's init promise.
    await Promise.race([
      engine.start({ canvas, args: ['--main-pack', pack, ...(config.args || [])] }),
      new Promise((_, reject) => { startTimer = setTimeout(() => reject(Error('Godot initialization timed out')), 90000); }),
    ]);
    boot.remove();
  } catch (err) {
    console.error(err);
    notice.textContent = stage === '下载' ? '海域下载中断，请刷新重试' : '3D 引擎启动中断，请刷新重试';
    boot.dataset.state = 'failed';
  } finally {
    clearTimeout(startTimer);
  }
}
