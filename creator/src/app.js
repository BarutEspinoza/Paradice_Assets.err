// © 2026 Byleem Codex.
// Pixmotor Studio (pestaña Personajes + utilidades compartidas): la interfaz se genera a partir de pm_archetype_schema
// (nada de listas de sliders fijas). Los módulos catalog.js / export.js / studio.js reutilizan `window.PX`.
// Todo corre en local: motor WASM embebido, sin red, sin analítica.
'use strict';
(function () {
  const $ = (id) => document.getElementById(id);
  const ARCHS = [
    ['persona', 'Persona'], ['humanoid', 'Personaje (antiguo)'], ['pig', 'Cerdo'], ['dog', 'Perro'], ['cat', 'Gato'],
    ['tree', 'Árbol'], ['item', 'Objeto'], ['chair', 'Silla'],
  ];
  const DIR_ES = {
    down: 'Abajo', down_right: 'Abajo a la derecha', right: 'Derecha', up_right: 'Arriba a la derecha', up: 'Arriba',
    up_left: 'Arriba a la izquierda', left: 'Izquierda', down_left: 'Abajo a la izquierda',
  };
  const DIR_ARROW = { down: '↓', down_right: '↘', right: '→', up_right: '↗', up: '↑', up_left: '↖', left: '←', down_left: '↙' };
  const COMPASS = [['up_left', 'up', 'up_right'], ['left', null, 'right'], ['down_left', 'down', 'down_right']];
  const GRID_POS = { up_left: [0, 0], up: [1, 0], up_right: [2, 0], left: [0, 1], right: [2, 1], down_left: [0, 2], down: [1, 2], down_right: [2, 2] };
  const CLIP_ES = { idle: 'Reposo', walk: 'Caminar', run: 'Correr', static: 'Estática', sway: 'Mecerse' };
  const VIEWS = [['rpg34', 'RPG 3/4'], ['side', 'Lateral'], ['iso', 'Isométrica'], ['top', 'Cenital']];
  const BGS = [['checker', 'Ajedrez'], ['grass', 'Hierba'], ['dark', 'Oscuro']];
  const LS_CHARS = 'paradice-creator:v1:personajes';
  const LS_PREFS = 'paradice-creator:v1:vista';
  const DESK = !!(window.PXBridge && window.PXBridge.native);
  const reducedMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  function clipLabel(name) {
    if (CLIP_ES[name]) return CLIP_ES[name];
    const m = /^(\w+?)_to_(\w+)$/.exec(name);
    if (m) return (CLIP_ES[m[1]] || m[1]) + ' → ' + (CLIP_ES[m[2]] || m[2]);
    return name;
  }
  function el(tag, attrs, ...kids) {
    const e = document.createElement(tag);
    if (attrs) for (const k in attrs) {
      if (k === 'class') e.className = attrs[k]; else if (k === 'text') e.textContent = attrs[k];
      else if (k.startsWith('on')) e.addEventListener(k.slice(2), attrs[k]); else if (attrs[k] !== false && attrs[k] != null) e.setAttribute(k, attrs[k] === true ? '' : attrs[k]);
    }
    for (const kid of kids) if (kid != null) e.append(kid);
    return e;
  }
  let toastTimer = 0;
  function toast(msg, err) {
    const t = $('toast'); t.textContent = msg; t.className = 'toast show' + (err ? ' err' : '');
    clearTimeout(toastTimer); toastTimer = setTimeout(() => { t.className = 'toast'; }, 2600);
  }

  // ------------------------------------------------------------------ motor
  const E = {};
  async function initEngine() {
    const M = await createPixmotor();
    E.M = M;
    const cw = (n, r, a) => M.cwrap(n, r, a);
    E.version = cw('pmw_version', 'string', []);
    E.error = cw('pmw_error', 'string', []);
    E.schema = cw('pmw_schema', 'string', ['string']);
    E.sample = cw('pmw_sample', 'string', ['string', 'number']);
    E.ramp = cw('pmw_ramp', 'string', ['string']);
    E.open = cw('pmw_open', 'number', ['number', 'string', 'string', 'string']);
    E.info = cw('pmw_info', 'string', ['number']);
    E.frame = cw('pmw_frame', 'number', ['number', 'number', 'number', 'number']);
    E.phase = cw('pmw_phase', 'number', ['number', 'number', 'number', 'number']);
    E.clipDir = cw('pmw_clip_dir', 'number', ['number', 'number', 'number']);
    E.sheetPng = cw('pmw_sheet_png', 'number', ['number', 'number']);
    E.encodePng = cw('pmw_encode_png', 'number', ['number', 'number', 'number']);
    E.metadata = cw('pmw_metadata', 'number', ['number', 'string']);
    E.tres = cw('pmw_tres', 'number', ['number', 'string', 'string']);
    E.outSize = cw('pmw_out_size', 'number', []);
    E.outData = cw('pmw_out_data', 'number', []);
    E.outBytes = () => M.HEAPU8.slice(E.outData(), E.outData() + E.outSize());
    E.outText = () => new TextDecoder().decode(E.outBytes());
    E.copy = (ptr, n) => M.HEAPU8.slice(ptr, ptr + n);
  }

  // ------------------------------------------------------------------ estado
  const schemas = {};
  function schemaOf(a) { return schemas[a] || (schemas[a] = JSON.parse(E.schema(a))); }
  function defaultsOf(a) { const o = {}; for (const p of schemaOf(a)) o[p.id] = p.default; return o; }
  function normalize(a, raw) {
    const out = defaultsOf(a);
    if (raw && typeof raw === 'object') for (const p of schemaOf(a)) {
      if (!(p.id in raw)) continue;
      let v = raw[p.id];
      if (p.type === 'float' || p.type === 'int') {
        v = Number(v); if (!Number.isFinite(v)) continue;
        v = Math.min(p.max, Math.max(p.min, v)); if (p.type === 'int') v = Math.round(v);
      } else if (p.type === 'bool') v = !!v;
      else if (!p.options.some((o) => o.id === v)) continue;
      out[p.id] = v;
    }
    return out;
  }
  const state = { archetype: 'persona', params: {}, seed: null, name: '' };
  const memory = {}; // parámetros recordados por arquetipo al cambiar de tipo
  const prefs = Object.assign({ size: 32, view: 'rpg34', bg: 'checker', zoom: 0, grid: false, anim: 'idle', dir: 'down' }, (() => {
    try { return JSON.parse(localStorage.getItem(LS_PREFS)) || {}; } catch (e) { return {}; }
  })());
  const live = { rotate: false, pause: false, icon: false, dirIdx: 0, clipIdx: 0, az: 0 };
  function savePrefs() { try { localStorage.setItem(LS_PREFS, JSON.stringify(prefs)); } catch (e) { /* sin almacenamiento */ } }

  // historial (deshacer/rehacer)
  const hist = { list: [], idx: -1 };
  const snap = () => JSON.stringify({ archetype: state.archetype, params: state.params, seed: state.seed });
  function commit() {
    const s = snap();
    if (hist.idx >= 0 && hist.list[hist.idx] === s) return;
    hist.list.length = hist.idx + 1; hist.list.push(s);
    if (hist.list.length > 200) hist.list.shift();
    hist.idx = hist.list.length - 1; updateHistButtons();
  }
  function applySnap(s) {
    const o = JSON.parse(s);
    const changed = o.archetype !== state.archetype;
    state.archetype = o.archetype; state.params = o.params; state.seed = o.seed;
    if (changed) { buildArchetypeUI(); } else syncControls();
    syncSeed(); markDirty();
  }
  function undo() { if (hist.idx > 0) { hist.idx--; applySnap(hist.list[hist.idx]); updateHistButtons(); } }
  function redo() { if (hist.idx < hist.list.length - 1) { hist.idx++; applySnap(hist.list[hist.idx]); updateHistButtons(); } }
  function updateHistButtons() { $('btnUndo').disabled = hist.idx <= 0; $('btnRedo').disabled = hist.idx >= hist.list.length - 1; }

  // ------------------------------------------------------------------ controles generados del esquema
  const controls = {}; // id -> {set(v), root}
  // Contexto de un conjunto de controles: prefijo de ids, registro y qué hacer al cambiar un valor.
  const creatorCtx = { prefix: 'c', controls, apply(id, v, final) { state.params[id] = v; markDirty(); if (final) commit(); } };
  const decimals = (step) => { const s = String(step); const i = s.indexOf('.'); return i < 0 ? 0 : s.length - i - 1; };
  const nice = (g) => g.charAt(0).toUpperCase() + g.slice(1).replace(/_/g, ' ');
  let uid = 0;

  function radioGroup(container, name, items, current, onPick, extra) {
    container.textContent = '';
    for (const it of items) {
      const id = 'r' + (++uid);
      const input = el('input', { type: 'radio', name, id, value: it.value });
      if (String(it.value) === String(current)) input.checked = true;
      input.addEventListener('change', () => { if (input.checked) onPick(it.value); });
      const label = el('label', { for: id, title: it.title || null });
      const opt = el('span', { class: 'opt' + (it.swatch ? ' has-swatch' : '') });
      if (it.swatch) {
        const sw = el('span', { class: 'swatch', 'aria-hidden': 'true' });
        for (const c of it.swatch) { const i = el('i'); i.style.background = c; sw.append(i); }
        opt.append(sw);
        input.setAttribute('aria-label', it.label);
      } else opt.append(it.label);
      label.append(input, opt);
      container.append(label);
    }
    return () => (container.querySelector('input:checked') || {}).value;
  }
  function setRadio(container, value) {
    for (const i of container.querySelectorAll('input')) i.checked = String(i.value) === String(value);
  }

  function makeControl(p, ctx = creatorCtx) {
    const root = el('div', { class: 'ctl' });
    const head = el('div', { class: 'head' });
    const labId = ctx.prefix + '-' + p.id;
    const name = el('span', { class: 'name', id: labId + '-l', text: p.label_es });
    const reset = el('button', { type: 'button', class: 'reset', title: 'Restablecer este valor', 'aria-label': 'Restablecer ' + p.label_es, text: '↺' });
    head.append(name, reset); root.append(head);
    let setter;
    const apply = (v, final) => {
      root.classList.toggle('changed', v !== p.default);
      ctx.apply(p.id, v, final);
    };
    if (p.type === 'float' || p.type === 'int') {
      const dec = p.type === 'int' ? 0 : decimals(p.step);
      const range = el('input', { type: 'range', id: labId, min: p.min, max: p.max, step: p.step, 'aria-labelledby': labId + '-l' });
      const num = el('input', { type: 'number', min: p.min, max: p.max, step: p.step, 'aria-label': p.label_es + ' (valor)', inputmode: 'decimal' });
      const show = (v) => { range.value = v; num.value = Number(v).toFixed(dec); };
      const clamp = (v) => { v = Math.min(p.max, Math.max(p.min, v)); if (p.type === 'int') v = Math.round(v); return Math.round(v * 1e6) / 1e6; };
      range.addEventListener('input', () => { const v = clamp(Number(range.value)); num.value = v.toFixed(dec); apply(v, false); });
      range.addEventListener('change', () => commit());
      num.addEventListener('change', () => { const x = Number(num.value); const v = clamp(Number.isFinite(x) ? x : p.default); show(v); apply(v, true); });
      root.append(el('div', { class: 'line' }, range, num));
      setter = (v) => { show(v); root.classList.toggle('changed', v !== p.default); };
    } else if (p.type === 'bool') {
      const cb = el('input', { type: 'checkbox', id: labId, role: 'switch', 'aria-labelledby': labId + '-l' });
      const sw = el('label', { class: 'switch', for: labId }, cb, el('span', { class: 'track' }), el('span', { text: 'Activado' }));
      cb.addEventListener('change', () => apply(cb.checked, true));
      root.append(sw);
      setter = (v) => { cb.checked = !!v; root.classList.toggle('changed', !!v !== !!p.default); };
    } else {
      const box = el('div', { class: 'seg', role: 'radiogroup', 'aria-labelledby': labId + '-l' });
      const items = p.options.map((o) => {
        const ramp = E.ramp(o.id);
        return { value: o.id, label: o.label_es, title: o.label_es, swatch: ramp ? ramp.split(',') : null };
      });
      radioGroup(box, ctx.prefix + '-p-' + p.id, items, p.default, (v) => apply(v, true));
      root.append(box);
      setter = (v) => { setRadio(box, v); root.classList.toggle('changed', v !== p.default); };
      if (p.options.length > 5) root.classList.add('wide');
    }
    reset.addEventListener('click', () => { setter(p.default); apply(p.default, true); });
    ctx.controls[p.id] = { set: setter, root };
    return root;
  }

  function buildParamsUI() {
    const host = $('params'); host.textContent = '';
    for (const k in controls) delete controls[k];
    const groups = new Map();
    for (const p of schemaOf(state.archetype)) {
      if (!groups.has(p.group)) groups.set(p.group, []);
      groups.get(p.group).push(p);
    }
    for (const [g, ps] of groups) {
      const body = el('div', { class: 'body' });
      for (const p of ps) body.append(makeControl(p));
      host.append(el('details', { class: 'grp', open: true }, el('summary', { text: nice(g) }), body));
    }
    syncControls();
  }
  function syncControls() {
    for (const p of schemaOf(state.archetype)) controls[p.id].set(state.params[p.id]);
  }

  function buildArchetypeUI() {
    setRadio($('archetypes'), state.archetype);
    buildParamsUI();
    $('rowIcon').hidden = state.archetype !== 'item';
    if (state.archetype !== 'item') live.icon = false;
    $('chkIcon').checked = live.icon;
  }
  function syncSeed() { $('seed').value = state.seed == null ? '' : state.seed; }

  function setArchetype(a, params, seed) {
    memory[state.archetype] = { params: state.params, seed: state.seed };
    state.archetype = a;
    const m = memory[a];
    state.params = params ? normalize(a, params) : (m ? m.params : defaultsOf(a));
    state.seed = seed !== undefined ? seed : (m ? m.seed : null);
    buildArchetypeUI(); syncSeed(); markDirty(); commit();
  }

  function rollSeed(seed) {
    if (seed == null) { const a = new Uint32Array(1); crypto.getRandomValues(a); seed = a[0]; }
    seed = Math.max(0, Math.min(4294967295, Math.floor(Number(seed) || 0)));
    const sp = E.sample(state.archetype, seed);
    if (!sp) { toast('No se pudo tirar la semilla: ' + E.error(), true); return; }
    state.params = normalize(state.archetype, JSON.parse(sp)); state.seed = seed;
    syncControls(); syncSeed(); markDirty(); commit();
  }
  function resetAll() {
    state.params = defaultsOf(state.archetype); state.seed = null;
    syncControls(); syncSeed(); markDirty(); commit();
  }

  // ------------------------------------------------------------------ render en vivo
  const stats = { lastMs: 0, count: 0, frames: 0 };
  let dirty = true, needDraw = true, ver = 0, info = null, cache = new Map();
  const stage = $('stage'), sctx = stage.getContext('2d', { willReadFrequently: true });
  const gridC = $('gridCanvas'), gctx = gridC.getContext('2d');
  const tmp = document.createElement('canvas'), tctx = tmp.getContext('2d');
  const bgCache = new Map();
  function markDirty() { dirty = true; needDraw = true; }

  function rendererOpts(size, view, dirs, icon, anims) {
    if (icon) return { preset: 'icon', size };
    const o = { preset: 'paradice', dirs, size, view };
    if (anims) o.anims = anims;
    return o;
  }
  function frameImage(clip, dir, f) {
    const key = clip + '|' + dir + '|' + f;
    let im = cache.get(key);
    if (im) return im;
    const ptr = E.frame(0, clip, f, dir);
    if (!ptr) return null;
    const n = info.w * info.h * 4;
    im = new ImageData(new Uint8ClampedArray(E.copy(ptr, n).buffer), info.w, info.h);
    cache.set(key, im);
    return im;
  }

  function rebuild() {
    const t0 = performance.now();
    const opts = rendererOpts(prefs.size, prefs.view, 8, live.icon && state.archetype === 'item');
    if (E.open(0, state.archetype, JSON.stringify(state.params), JSON.stringify(opts)) !== 0) {
      $('readout').textContent = 'Error del motor: ' + E.error(); return;
    }
    info = JSON.parse(E.info(0));
    ver++; cache = new Map();
    // elegir clip por nombre y dirección por nombre
    let ci = info.clips.findIndex((c) => c.name === prefs.anim);
    if (ci < 0) ci = Math.max(0, info.clips.findIndex((c) => c.name === 'idle'));
    live.clipIdx = ci; prefs.anim = info.clips[ci].name;
    let di = info.dirs.findIndex((d) => d.name === prefs.dir);
    live.dirIdx = di < 0 ? 0 : di;
    fillAnimSelect();
    buildCompass();
    // todos los frames del clip actual en la dirección actual (es lo que se mide)
    const clip = info.clips[ci];
    for (let f = 0; f < clip.frames; f++) frameImage(ci, live.dirIdx, f);
    stats.lastMs = performance.now() - t0; stats.count++; stats.frames = clip.frames;
    stats.size = info.w; stats.clip = clip.name;
    animT0 = performance.now(); lastFrame = -1;
    dirty = false; needDraw = true;
  }

  function fillAnimSelect() {
    const sel = $('selAnim');
    const sig = info.clips.map((c) => c.name).join();
    if (sel.dataset.sig !== sig) {
      sel.textContent = '';
      info.clips.forEach((c, i) => sel.append(el('option', { value: c.name, text: clipLabel(c.name) })));
      sel.dataset.sig = sig;
    }
    sel.value = info.clips[live.clipIdx].name;
    sel.disabled = info.clips.length < 2;
  }
  let compassSig = '';
  function buildCompass() {
    const host = $('compass');
    const sig = info.dirs.map((d) => d.name).join();
    if (sig !== compassSig || host.childElementCount === 0) {
      compassSig = sig; host.textContent = '';
      for (const row of COMPASS) for (const name of row) {
        if (name == null) {
          const b = el('button', { type: 'button', class: 'center', 'aria-pressed': 'false', title: 'Girar automáticamente', 'aria-label': 'Girar automáticamente', text: 'girar' });
          b.addEventListener('click', () => setRotate(!live.rotate));
          b.id = 'btnRotate'; host.append(b); continue;
        }
        const idx = info.dirs.findIndex((d) => d.name === name);
        const b = el('button', { type: 'button', 'aria-pressed': 'false', title: DIR_ES[name], 'aria-label': DIR_ES[name], 'data-dir': name, text: DIR_ARROW[name] });
        if (idx < 0) b.disabled = true;
        b.addEventListener('click', () => { setRotate(false); prefs.dir = name; savePrefs(); markDirty(); });
        host.append(b);
      }
    }
    for (const b of host.querySelectorAll('[data-dir]')) b.setAttribute('aria-pressed', String(!live.rotate && b.dataset.dir === info.dirs[live.dirIdx].name));
    $('btnRotate').setAttribute('aria-pressed', String(live.rotate));
    $('btnRotate').disabled = info.dirs.length < 2;
  }
  function setRotate(on) {
    live.rotate = on && info && info.dirs.length > 1; $('chkRotate').checked = live.rotate;
    if (info) buildCompass(); needDraw = true;
  }

  function bgCanvas(w, h, size, kind = prefs.bg) {
    const key = kind + '|' + w + 'x' + h + '|' + size;
    let c = bgCache.get(key); if (c) return c;
    c = document.createElement('canvas'); c.width = w; c.height = h;
    const g = c.getContext('2d');
    if (kind === 'dark') { g.fillStyle = '#16181d'; g.fillRect(0, 0, w, h); }
    else if (kind === 'checker') {
      const cell = Math.max(2, size / 8);
      for (let y = 0; y < h; y += cell) for (let x = 0; x < w; x += cell) {
        g.fillStyle = (((x / cell) + (y / cell)) & 1) ? '#2c3038' : '#23262d'; g.fillRect(x, y, cell, cell);
      }
    } else {
      g.fillStyle = '#3a6a3a'; g.fillRect(0, 0, w, h);
      let s = 12345;
      const rnd = () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; };
      for (let i = 0; i < w * h / 14; i++) {
        const x = Math.floor(rnd() * w), y = Math.floor(rnd() * h), r = rnd();
        g.fillStyle = r < .5 ? '#336233' : (r < .8 ? '#448044' : '#2c552e'); g.fillRect(x, y, 1, 1);
        if (r > .9 && y > 0) { g.fillStyle = '#58994f'; g.fillRect(x, y - 1, 1, 1); }
      }
    }
    bgCache.set(key, c); return c;
  }
  function putSprite(ctx, im, x, y) {
    tmp.width = im.width; tmp.height = im.height; tctx.putImageData(im, 0, 0); ctx.drawImage(tmp, x, y);
  }
  function setCanvasCss(canvas, cells) {
    const avail = Math.max(64, $('stageWrap').clientWidth - 22);
    let z = prefs.zoom || autoZoom();
    z = Math.max(1, Math.min(z, Math.floor(avail / (info.w * cells))));
    canvas.style.width = info.w * cells * z + 'px'; canvas.style.height = info.h * cells * z + 'px';
    return z;
  }
  function autoZoom() { return window.innerWidth < 900 ? (prefs.size >= 64 ? 3 : 5) : (prefs.size >= 64 ? 5 : 8); }

  let animT0 = 0, lastFrame = -1, lastT = 0;
  function currentFrameIndex(clip, now) {
    if (live.pause) return Math.max(0, lastFrame);
    return Math.floor(((now - animT0) / 1000) * clip.fps) % Math.max(1, clip.frames);
  }
  function draw(now) {
    const clip = info.clips[live.clipIdx];
    const f = currentFrameIndex(clip, now);
    const rotating = live.rotate;
    if (rotating) live.az = (live.az - (now - lastT) * 0.06) % 360; // 60 °/s
    lastT = now;
    if (!needDraw && f === lastFrame && !rotating) return;
    needDraw = false; lastFrame = f;
    const w = info.w, h = info.h;
    const getIm = (dir) => frameImage(live.clipIdx, dir, f);
    let main;
    if (rotating) {
      const ptr = E.phase(0, live.clipIdx, (f + 0.5) / clip.frames, live.az);
      main = ptr ? new ImageData(new Uint8ClampedArray(E.copy(ptr, w * h * 4).buffer), w, h) : null;
    } else main = getIm(live.dirIdx);
    if (prefs.grid && info.dirs.length === 8) {
      gridC.hidden = false; stage.hidden = true;
      gridC.width = w * 3; gridC.height = h * 3; gctx.drawImage(bgCanvas(w * 3, h * 3, w), 0, 0);
      info.dirs.forEach((d, i) => {
        const [cx, cy] = GRID_POS[d.name] || [1, 1];
        const im = getIm(i); if (im) putSprite(gctx, im, cx * w, cy * h);
        if (!rotating && i === live.dirIdx) { gctx.strokeStyle = '#e2a84a'; gctx.lineWidth = 1; gctx.strokeRect(cx * w + .5, cy * h + .5, w - 1, h - 1); }
      });
      if (main) putSprite(gctx, main, w, h);
      setCanvasCss(gridC, 3);
    } else {
      gridC.hidden = true; stage.hidden = false;
      stage.width = w; stage.height = h; sctx.drawImage(bgCanvas(w, h, w), 0, 0);
      if (main) putSprite(sctx, main, 0, 0);
      setCanvasCss(stage, 1);
    }
    readout(clip, f);
  }
  function readout(clip, f) {
    const dirName = live.rotate ? 'girando ' + Math.round(((-live.az % 360) + 360) % 360) + '°' : (DIR_ES[info.dirs[live.dirIdx].name] || info.dirs[live.dirIdx].name).toLowerCase();
    $('readout').textContent = `${clipLabel(clip.name)} · fotograma ${f + 1}/${clip.frames} · ${clip.fps} fps · ${dirName} · ${info.w}px · ${stats.lastMs.toFixed(1)} ms`;
  }
  function loop(now) {
    if (PX.activeView === 'chars') {
      if (dirty) rebuild();
      if (info) draw(now);
    }
    requestAnimationFrame(loop);
  }

  // ------------------------------------------------------------------ vista previa: controles
  function buildViewControls() {
    radioGroup($('segSize'), 'size', [{ value: 32, label: '32 px' }, { value: 64, label: '64 px' }], prefs.size, (v) => { prefs.size = Number(v); savePrefs(); markDirty(); });
    radioGroup($('segView'), 'view', VIEWS.map(([v, l]) => ({ value: v, label: l })), prefs.view, (v) => { prefs.view = v; savePrefs(); markDirty(); });
    radioGroup($('segBg'), 'bg', BGS.map(([v, l]) => ({ value: v, label: l })), prefs.bg, (v) => { prefs.bg = v; savePrefs(); needDraw = true; });
    const z = [{ value: 0, label: 'Auto' }]; for (let i = 2; i <= 8; i++) z.push({ value: i, label: i + '×' });
    radioGroup($('segZoom'), 'zoom', z, prefs.zoom, (v) => { prefs.zoom = Number(v); savePrefs(); needDraw = true; });
    $('selAnim').addEventListener('change', (e) => { prefs.anim = e.target.value; savePrefs(); markDirty(); });
    $('chkPause').addEventListener('change', (e) => { live.pause = e.target.checked; if (!live.pause) animT0 = performance.now() - (Math.max(0, lastFrame) / (info.clips[live.clipIdx].fps)) * 1000; needDraw = true; });
    $('chkGrid').checked = !!prefs.grid;
    $('chkGrid').addEventListener('change', (e) => { prefs.grid = e.target.checked; savePrefs(); needDraw = true; });
    $('chkRotate').addEventListener('change', (e) => setRotate(e.target.checked));
    $('chkIcon').addEventListener('change', (e) => { live.icon = e.target.checked; markDirty(); });
    gridC.addEventListener('click', (e) => {
      if (!info) return;
      const r = gridC.getBoundingClientRect();
      const cx = Math.floor(((e.clientX - r.left) / r.width) * 3), cy = Math.floor(((e.clientY - r.top) / r.height) * 3);
      const d = info.dirs.find((x) => { const p = GRID_POS[x.name]; return p && p[0] === cx && p[1] === cy; });
      if (d) { setRotate(false); prefs.dir = d.name; savePrefs(); markDirty(); }
    });
    if (window.innerWidth < 900) $('viewopts').open = false;
    if (window.ResizeObserver) new ResizeObserver(() => { needDraw = true; }).observe($('stageWrap'));
    window.addEventListener('resize', () => { needDraw = true; });
  }

  // ------------------------------------------------------------------ archivos: JSON, guardados locales
  // Dentro del visor de Claude las descargas normales se bloquean: se usa su capacidad "downloads" si existe.
  let hostDl = null;
  if (window.claude && typeof window.claude.use === 'function') {
    window.claude.use('downloads').then((d) => { hostDl = d; }).catch(() => {});
  }
  function blobToBase64(blob) {
    return new Promise((res, rej) => {
      const r = new FileReader();
      r.onload = () => res(String(r.result).split(',')[1] || '');
      r.onerror = () => rej(r.error);
      r.readAsDataURL(blob);
    });
  }
  async function download(blob, filename) {
    if (DESK) { // escritorio: cuadro de diálogo nativo "Guardar como"
      try {
        const r = await PXBridge.call('save_file', filename, await blobToBase64(blob));
        if (r.path) toast('Guardado: ' + r.path);
      } catch (e) { toast(e.message || 'No se pudo guardar el archivo.', true); }
      return;
    }
    if (hostDl) {
      try { await hostDl.save({ filename, data: blob }); }
      catch (e) { toast('La descarga se canceló o no está permitida aquí.', true); }
      return;
    }
    const a = el('a', { href: URL.createObjectURL(blob), download: filename });
    document.body.append(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 4000);
  }
  const safeName = (s, fallback) => (String(s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9_-]+/g, '_').replace(/^_+|_+$/g, '').slice(0, 40)) || fallback;
  function charJson() { return JSON.stringify({ archetype: state.archetype, params: state.params, seed: state.seed }, null, 1) + '\n'; }

  function loadCharacter(o, name) {
    if (!o || typeof o !== 'object' || !ARCHS.some((a) => a[0] === o.archetype) || typeof o.params !== 'object' || o.params === null) throw new Error('El archivo no es un personaje válido (faltan "archetype" o "params").');
    let seed = o.seed; seed = (seed == null || !Number.isFinite(Number(seed))) ? null : Math.max(0, Math.floor(Number(seed)));
    memory[state.archetype] = { params: state.params, seed: state.seed };
    state.archetype = o.archetype; state.params = normalize(o.archetype, o.params); state.seed = seed;
    if (name) { $('charName').value = name; $('expName').value = safeName(name, ''); }
    buildArchetypeUI(); syncSeed(); markDirty(); commit();
  }

  function thumbDataUrl() {
    if (!info) return '';
    let ci = info.clips.findIndex((c) => c.name === 'idle'); if (ci < 0) ci = 0;
    const im = frameImage(ci, 0, 0); if (!im) return '';
    const c = document.createElement('canvas'); c.width = im.width; c.height = im.height; c.getContext('2d').putImageData(im, 0, 0);
    return c.toDataURL('image/png');
  }
  let charsCache = []; // escritorio: personajes leídos de la carpeta del usuario
  const readChars = () => { if (DESK) return charsCache; try { return JSON.parse(localStorage.getItem(LS_CHARS)) || []; } catch (e) { return []; } };
  function writeChars(l) { try { localStorage.setItem(LS_CHARS, JSON.stringify(l)); return true; } catch (e) { toast('No se pudo guardar (almacenamiento lleno o bloqueado).', true); return false; } }
  function renderSaved() {
    const list = readChars(), ul = $('savedList'); ul.textContent = '';
    $('savedEmpty').hidden = list.length > 0;
    for (const c of list) {
      const arch = (ARCHS.find((a) => a[0] === c.archetype) || [0, c.archetype])[1];
      const img = el('img', { alt: 'Miniatura de ' + c.name, width: 64, height: 64, src: c.thumb || '' });
      const load = el('button', { type: 'button', text: 'Cargar', onclick: () => { loadCharacter(c, c.name); toast('Cargado: ' + c.name); } });
      const del = el('button', { type: 'button', text: 'Borrar', 'aria-label': 'Borrar ' + c.name, onclick: () => removeChar(c.id) });
      ul.append(el('li', null, img, el('div', { class: 'meta' }, el('b', { text: c.name }), el('span', { text: arch + (c.seed != null ? ' · semilla ' + c.seed : '') })), el('div', { class: 'btns' }, load, del)));
    }
  }
  async function removeChar(id) {
    if (DESK) {
      try { await PXBridge.call('chars_delete', id); charsCache = charsCache.filter((x) => x.id !== id); } catch (e) { toast(e.message, true); }
      renderSaved(); return;
    }
    writeChars(readChars().filter((x) => x.id !== id)); renderSaved();
  }
  async function saveLocal() {
    const name = ($('charName').value || '').trim() || 'Mi personaje';
    const item = { id: Date.now().toString(36) + Math.random().toString(36).slice(2, 6), name, archetype: state.archetype, params: state.params, seed: state.seed, thumb: thumbDataUrl(), ts: Date.now() };
    if (DESK) {
      try { const r = await PXBridge.call('chars_save', item); charsCache.unshift(item); renderSaved(); toast('Guardado en ' + r.path); } catch (e) { toast(e.message || 'No se pudo guardar.', true); }
      return;
    }
    const list = readChars();
    list.unshift(item);
    if (writeChars(list.slice(0, 60))) { renderSaved(); toast('Guardado en este navegador: ' + name); }
  }

  // ------------------------------------------------------------------ zip (solo almacenado) y exportación
  const CRC = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
  function crc32(u8) { let c = 0xffffffff; for (let i = 0; i < u8.length; i++) c = CRC[(c ^ u8[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
  function makeZip(files) { // files: [{name, data:Uint8Array}] -> Blob
    const enc = new TextEncoder(), parts = [], central = []; let offset = 0;
    const d = new Date(), dosTime = (d.getHours() << 11) | (d.getMinutes() << 5) | (d.getSeconds() >> 1);
    const dosDate = ((Math.max(1980, d.getFullYear()) - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate();
    for (const f of files) {
      const nm = enc.encode(f.name), crc = crc32(f.data), sz = f.data.length;
      const lh = new DataView(new ArrayBuffer(30));
      lh.setUint32(0, 0x04034b50, true); lh.setUint16(4, 20, true); lh.setUint16(6, 0x0800, true); lh.setUint16(8, 0, true);
      lh.setUint16(10, dosTime, true); lh.setUint16(12, dosDate, true); lh.setUint32(14, crc, true); lh.setUint32(18, sz, true); lh.setUint32(22, sz, true);
      lh.setUint16(26, nm.length, true); lh.setUint16(28, 0, true);
      parts.push(lh.buffer, nm, f.data);
      const ch = new DataView(new ArrayBuffer(46));
      ch.setUint32(0, 0x02014b50, true); ch.setUint16(4, 20, true); ch.setUint16(6, 20, true); ch.setUint16(8, 0x0800, true); ch.setUint16(10, 0, true);
      ch.setUint16(12, dosTime, true); ch.setUint16(14, dosDate, true); ch.setUint32(16, crc, true); ch.setUint32(20, sz, true); ch.setUint32(24, sz, true);
      ch.setUint16(28, nm.length, true); ch.setUint32(42, offset, true);
      central.push(ch.buffer, nm);
      offset += 30 + nm.length + sz;
    }
    let csize = 0; for (const c of central) csize += c.byteLength;
    const end = new DataView(new ArrayBuffer(22));
    end.setUint32(0, 0x06054b50, true); end.setUint16(8, files.length, true); end.setUint16(10, files.length, true); end.setUint32(12, csize, true); end.setUint32(16, offset, true);
    return new Blob([...parts, ...central, end.buffer], { type: 'application/zip' });
  }

  const exp = { size: 32, dirs: 8, view: 'rpg34', anims: null, clips: [] };
  function expOpts(anims) {
    const icon = live.icon && state.archetype === 'item';
    return rendererOpts(exp.size, exp.view, exp.dirs, icon, anims);
  }
  function refreshExportClips() {
    // clips disponibles para el tipo actual con las opciones de exportación (ranura 1)
    if (E.open(1, state.archetype, JSON.stringify(state.params), JSON.stringify(expOpts('all'))) !== 0) return;
    const inf = JSON.parse(E.info(1));
    const names = inf.clips.map((c) => c.name);
    const prev = exp.anims;
    exp.clips = inf.clips;
    exp.anims = new Set(prev ? names.filter((n) => prev.has(n)) : names);
    if (!exp.anims.size) names.forEach((n) => exp.anims.add(n));
    const host = $('expAnims'); host.textContent = '';
    for (const c of inf.clips) {
      const id = 'ea-' + c.name;
      const cb = el('input', { type: 'checkbox', id, value: c.name });
      cb.checked = exp.anims.has(c.name);
      cb.addEventListener('change', () => { cb.checked ? exp.anims.add(c.name) : exp.anims.delete(c.name); updateExpInfo(); });
      host.append(el('label', { for: id }, cb, `${clipLabel(c.name)} (${c.frames})`));
    }
    $('expDirsField').hidden = inf.dirs.length < 2 && live.icon;
    updateExpInfo(inf);
  }
  function updateExpInfo(inf) {
    const nd = (live.icon && state.archetype === 'item') ? 1 : exp.dirs;
    let frames = 0; for (const c of exp.clips) if (exp.anims.has(c.name)) frames += c.frames * nd;
    $('expInfo').textContent = `${exp.anims.size} animaciones · ${nd} direcciones · ${frames} fotogramas de ${exp.size}×${exp.size} px.`;
    $('btnExportZip').disabled = exp.anims.size === 0;
  }
  function buildExportControls() {
    exp.size = prefs.size; exp.view = prefs.view;
    radioGroup($('expSize'), 'esize', [{ value: 32, label: '32 px' }, { value: 64, label: '64 px' }], exp.size, (v) => { exp.size = Number(v); refreshExportClips(); });
    radioGroup($('expDirs'), 'edirs', [{ value: 8, label: '8 (Paradice)' }, { value: 4, label: '4' }], exp.dirs, (v) => { exp.dirs = Number(v); refreshExportClips(); });
    radioGroup($('expView'), 'eview', VIEWS.map(([v, l]) => ({ value: v, label: l })), exp.view, (v) => { exp.view = v; refreshExportClips(); });
    $('expAll').addEventListener('click', () => { exp.clips.forEach((c) => exp.anims.add(c.name)); for (const i of $('expAnims').querySelectorAll('input')) i.checked = true; updateExpInfo(); });
    $('expNone').addEventListener('click', () => { exp.anims.clear(); for (const i of $('expAnims').querySelectorAll('input')) i.checked = false; updateExpInfo(); });
    $('btnExportZip').addEventListener('click', exportZip);
    $('btnExportPng').addEventListener('click', exportFramePng);
  }
  function exportZip() {
    const base = safeName($('expName').value || $('charName').value, state.archetype);
    const anims = exp.clips.map((c) => c.name).filter((n) => exp.anims.has(n));
    if (!anims.length) { toast('Elige al menos una animación.', true); return; }
    const t0 = performance.now();
    if (E.open(1, state.archetype, JSON.stringify(state.params), JSON.stringify(expOpts(anims))) !== 0) { toast('Error del motor: ' + E.error(), true); return; }
    const files = [];
    if (E.sheetPng(1, -1) !== 0) { toast('Error al generar la hoja: ' + E.error(), true); return; }
    files.push({ name: base + '_sheet.png', data: E.outBytes() });
    if ($('expPerAnim').checked) {
      const inf = JSON.parse(E.info(1));
      inf.clips.forEach((c, i) => { if (E.sheetPng(1, i) === 0) files.push({ name: base + '_' + c.name + '.png', data: E.outBytes() }); });
    }
    if (E.metadata(1, base) !== 0) { toast('Error en los metadatos: ' + E.error(), true); return; }
    files.splice(1, 0, { name: base + '.json', data: E.outBytes() });
    if (E.tres(1, base, 'res://') !== 0) { toast('Error en el .tres: ' + E.error(), true); return; }
    files.splice(2, 0, { name: base + '.tres', data: E.outBytes() });
    download(makeZip(files), base + '.zip');
    toast(`Exportado ${base}.zip (${files.length} archivos, ${(performance.now() - t0).toFixed(0)} ms)`);
  }
  function exportFramePng() {
    if (!info) return;
    const base = safeName($('expName').value || $('charName').value, state.archetype);
    const clip = info.clips[live.clipIdx], f = Math.max(0, lastFrame);
    let im;
    if (live.rotate) { const p = E.phase(0, live.clipIdx, (f + 0.5) / clip.frames, live.az); im = p ? new ImageData(new Uint8ClampedArray(E.copy(p, info.w * info.h * 4).buffer), info.w, info.h) : null; }
    else im = frameImage(live.clipIdx, live.dirIdx, f);
    if (!im) return;
    const ptr = E.M._malloc(im.data.length); E.M.HEAPU8.set(im.data, ptr);
    const rc = E.encodePng(ptr, im.width, im.height); E.M._free(ptr);
    if (rc !== 0) { toast('Error al codificar el PNG: ' + E.error(), true); return; }
    const dn = live.rotate ? 'giro' : info.dirs[live.dirIdx].name;
    download(new Blob([E.outBytes()], { type: 'image/png' }), `${base}_${clip.name}_${dn}_${f}.png`);
    toast('Fotograma exportado');
  }

  // ------------------------------------------------------------------ pestañas, atajos, arranque
  function initTabs() {
    const tabs = [['tabEdit', 'params'], ['tabSave', 'saved'], ['tabExport', 'export']];
    const select = (id, focus) => {
      for (const [t, p] of tabs) { const on = t === id; $(t).setAttribute('aria-selected', String(on)); $(t).tabIndex = on ? 0 : -1; $(p).hidden = !on; }
      if (id === 'tabExport') refreshExportClips();
      if (focus) $(id).focus();
    };
    tabs.forEach(([t], i) => {
      $(t).addEventListener('click', () => select(t));
      $(t).addEventListener('keydown', (e) => {
        let j = -1; if (e.key === 'ArrowRight') j = (i + 1) % 3; else if (e.key === 'ArrowLeft') j = (i + 2) % 3; else if (e.key === 'Home') j = 0; else if (e.key === 'End') j = 2;
        if (j >= 0) { e.preventDefault(); select(tabs[j][0], true); }
      });
    });
  }
  function initKeys() {
    window.addEventListener('keydown', (e) => {
      if (!(e.ctrlKey || e.metaKey) || e.altKey) return;
      const t = e.target, tag = t && t.tagName, type = t && t.type;
      if (tag === 'TEXTAREA' || (tag === 'INPUT' && (type === 'text' || type === 'number'))) return;
      const k = e.key.toLowerCase();
      if (k === 'z' && !e.shiftKey) { e.preventDefault(); undo(); } else if ((k === 'z' && e.shiftKey) || k === 'y') { e.preventDefault(); redo(); }
    });
  }

  async function main() {
    try { await initEngine(); await PXBridge.init(); } catch (e) { $('readout').textContent = 'No se pudo cargar el motor: ' + e; throw e; }
    // los módulos (catalog.js, export.js, studio.js) se registran al cargar; esperar a que estén todos los scripts
    if (document.readyState !== 'complete') await new Promise((r) => window.addEventListener('load', r, { once: true }));
    if (DESK) {
      document.getElementById('footEnv').textContent = 'nativo + WebAssembly';
      $('btnSaveLocal').textContent = 'Guardar en mi carpeta';
      $('savedHint').textContent = 'Los personajes se guardan como archivos .json en tu carpeta de documentos (botón «Abrir carpeta»). No se envía nada a ningún sitio.';
      $('btnOpenChars').addEventListener('click', () => PXBridge.call('open_folder', 'chars').catch((e) => toast(e.message, true)));
      try { charsCache = (await PXBridge.call('chars_list')).items || []; } catch (e) { toast(e.message, true); }
    }
    // arquetipos
    radioGroup($('archetypes'), 'arch', ARCHS.map(([v, l]) => ({ value: v, label: l })), state.archetype, (v) => setArchetype(v));
    state.params = defaultsOf(state.archetype);
    buildViewControls(); buildExportControls(); initTabs(); initKeys();
    $('btnUndo').addEventListener('click', undo); $('btnRedo').addEventListener('click', redo);
    $('btnReset').addEventListener('click', resetAll);
    $('btnRandom').addEventListener('click', () => rollSeed());
    $('seed').addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); rollSeed($('seed').value === '' ? null : $('seed').value); } });
    $('seed').addEventListener('change', () => { if ($('seed').value !== '') rollSeed($('seed').value); });
    $('btnSaveLocal').addEventListener('click', saveLocal);
    $('btnDownloadJson').addEventListener('click', () => download(new Blob([charJson()], { type: 'application/json' }), safeName($('charName').value, state.archetype) + '.json'));
    $('btnUploadJson').addEventListener('click', async () => {
      if (!DESK) { $('fileJson').click(); return; }
      try {
        const r = await PXBridge.call('open_text', 'Cargar personaje (JSON)');
        if (r.path) { loadCharacter(JSON.parse(r.text), r.name.replace(/\.json$/i, '')); toast('Personaje cargado: ' + r.name); }
      } catch (err) { toast(err.message || 'JSON no válido', true); }
    });
    $('fileJson').addEventListener('change', async (e) => {
      const f = e.target.files[0]; e.target.value = ''; if (!f) return;
      try { loadCharacter(JSON.parse(await f.text()), f.name.replace(/\.json$/i, '')); toast('Personaje cargado: ' + f.name); } catch (err) { toast(err.message || 'JSON no válido', true); }
    });
    if (reducedMotion) { live.rotate = false; }
    buildArchetypeUI(); syncSeed(); commit(); renderSaved();
    window.__creator = { state, stats, live, prefs, setParam: (id, v) => { state.params[id] = v; syncControls(); markDirty(); }, markDirty, get info() { return info; }, engine: E, rollSeed, setArchetype, undo, redo };
    requestAnimationFrame(loop);
    for (const mod of window.PXModules) { try { await mod(PX); } catch (e) { console.error(e); toast('Error al iniciar un módulo: ' + e.message, true); } }
  }

  // Utilidades compartidas con los demás módulos de la interfaz (catálogo, exportación, estudio).
  const PX = window.PX = {
    $, el, toast, radioGroup, setRadio, makeControl, clipLabel, safeName, download, makeZip, nice, E, DESK,
    DIR_ES, DIR_ARROW, COMPASS, GRID_POS, VIEWS, CLIP_ES, reducedMotion,
    activeView: 'chars', markCharsDirty() { markDirty(); },
    bgCanvas, normalizeParams: normalize,
  };
  main();
})();
