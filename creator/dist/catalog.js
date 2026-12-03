// © 2026 Byleem Codex.
// Pestaña Catálogo: árbol de categorías, búsqueda, cuadrícula de miniaturas (perezosas y en caché), detalle con
// sliders generados del esquema de la entrada (incl. «desgaste»), semilla, variantes, animación y dirección.
// El catálogo llega como un "paquete" JSON: en el navegador, el incrustado en catalog-data.js; en escritorio, el que
// la app nativa lee de una carpeta del disco. En ambos casos se carga en el motor WASM (pmw_cat_*) para renderizar.
'use strict';
window.PXModules.push(async function catalogModule(PX) {
  const { $, el, toast, radioGroup, setRadio, makeControl, clipLabel, E, DESK } = PX;
  const B = window.PXBridge;
  const SLOT_VIEW = 2, SLOT_THUMB = 3;

  // ------------------------------------------------------------------ envoltorios del motor
  const M = E.M, cw = (n, r, a) => M.cwrap(n, r, a);
  E.catReset = cw('pmw_cat_reset', 'number', []);
  E.catCategories = cw('pmw_cat_categories', 'string', []);
  E.catList = cw('pmw_cat_list', 'string', ['string', 'number']);
  E.catInfo = cw('pmw_cat_info', 'string', ['string']);
  E.catSchema = cw('pmw_cat_schema', 'string', ['string']);
  E.catParams = cw('pmw_cat_params', 'string', ['string', 'string', 'number', 'number']);
  E.catValidate = cw('pmw_cat_validate', 'string', []);
  E.catOpen = cw('pmw_cat_open', 'number', ['number', 'string', 'string', 'number', 'number', 'number', 'string']);
  // Las recetas pueden ser grandes: las cadenas se pasan por malloc (la pila de wasm es pequeña).
  function withStr(str, fn) {
    const n = M.lengthBytesUTF8(str) + 1, p = M._malloc(n);
    try { M.stringToUTF8(str, p, n); return fn(p); } finally { M._free(p); }
  }
  const catLoadRaw = cw('pmw_cat_load', 'number', ['string', 'number', 'string', 'string']);
  E.catLoad = (kind, json, source, dc) => withStr(json, (p) => catLoadRaw(kind, p, source, dc));

  // ------------------------------------------------------------------ estado
  const C = window.PXCatalog = {
    ready: false, entries: [], byId: new Map(), categories: [], loadErrors: [], source: '', dir: '',
    marked: new Set(), selected: null, listeners: [],
    onChange(fn) { C.listeners.push(fn); },
    emit() { for (const fn of C.listeners) fn(); },
    // entrada abierta con su semilla y cambios manuales (para exportarla tal cual)
    current() { return S.selected ? { id: S.selected, seed: S.seed, overrides: Object.assign({}, S.overrides) } : null; },
    reload: () => loadCatalog(),
  };
  const S = {
    size: Number(B.settings.get('catSize', 32)) || 32, query: '', cat: '', selected: null, seed: null, overrides: {},
    anim: 'idle', dir: 'down', varPage: 0, bg: false, pause: false,
  };
  const norm = (t) => String(t || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
  const thumbCache = new Map(); // `${size}|${id}` -> ImageData | null (error)

  // ------------------------------------------------------------------ carga del catálogo
  async function fetchBundle() {
    if (DESK) {
      const dir = B.settings.get('catalogDir', '');
      const r = await B.call('catalog_load', dir);
      C.dir = r.dir; C.source = r.dir;
      return r.bundle;
    }
    if (!window.PX_CATALOG) throw new Error('Este navegador no tiene el catálogo incrustado (catalog-data.js).');
    C.source = 'incluido en la página';
    return window.PX_CATALOG;
  }
  function loadBundle(b) {
    const errors = [];
    if (E.catReset() !== 0) throw new Error(E.error());
    const add = (kind, data, source, dc) => { if (E.catLoad(kind, JSON.stringify(data), source, dc || '') !== 0) errors.push(E.error()); };
    if (b.categories) add('categories', b.categories, 'categories.json', '');
    for (const r of b.recipes) add('recipes', r.data, r.source, r.category);
    for (const r of b.entries) add('entries', r.data, r.source, r.category);
    C.loadErrors = errors;
    C.categories = JSON.parse(E.catCategories() || '[]');
    C.entries = JSON.parse(E.catList('', 1) || '[]');
    C.byId = new Map(C.entries.map((e) => [e.id, e]));
    for (const e of C.entries) e._q = norm([e.label_es, e.id, e.recipe, (e.tags || []).join(' ')].join(' '));
  }
  async function loadCatalog() {
    thumbCache.clear();
    try {
      loadBundle(await fetchBundle());
      C.ready = C.entries.length > 0;
    } catch (e) {
      C.ready = false; C.entries = []; C.categories = []; C.byId = new Map(); C.loadErrors = [e.message || String(e)];
    }
    for (const id of [...C.marked]) if (!C.byId.has(id)) C.marked.delete(id);
    if (S.selected && !C.byId.has(S.selected)) closeDetail();
    if (S.cat && !findCat(C.categories, S.cat)) S.cat = '';
    buildTree(); applyFilter(); renderSource(); updateMarked();
    C.emit();
  }
  function findCat(list, path) {
    for (const n of list) { if (n.path === path) return n; const r = findCat(n.children || [], path); if (r) return r; }
    return null;
  }
  function renderSource() {
    const host = $('catSource'); host.textContent = '';
    if (!C.entries.length) {
      host.append(el('span', { class: 'bad', text: DESK ? 'No se encontró un catálogo. Usa «Carpeta del catálogo…» para elegir la carpeta que contiene recipes/ y entries/.' : 'El catálogo no está disponible.' }));
    } else host.append(`${C.entries.length} entradas · ${C.source}`);
    if (C.loadErrors.length) {
      const d = el('details', { class: 'errs' }, el('summary', { text: C.loadErrors.length + ' avisos al cargar' }), el('pre', { text: C.loadErrors.join('\n') }));
      host.append(d);
    }
  }

  // ------------------------------------------------------------------ árbol de categorías
  const treeState = { collapsed: new Set() };
  function buildTree() {
    const host = $('catTree'); host.textContent = '';
    const mk = (node, level) => {
      const kids = node.children || [];
      const li = el('li', { role: 'treeitem', 'aria-level': level, 'aria-selected': String(node.path === S.cat), 'data-path': node.path, tabindex: '-1' });
      if (kids.length) li.setAttribute('aria-expanded', String(!treeState.collapsed.has(node.path)));
      const line = el('div', { class: 'tline' });
      if (kids.length) {
        const tg = el('button', { type: 'button', class: 'ttoggle', tabindex: '-1', 'aria-hidden': 'true', text: '▾' });
        tg.addEventListener('click', (ev) => { ev.stopPropagation(); toggle(li); });
        line.append(tg);
      } else line.append(el('span', { class: 'ttoggle sp' }));
      line.append(el('span', { class: 'tlabel', text: node.label_es }), el('span', { class: 'tcount', text: String(node.count) }));
      li.append(line);
      line.addEventListener('click', () => { pickCat(node.path); li.focus(); });
      if (kids.length) {
        const ul = el('ul', { role: 'group' });
        for (const k of kids) ul.append(mk(k, level + 1));
        li.append(ul);
        if (treeState.collapsed.has(node.path)) ul.hidden = true;
      }
      li.addEventListener('keydown', onTreeKey);
      return li;
    };
    const ul = el('ul', { role: 'none', class: 'treeroot' });
    ul.append(mk({ path: '', label_es: 'Todo el catálogo', count: C.entries.length, children: C.categories }, 1));
    host.append(ul);
    const first = host.querySelector('[data-path="' + CSS.escape(S.cat) + '"]') || host.querySelector('[role=treeitem]');
    if (first) first.tabIndex = 0;
  }
  function visibleTreeItems() { return [...$('catTree').querySelectorAll('[role=treeitem]')].filter((li) => !li.parentElement.closest('ul[hidden]')); }
  function toggle(li, open) {
    const ul = li.querySelector(':scope > ul'); if (!ul) return;
    const want = open == null ? ul.hidden : open;
    ul.hidden = !want; li.setAttribute('aria-expanded', String(want));
    const p = li.dataset.path; if (want) treeState.collapsed.delete(p); else treeState.collapsed.add(p);
    li.querySelector(':scope > .tline > .ttoggle').textContent = want ? '▾' : '▸';
  }
  function onTreeKey(e) {
    if (e.target !== e.currentTarget) return;
    const li = e.currentTarget, items = visibleTreeItems(), i = items.indexOf(li);
    const focus = (t) => { if (!t) return; for (const x of items) x.tabIndex = -1; t.tabIndex = 0; t.focus(); };
    if (e.key === 'ArrowDown') { e.preventDefault(); e.stopPropagation(); focus(items[i + 1]); }
    else if (e.key === 'ArrowUp') { e.preventDefault(); e.stopPropagation(); focus(items[i - 1]); }
    else if (e.key === 'Home') { e.preventDefault(); e.stopPropagation(); focus(items[0]); }
    else if (e.key === 'End') { e.preventDefault(); e.stopPropagation(); focus(items[items.length - 1]); }
    else if (e.key === 'ArrowRight') {
      e.preventDefault(); e.stopPropagation();
      if (li.getAttribute('aria-expanded') === 'false') toggle(li, true); else if (li.getAttribute('aria-expanded') === 'true') focus(items[i + 1]);
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault(); e.stopPropagation();
      if (li.getAttribute('aria-expanded') === 'true') toggle(li, false); else focus(li.parentElement.closest('[role=treeitem]'));
    } else if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); e.stopPropagation(); pickCat(li.dataset.path); }
  }
  function pickCat(path) {
    S.cat = path;
    for (const li of $('catTree').querySelectorAll('[role=treeitem]')) li.setAttribute('aria-selected', String(li.dataset.path === path));
    applyFilter();
  }

  // ------------------------------------------------------------------ cuadrícula con miniaturas perezosas
  let visible = [], io = null, pending = [], pumping = false;
  const scaleFor = (size) => (size <= 16 ? 6 : size <= 32 ? 3 : 2);
  function inCat(cat, root) { return !root || cat === root || cat.startsWith(root + '/'); }
  function applyFilter() {
    const q = norm(S.query).trim().split(/\s+/).filter(Boolean);
    visible = C.entries.filter((e) => inCat(e.category, S.cat) && q.every((w) => e._q.includes(w)));
    renderGrid();
  }
  function renderGrid() {
    const ul = $('catGrid'); ul.textContent = '';
    if (io) io.disconnect();
    pending = [];
    const sc = scaleFor(S.size), box = Math.max(S.size * sc, 64);
    ul.style.setProperty('--tbox', box + 'px');
    const frag = document.createDocumentFragment();
    for (const e of visible) {
      const li = el('li', { class: 'tcell', 'data-id': e.id });
      const btn = el('button', { type: 'button', class: 'thumb', title: e.label_es + ' (' + e.id + ')', 'aria-current': String(e.id === S.selected), tabindex: '-1' });
      btn.append(el('span', { class: 'tc' }), el('span', { class: 'tl', text: e.label_es }));
      btn.addEventListener('click', () => select(e.id));
      const mk = el('input', { type: 'checkbox', class: 'mark', 'aria-label': 'Marcar «' + e.label_es + '» para exportar', title: 'Marcar para exportar' });
      mk.checked = C.marked.has(e.id);
      mk.addEventListener('change', () => { if (mk.checked) C.marked.add(e.id); else C.marked.delete(e.id); updateMarked(); C.emit(); });
      li.append(btn, mk);
      frag.append(li);
    }
    ul.append(frag);
    const cells = ul.querySelectorAll('.thumb');
    const start = ul.querySelector('[aria-current=true]') || cells[0];
    if (start) start.tabIndex = 0;
    $('catEmpty').hidden = visible.length > 0 || !C.entries.length;
    $('catCount').textContent = visible.length === C.entries.length ? `${visible.length} entradas` : `${visible.length} de ${C.entries.length} entradas`;
    if ('IntersectionObserver' in window) {
      io = new IntersectionObserver((list) => {
        for (const ent of list) {
          const li = ent.target;
          if (ent.isIntersecting) { if (!li._done && !li._q) { li._q = true; pending.push(li); } }
          else if (li._q && !li._done) { li._q = false; const i = pending.indexOf(li); if (i >= 0) pending.splice(i, 1); }
        }
        pump();
      }, { rootMargin: '300px 0px' });
      for (const li of ul.children) io.observe(li);
    } else { for (const li of ul.children) { li._q = true; pending.push(li); } pump(); }
  }
  function pump() {
    if (pumping || !pending.length) return;
    pumping = true;
    requestAnimationFrame(() => {
      pumping = false;
      const t0 = performance.now();
      while (pending.length && performance.now() - t0 < 10) paintCell(pending.shift());
      if (pending.length) pump();
    });
  }
  function paintCell(li) {
    if (li._done || !li.isConnected) return;
    const id = li.dataset.id, host = li.querySelector('.tc');
    const im = renderThumb(id, S.size);
    li._done = true;
    host.textContent = '';
    if (!im) { host.append(el('span', { class: 'terr', text: '!', title: E.error() })); return; }
    const c = el('canvas', { width: im.width, height: im.height, 'aria-hidden': 'true' });
    c.getContext('2d').putImageData(im, 0, 0);
    c.style.width = im.width * scaleFor(S.size) + 'px'; c.style.height = im.height * scaleFor(S.size) + 'px';
    host.append(c);
  }
  // Primer fotograma del icono de una entrada (preset «icon»: objeto centrado, sin sombra).
  function renderThumb(id, size, seed) {
    const key = size + '|' + id + (seed != null ? '|s' + seed : '');
    if (thumbCache.has(key)) return thumbCache.get(key);
    let im = null;
    if (E.catOpen(SLOT_THUMB, id, '{}', seed != null ? 1 : 0, seed || 0, size, JSON.stringify({ preset: 'icon', size })) === 0) {
      const inf = JSON.parse(E.info(SLOT_THUMB));
      let ci = inf.clips.findIndex((c) => c.name === 'idle'); if (ci < 0) ci = 0;
      const ptr = E.frame(SLOT_THUMB, ci, 0, 0);
      if (ptr) im = new ImageData(new Uint8ClampedArray(E.copy(ptr, inf.w * inf.h * 4).buffer), inf.w, inf.h);
    }
    thumbCache.set(key, im);
    return im;
  }
  C.renderThumb = renderThumb;

  function onGridKey(e) {
    const t = e.target.closest && e.target.closest('.thumb'); if (!t) return;
    const cells = [...$('catGrid').querySelectorAll('.thumb')], i = cells.indexOf(t);
    let j = -1;
    if (e.key === 'ArrowRight') j = i + 1; else if (e.key === 'ArrowLeft') j = i - 1; else if (e.key === 'Home') j = 0; else if (e.key === 'End') j = cells.length - 1;
    else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      const top = t.parentElement.offsetTop, dir = e.key === 'ArrowDown' ? 1 : -1;
      let k = i + dir;
      while (k >= 0 && k < cells.length && cells[k].parentElement.offsetTop === top) k += dir;
      if (k >= 0 && k < cells.length) j = nearestInRow(cells, k, t);
    }
    if (j < 0 || j >= cells.length) return;
    e.preventDefault();
    for (const c of cells) c.tabIndex = -1;
    cells[j].tabIndex = 0; cells[j].focus();
  }
  function nearestInRow(cells, k, ref) { // en la fila de cells[k], la celda más cercana en horizontal a `ref`
    const row = cells[k].parentElement.offsetTop, x = ref.parentElement.offsetLeft;
    let best = k, bd = Infinity;
    for (let m = k; m >= 0 && cells[m].parentElement.offsetTop === row; m--) { const d = Math.abs(cells[m].parentElement.offsetLeft - x); if (d < bd) { bd = d; best = m; } }
    for (let m = k; m < cells.length && cells[m].parentElement.offsetTop === row; m++) { const d = Math.abs(cells[m].parentElement.offsetLeft - x); if (d < bd) { bd = d; best = m; } }
    return best;
  }

  function updateMarked() {
    const n = C.marked.size;
    $('catMarked').textContent = n ? `${n} marcadas para exportar` : '';
    $('btnCatMarkNone').disabled = n === 0;
    for (const li of $('catGrid').children) { const cb = li.querySelector('.mark'); if (cb) cb.checked = C.marked.has(li.dataset.id); }
    if (S.selected) $('btnCatMark').textContent = C.marked.has(S.selected) ? 'Quitar la marca' : 'Marcar para exportar';
  }

  // ------------------------------------------------------------------ detalle: vista previa viva
  const P = { info: null, cache: new Map(), clipIdx: 0, dirIdx: 0, t0: 0, lastFrame: -1, lastMs: 0, dirty: false, need: false, schemaId: null, ctl: {} };
  const stage = $('catStage'), sctx = stage.getContext('2d', { willReadFrequently: true });
  const tmp = document.createElement('canvas'), tctx = tmp.getContext('2d');
  const ctx = { prefix: 'k', controls: P.ctl, apply(id, v, final) { S.overrides[id] = v; markDirty(); } };
  function markDirty() { P.dirty = true; P.need = true; }

  function select(id) {
    S.selected = id; C.selected = id; S.seed = null; S.overrides = {}; S.varPage = 0;
    for (const b of $('catGrid').querySelectorAll('.thumb')) b.setAttribute('aria-current', String(b.parentElement.dataset.id === id));
    $('catNone').hidden = true; $('catDetail').hidden = false;
    const e = C.byId.get(id);
    $('catTitle').textContent = e.label_es;
    const catNode = findCat(C.categories, e.category);
    $('catMeta').textContent = `${id} · receta ${e.recipe} · ${catNode ? catNode.label_es : e.category}`;
    buildParams(id);
    $('catSeed').value = '';
    updateMarked(); markDirty(); renderVariants();
    P.animT0 = performance.now(); C.emit();
  }
  function closeDetail() {
    S.selected = null; C.selected = null; $('catDetail').hidden = true; $('catNone').hidden = false;
  }
  function buildParams(id) {
    const host = $('catParams'); host.textContent = '';
    for (const k in P.ctl) delete P.ctl[k];
    const schema = JSON.parse(E.catSchema(id) || '[]'); P.schema = schema;
    const groups = new Map();
    for (const p of schema) { if (!groups.has(p.group)) groups.set(p.group, []); groups.get(p.group).push(p); }
    const nice = PX.nice;
    for (const [g, ps] of groups) {
      const body = el('div', { class: 'body' });
      for (const p of ps) body.append(makeControl(p, ctx));
      host.append(el('details', { class: 'grp', open: true }, el('summary', { text: nice(g || 'general') }), body));
    }
  }
  function syncParams(values) {
    for (const p of P.schema) { const c = P.ctl[p.id]; if (c && p.id in values) c.set(values[p.id]); }
  }

  function rebuild() {
    const t0 = performance.now();
    P.dirty = false;
    const id = S.selected; if (!id) return;
    const ov = JSON.stringify(S.overrides), hasSeed = S.seed != null ? 1 : 0;
    const opts = { preset: 'paradice', dirs: 8, size: S.size, view: 'rpg34' };
    if (E.catOpen(SLOT_VIEW, id, ov, hasSeed, S.seed || 0, S.size, JSON.stringify(opts)) !== 0) {
      $('catReadout').textContent = 'Error del motor: ' + E.error(); P.info = null; return;
    }
    P.info = JSON.parse(E.info(SLOT_VIEW)); P.cache = new Map();
    try { syncParams(JSON.parse(E.catParams(id, ov, hasSeed, S.seed || 0))); } catch (e) { /* valores no disponibles */ }
    let ci = P.info.clips.findIndex((c) => c.name === S.anim);
    if (ci < 0) ci = Math.max(0, P.info.clips.findIndex((c) => c.name === 'idle'));
    P.clipIdx = ci; S.anim = P.info.clips[ci].name;
    const di = P.info.dirs.findIndex((d) => d.name === S.dir);
    P.dirIdx = di < 0 ? 0 : di;
    fillAnim(); buildCompass();
    for (let f = 0; f < P.info.clips[ci].frames; f++) frameImage(ci, P.dirIdx, f);
    P.lastMs = performance.now() - t0; P.lastFrame = -1; P.t0 = performance.now(); P.need = true; P.count = (P.count || 0) + 1;
  }
  function frameImage(clip, dir, f) {
    const key = clip + '|' + dir + '|' + f;
    let im = P.cache.get(key); if (im) return im;
    const ptr = E.frame(SLOT_VIEW, clip, f, dir); if (!ptr) return null;
    im = new ImageData(new Uint8ClampedArray(E.copy(ptr, P.info.w * P.info.h * 4).buffer), P.info.w, P.info.h);
    P.cache.set(key, im); return im;
  }
  function fillAnim() {
    const sel = $('catAnim'), sig = P.info.clips.map((c) => c.name).join();
    if (sel.dataset.sig !== sig) {
      sel.textContent = '';
      for (const c of P.info.clips) sel.append(el('option', { value: c.name, text: clipLabel(c.name) }));
      sel.dataset.sig = sig;
    }
    sel.value = P.info.clips[P.clipIdx].name; sel.disabled = P.info.clips.length < 2;
  }
  let compassSig = '';
  function buildCompass() {
    const host = $('catCompass'), sig = P.info.dirs.map((d) => d.name).join();
    if (sig !== compassSig || !host.childElementCount) {
      compassSig = sig; host.textContent = '';
      for (const row of PX.COMPASS) for (const name of row) {
        if (name == null) { host.append(el('span', { class: 'cgap', 'aria-hidden': 'true' })); continue; }
        const b = el('button', { type: 'button', 'aria-pressed': 'false', title: PX.DIR_ES[name], 'aria-label': PX.DIR_ES[name], 'data-dir': name, text: PX.DIR_ARROW[name] });
        if (P.info.dirs.findIndex((d) => d.name === name) < 0) b.disabled = true;
        b.addEventListener('click', () => { S.dir = name; markDirty(); });
        host.append(b);
      }
    }
    for (const b of host.querySelectorAll('[data-dir]')) b.setAttribute('aria-pressed', String(b.dataset.dir === P.info.dirs[P.dirIdx].name));
  }
  function draw(now) {
    const clip = P.info.clips[P.clipIdx];
    const f = S.pause ? Math.max(0, P.lastFrame) : Math.floor(((now - P.t0) / 1000) * clip.fps) % Math.max(1, clip.frames);
    if (!P.need && f === P.lastFrame) return;
    P.need = false; P.lastFrame = f;
    const w = P.info.w, h = P.info.h;
    stage.width = w; stage.height = h;
    sctx.drawImage(PX.bgCanvas(w, h, w, S.bg ? 'grass' : 'checker'), 0, 0);
    const im = frameImage(P.clipIdx, P.dirIdx, f);
    if (im) { tmp.width = w; tmp.height = h; tctx.putImageData(im, 0, 0); sctx.drawImage(tmp, 0, 0); }
    const avail = Math.max(64, Math.min(300, $('catDetail').clientWidth - 24));
    const z = Math.max(1, Math.floor(avail / w));
    stage.style.width = w * z + 'px'; stage.style.height = h * z + 'px';
    const dn = (PX.DIR_ES[P.info.dirs[P.dirIdx].name] || '').toLowerCase();
    $('catReadout').textContent = `${clipLabel(clip.name)} · fotograma ${f + 1}/${clip.frames} · ${clip.fps} fps · ${dn} · ${w}px · ${P.lastMs.toFixed(1)} ms`;
  }
  function loop(now) {
    if (PX.activeView === 'cat' && S.selected) {
      if (P.dirty) rebuild();
      if (P.info) draw(now);
    }
    requestAnimationFrame(loop);
  }

  // ------------------------------------------------------------------ variantes por semilla
  function renderVariants() {
    const ul = $('catVariants'); ul.textContent = '';
    if (!S.selected) return;
    const base = S.varPage * 12;
    for (let i = 1; i <= 12; i++) {
      const seed = base + i;
      const li = el('li');
      const b = el('button', { type: 'button', class: 'vthumb', title: 'Variante con semilla ' + seed, 'aria-label': 'Variante con semilla ' + seed, 'aria-pressed': String(S.seed === seed && !Object.keys(S.overrides).length) });
      const c = el('canvas', { 'aria-hidden': 'true' });
      const im = renderThumb(S.selected, S.size, seed);
      if (im) {
        c.width = im.width; c.height = im.height; c.getContext('2d').putImageData(im, 0, 0);
        const z = Math.max(1, Math.floor(72 / im.width)); c.style.width = im.width * z + 'px'; c.style.height = im.height * z + 'px';
      }
      b.append(c, el('span', { class: 'tl', text: '#' + seed }));
      b.addEventListener('click', () => { setSeed(seed); });
      li.append(b); ul.append(li);
    }
    $('btnVarPrev').disabled = S.varPage === 0;
  }
  function setSeed(seed) {
    S.seed = seed; S.overrides = {}; $('catSeed').value = seed == null ? '' : seed;
    markDirty();
    for (const b of $('catVariants').querySelectorAll('.vthumb')) b.setAttribute('aria-pressed', String(b.title === 'Variante con semilla ' + seed));
    P.animT0 = performance.now();
  }

  // ------------------------------------------------------------------ eventos y arranque
  function init() {
    radioGroup($('catSize'), 'csize', [16, 32, 64].map((v) => ({ value: v, label: v + ' px' })), S.size, (v) => {
      S.size = Number(v); B.settings.set('catSize', S.size);
      renderGrid(); if (S.selected) { renderVariants(); markDirty(); }
    });
    let tq = 0;
    $('catSearch').addEventListener('input', (e) => { clearTimeout(tq); tq = setTimeout(() => { S.query = e.target.value; applyFilter(); }, 120); });
    $('catGrid').addEventListener('keydown', onGridKey);
    $('btnCatMarkAll').addEventListener('click', () => { for (const e of visible) C.marked.add(e.id); updateMarked(); C.emit(); });
    $('btnCatMarkNone').addEventListener('click', () => { C.marked.clear(); updateMarked(); C.emit(); });
    $('btnCatMark').addEventListener('click', () => { const id = S.selected; if (!id) return; if (C.marked.has(id)) C.marked.delete(id); else C.marked.add(id); updateMarked(); C.emit(); });
    $('btnCatToExport').addEventListener('click', () => { PX.showView('export'); const r = document.querySelector('input[name=xwhat][value=current]'); if (r) { r.checked = true; r.dispatchEvent(new Event('change', { bubbles: true })); } });
    $('catAnim').addEventListener('change', (e) => { S.anim = e.target.value; markDirty(); });
    $('catPause').addEventListener('change', (e) => { S.pause = e.target.checked; P.need = true; });
    $('catBg').addEventListener('change', (e) => { S.bg = e.target.checked; P.need = true; });
    const seedIn = $('catSeed');
    const fromInput = () => { if (seedIn.value === '') { setSeed(null); return; } setSeed(Math.max(0, Math.min(4294967295, Math.floor(Number(seedIn.value) || 0)))); };
    seedIn.addEventListener('change', fromInput);
    seedIn.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); fromInput(); } });
    $('btnCatRandom').addEventListener('click', () => { const a = new Uint32Array(1); crypto.getRandomValues(a); setSeed(a[0]); });
    $('btnCatReset').addEventListener('click', () => {
      S.seed = null; S.overrides = {}; seedIn.value = ''; for (const k in P.ctl) { const p = P.schema.find((x) => x.id === k); if (p) P.ctl[k].set(p.default); }
      markDirty();
    });
    $('btnVarNext').addEventListener('click', () => { S.varPage++; renderVariants(); });
    $('btnVarPrev').addEventListener('click', () => { S.varPage = Math.max(0, S.varPage - 1); renderVariants(); });
    window.addEventListener('keydown', (e) => {
      if (PX.activeView !== 'cat' || e.key !== '/' || e.ctrlKey || e.metaKey || e.altKey) return;
      const tg = e.target.tagName; if (tg === 'INPUT' || tg === 'TEXTAREA' || tg === 'SELECT') return;
      e.preventDefault(); $('catSearch').focus();
    });
    if (DESK) {
      $('btnCatFolder').addEventListener('click', async () => {
        try {
          const r = await B.call('pick_folder', 'Carpeta del catálogo (contiene recipes y entries)', B.settings.get('catalogDir', '') || C.dir || '');
          if (!r.path) return;
          B.settings.set('catalogDir', r.path); await loadCatalog(); toast('Catálogo cargado: ' + C.entries.length + ' entradas');
        } catch (e) { toast(e.message, true); }
      });
      $('btnCatReload').addEventListener('click', async () => { await loadCatalog(); toast('Catálogo recargado: ' + C.entries.length + ' entradas'); });
    }
    window.addEventListener('px:view', (e) => { if (e.detail === 'cat') { P.need = true; P.t0 = performance.now(); } });
    if (window.ResizeObserver) new ResizeObserver(() => { P.need = true; }).observe($('catDetail'));
    requestAnimationFrame(loop);
  }
  init();
  await loadCatalog();
  C.select = select; C.state = S; C.P = P; C.setSeed = setSeed;
  window.__catalog = C;
});
