// © 2026 Byleem Codex.
// Prueba en Node del WASM (dist/pixmotor.js): renderiza cada arquetipo con parámetros por defecto y en los
// extremos de cada slider, y compara un frame byte a byte con la salida de la CLI nativa.
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const zlib = require('zlib');
const { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const createPixmotor = require(path.join(ROOT, 'dist', 'pixmotor.js'));
let fails = 0, checks = 0;
function ok(cond, msg) { checks++; if (!cond) { fails++; console.error('FALLO: ' + msg); } }

// Decodificador mínimo de PNG RGBA 8 bits no entrelazado (lo que escribe el motor).
function decodePng(buf) {
  let p = 8, w = 0, h = 0; const idat = [];
  while (p < buf.length) {
    const len = buf.readUInt32BE(p), type = buf.toString('latin1', p + 4, p + 8), d = buf.subarray(p + 8, p + 8 + len);
    if (type === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); if (d[8] !== 8 || d[9] !== 6 || d[12] !== 0) throw new Error('PNG no RGBA8'); }
    if (type === 'IDAT') idat.push(d);
    p += 12 + len;
  }
  const raw = zlib.inflateSync(Buffer.concat(idat)), bpp = 4, stride = w * 4, out = Buffer.alloc(h * stride);
  for (let y = 0; y < h; y++) {
    const ft = raw[y * (stride + 1)], src = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1));
    for (let x = 0; x < stride; x++) {
      const a = x >= bpp ? out[y * stride + x - bpp] : 0, b = y ? out[(y - 1) * stride + x] : 0, c = x >= bpp && y ? out[(y - 1) * stride + x - bpp] : 0;
      let v = src[x];
      if (ft === 1) v += a; else if (ft === 2) v += b; else if (ft === 3) v += (a + b) >> 1;
      else if (ft === 4) { const pa = Math.abs(b - c), pb = Math.abs(a - c), pc = Math.abs(a + b - 2 * c); v += (pa <= pb && pa <= pc) ? a : (pb <= pc ? b : c); }
      out[y * stride + x] = v & 255;
    }
  }
  return { w, h, data: out };
}

function nativeCli() {
  if (process.env.PIXMOTOR_CLI && fs.existsSync(process.env.PIXMOTOR_CLI)) return process.env.PIXMOTOR_CLI;
  const bdir = path.join(ROOT, '.build-native');
  const exe = path.join(bdir, 'pixmotor-cli');
  if (!fs.existsSync(exe)) {
    execFileSync('cmake', ['-S', path.join(ROOT, '..', 'engine'), '-B', bdir, '-DCMAKE_BUILD_TYPE=Release', '-DPIXMOTOR_BUILD_TESTS=OFF'], { stdio: 'inherit' });
    execFileSync('cmake', ['--build', bdir, '--parallel', '--target', 'pixmotor-cli'], { stdio: 'inherit' });
  }
  return exe;
}

(async () => {
  const M = await createPixmotor();
  const c = (n, r, a) => M.cwrap(n, r, a);
  const f = {
    schema: c('pmw_schema', 'string', ['string']), open: c('pmw_open', 'number', ['number', 'string', 'string', 'string']),
    info: c('pmw_info', 'string', ['number']), frame: c('pmw_frame', 'number', ['number', 'number', 'number', 'number']),
    error: c('pmw_error', 'string', []), version: c('pmw_version', 'string', []), ramp: c('pmw_ramp', 'string', ['string']),
    sample: c('pmw_sample', 'string', ['string', 'number']), clipDir: c('pmw_clip_dir', 'number', ['number', 'number', 'number']),
  };
  console.log('pixmotor WASM ' + f.version());
  const archs = ['humanoid', 'pig', 'dog', 'cat', 'tree', 'item', 'chair'];
  const OPTS = JSON.stringify({ preset: 'paradice', dirs: 8, size: 32, view: 'rpg34' });
  const opaque = (ptr, n) => { let k = 0; for (let i = 3; i < n; i += 4) if (M.HEAPU8[ptr + i] > 0) k++; return k; };
  let renders = 0;

  for (const a of archs) {
    const schema = JSON.parse(f.schema(a));
    ok(schema.length > 0, a + ': esquema vacío');
    const variants = [{}];
    for (const p of schema) {
      if (p.type === 'float' || p.type === 'int') { variants.push({ [p.id]: p.min }); variants.push({ [p.id]: p.max }); }
      else if (p.type === 'enum') for (const o of p.options) variants.push({ [p.id]: o.id });
      else variants.push({ [p.id]: true });
    }
    let info = null;
    for (const v of variants) {
      let rc = -1;
      try { rc = f.open(0, a, JSON.stringify(v), OPTS); } catch (e) { ok(false, a + ' ' + JSON.stringify(v) + ': excepción ' + e); continue; }
      ok(rc === 0, a + ' ' + JSON.stringify(v) + ': open falló: ' + f.error());
      if (rc !== 0) continue;
      info = JSON.parse(f.info(0));
      const n = info.w * info.h * 4;
      for (let ci = 0; ci < Math.min(info.clips.length, 2); ci++) {
        const ptr = f.frame(0, ci, 0, 0); renders++;
        ok(ptr !== 0 && opaque(ptr, n) > 0, a + ' ' + JSON.stringify(v) + ' clip ' + ci + ': frame vacío');
      }
    }
    ok(info && info.dirs.length === 8, a + ': 8 direcciones');
    // muestreo por semilla
    const sp = f.sample(a, 7);
    ok(sp.startsWith('{'), a + ': sample no es JSON');
    ok(f.open(0, a, sp, OPTS) === 0, a + ': open con parámetros muestreados');
  }
  ok(f.ramp('cloth_red').split(',').length >= 2 && f.ramp('nada') === '', 'rampas');
  console.log('renders: ' + renders);

  // Comparación byte a byte con la CLI nativa (humanoid por defecto, walk, frame 1, dirección 2).
  const cli = nativeCli();
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'pmtest-'));
  execFileSync(cli, ['render', 'humanoid', '--preset', 'paradice', '--dirs', '8', '--size', '32', '--anim', 'walk', '--out', tmp, '--name', 'h', '--no-tres'], { stdio: 'pipe' });
  const png = decodePng(fs.readFileSync(path.join(tmp, 'h_walk.png')));
  ok(f.open(0, 'humanoid', '{}', JSON.stringify({ preset: 'paradice', dirs: 8, size: 32 })) === 0, 'open humanoid');
  const info = JSON.parse(f.info(0)); const walk = info.clips.findIndex(x => x.name === 'walk');
  let compared = 0, diff = 0;
  for (const [fr, dir] of [[1, 2], [0, 0], [3, 5]]) {
    const ptr = f.frame(0, walk, fr, dir);
    const wasm = Buffer.from(M.HEAPU8.buffer, ptr, info.w * info.h * 4);
    for (let y = 0; y < info.h; y++) for (let x = 0; x < info.w; x++) for (let k = 0; k < 4; k++) {
      compared++;
      if (wasm[(y * info.w + x) * 4 + k] !== png.data[((dir * info.h + y) * png.w + fr * info.w + x) * 4 + k]) diff++;
    }
  }
  ok(diff === 0, `frames WASM vs CLI nativa: ${diff} bytes distintos de ${compared}`);
  console.log(`comparación con CLI nativa: ${compared} bytes, ${diff} distintos`);
  fs.rmSync(tmp, { recursive: true, force: true });

  console.log(`${checks} comprobaciones, ${fails} fallos`);
  process.exit(fails ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
