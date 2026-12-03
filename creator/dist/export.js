// © 2026 Byleem Codex.
// Pestaña Exportar (por lotes). Escritorio: la app nativa genera en hilos hojas PNG + JSON + .tres directamente en la
// carpeta elegida (dentro del proyecto de Godot). Navegador: mismo resultado empaquetado en un único .zip descargable
// (se renderiza con el motor WASM). Ambos escriben el mismo árbol de carpetas y el mismo index.json.
'use strict';
window.PXModules.push(async function exportModule(PX) {
  const { $, el, toast, radioGroup, E, DESK } = PX;
  const B = window.PXBridge, C = window.PXCatalog;
  const SIZES = [16, 32, 64];
  const X = Object.assign({ what: 'current', cat: '', sizes: [32], dirs: 8, view: 'rpg34', variants: 0, icon: false, res: 'res://sprites/generado/', outDir: '' }, B.settings.get('export', {}));
  X.sizes = (X.sizes || []).filter((s) => SIZES.includes(s));
  const run = { active: false, lastOut: '' };
  const save = () => B.settings.set('export', X);

  // nombres de carpeta/archivo seguros (iguales a los de la app nativa)
  const safeSeg = (s) => String(s).replace(/[^A-Za-z0-9_.-]+/g, '_').replace(/^\.+/, '_') || '_';
  const safeCat = (c) => String(c || 'sin_categoria').split('/').filter(Boolean).map(safeSeg).join('/') || 'sin_categoria';
  function normRes(p) {
    let r = String(p || '').trim().replace(/\\/g, '/');
    if (!r.startsWith('res://')) r = 'res://' + r.replace(/^\/+/, '');
    if (!r.endsWith('/')) r += '/';
    return r;
  }
  const inCat = (cat, root) => !root || cat === root || cat.startsWith(root + '/');

  // ------------------------------------------------------------------ qué exportar
  function resolveItems() {
    const all = C.entries || [];
    if (X.what === 'current') { const c = C.current(); return c ? [c] : []; }
    if (X.what === 'marked') return all.filter((e) => C.marked.has(e.id)).map((e) => ({ id: e.id }));
    if (X.what === 'category') return all.filter((e) => X.cat && inCat(e.category, X.cat)).map((e) => ({ id: e.id }));
    return all.map((e) => ({ id: e.id }));
  }
  let catSig = '';
  function fillCats() {
    const sel = $('xCat');
    const sig = JSON.stringify(C.categories || []);
    if (sig === catSig) return;
    catSig = sig; sel.textContent = '';
    const walk = (list, d) => { for (const n of list) { sel.append(el('option', { value: n.path, text: '  '.repeat(d) + n.label_es + ' (' + n.count + ')' })); walk(n.children || [], d + 1); } };
    walk(C.categories || [], 0);
    if (!X.cat || ![...sel.options].some((o) => o.value === X.cat)) X.cat = sel.options.length ? sel.options[0].value : '';
    sel.value = X.cat;
  }
  function refresh() {
    const n = (C.entries || []).length;
    const cur = C.current();
    $('xCurrent').textContent = cur ? '· ' + ((C.byId.get(cur.id) || {}).label_es || cur.id) + (cur.seed != null ? ' (semilla ' + cur.seed + ')' : '') : '· ninguna abierta en la pestaña Catálogo';
    $('xMarked').textContent = '· ' + C.marked.size + ' marcadas';
    $('xAll').textContent = '· ' + n + ' entradas';
    const items = resolveItems();
    const nv = 1 + X.variants, jobs = items.length * X.sizes.length * nv;
    const filesPer = 3 + (X.icon ? 1 : 0);
    $('xSummary').textContent = items.length
      ? `${items.length} ${items.length === 1 ? 'entrada' : 'entradas'} × ${X.sizes.length} ${X.sizes.length === 1 ? 'tamaño' : 'tamaños'} × ${nv} ${nv === 1 ? 'versión' : 'versiones'} = ${jobs} ${jobs === 1 ? 'objeto' : 'objetos'} (${jobs * filesPer + 1} archivos con index.json).`
      : 'No hay nada que exportar con esta selección.';
    const ready = items.length > 0 && X.sizes.length > 0 && !run.active && (!DESK || !!X.outDir);
    $('btnXRun').disabled = !ready;
    $('btnXRun').textContent = DESK ? 'Exportar' : 'Exportar .zip';
  }

  // ------------------------------------------------------------------ ejecución
  function request(items) {
    return { outDir: X.outDir, catalogDir: C.dir || '', items, sizes: X.sizes.slice().sort((a, b) => a - b), dirs: X.dirs, view: X.view, variants: X.variants, resPrefix: normRes(X.res), icon: !!X.icon };
  }
  function setRunning(on) {
    run.active = on;
    $('btnXCancel').hidden = !on; $('xProgressWrap').hidden = !on && $('xProgress').value === 0;
    $('btnXRun').disabled = on;
    $('btnXCancel').disabled = false;
    if (!on) refresh();
  }
  function showProgress(done, total, text) {
    $('xProgressWrap').hidden = false;
    $('xProgress').max = Math.max(1, total); $('xProgress').value = done;
    $('xProgressText').textContent = text;
  }
  function showResult(r) {
    setRunning(false);
    const secs = (r.seconds || 0).toFixed(1).replace('.', ',');
    const errs = r.errors || [];
    $('xResult').textContent = r.canceled
      ? `Cancelado: ${r.count} objetos (${r.files} archivos) escritos antes de parar, en ${secs} s.`
      : `Listo: ${r.count} objetos (${r.files} archivos) en ${secs} s${r.outDir ? ' → ' + r.outDir : ''}.` + (errs.length ? ` ${errs.length} con errores.` : '');
    $('xResult').classList.toggle('bad', !!errs.length);
    const ul = $('xErrors'); ul.textContent = ''; ul.hidden = !errs.length;
    for (const e of errs.slice(0, 50)) ul.append(el('li', { text: e }));
    showProgress(r.count, Math.max(r.count, 1), r.canceled ? 'Cancelado' : 'Completado');
    run.lastOut = r.outDir || '';
    $('btnXOpen').hidden = !(DESK && run.lastOut);
    PX.exportDone = r;
    window.dispatchEvent(new CustomEvent('px:exportdone', { detail: r }));
  }

  async function runDesktop(items) {
    setRunning(true);
    $('xResult').textContent = ''; $('xErrors').hidden = true;
    showProgress(0, 1, 'Preparando…');
    try {
      const r = await B.call('export_start', request(items));
      showProgress(0, r.total, `0 de ${r.total}`);
    } catch (e) { setRunning(false); toast(e.message, true); $('xResult').textContent = e.message; $('xResult').classList.add('bad'); }
  }
  B.on((evt) => {
    if (evt.type === 'export_progress') showProgress(evt.done, evt.total, `${evt.done} de ${evt.total} · ${evt.current || ''}`);
    else if (evt.type === 'export_done') showResult(evt);
  });

  // --- navegador: .zip con el mismo árbol ---
  let cancelWeb = false;
  async function runWeb(items) {
    setRunning(true); cancelWeb = false;
    $('xResult').textContent = ''; $('xErrors').hidden = true;
    const req = request(items), t0 = performance.now(), files = [], index = [], errors = [];
    const total = items.length * req.sizes.length * (1 + req.variants);
    let done = 0;
    const res = req.resPrefix;
    for (const it of items) {
      const e = C.byId.get(it.id); if (!e) continue;
      for (let v = 0; v <= req.variants && !cancelWeb; v++) {
        for (const size of req.sizes) {
          if (cancelWeb) break;
          const name = safeSeg(it.id) + (v ? '_v' + v : '');
          const dir = `${size}px/${safeCat(e.category)}/${name}`;
          const seed = v ? v : (it.seed != null ? it.seed : null);
          const ov = v ? '{}' : JSON.stringify(it.overrides || {});
          showProgress(done, total, `${done} de ${total} · ${name} (${size} px)`);
          await new Promise((r) => setTimeout(r, 0)); // dejar respirar a la interfaz
          try {
            const opts = { preset: 'paradice', dirs: req.dirs, size, view: req.view };
            if (E.catOpen(1, it.id, ov, seed != null ? 1 : 0, seed || 0, size, JSON.stringify(opts)) !== 0) throw new Error(E.error());
            if (E.sheetPng(1, -1) !== 0) throw new Error(E.error());
            const sheet = E.outBytes();
            if (E.metadata(1, name) !== 0) throw new Error(E.error());
            const meta = E.outBytes();
            if (E.tres(1, name, `${res}${dir}/`) !== 0) throw new Error(E.error());
            const tres = E.outBytes();
            files.push({ name: `${dir}/${name}_sheet.png`, data: sheet }, { name: `${dir}/${name}.json`, data: meta }, { name: `${dir}/${name}.tres`, data: tres });
            const rec = { id: name, entry: it.id, label_es: e.label_es, category: e.category, seed, size, dirs: req.dirs, dir, sheet: `${dir}/${name}_sheet.png`, json: `${dir}/${name}.json`, tres: `${dir}/${name}.tres`, res_tres: `${res}${dir}/${name}.tres`, res_sheet: `${res}${dir}/${name}_sheet.png` };
            if (req.icon) {
              if (E.catOpen(1, it.id, ov, seed != null ? 1 : 0, seed || 0, size, JSON.stringify({ preset: 'icon', size })) !== 0) throw new Error(E.error());
              const info = JSON.parse(E.info(1)); let ci = info.clips.findIndex((c) => c.name === 'idle'); if (ci < 0) ci = 0;
              const ptr = E.frame(1, ci, 0, 0); if (!ptr) throw new Error(E.error());
              const n = info.w * info.h * 4, p2 = E.M._malloc(n); E.M.HEAPU8.set(E.copy(ptr, n), p2);
              const rc = E.encodePng(p2, info.w, info.h); E.M._free(p2); if (rc !== 0) throw new Error(E.error());
              files.push({ name: `${dir}/${name}_icon.png`, data: E.outBytes() }); rec.icon = `${dir}/${name}_icon.png`;
            }
            index.push(rec);
          } catch (err) { errors.push(`${name} (${size} px): ${err.message || err}`); }
          done++;
        }
      }
    }
    const canceled = cancelWeb;
    if (files.length) {
      const doc = { generator: 'Pixmotor Studio', version: E.version(), res_prefix: res, sizes: req.sizes, dirs: req.dirs, view: req.view, variants: req.variants, count: index.length, items: index };
      files.push({ name: 'index.json', data: new TextEncoder().encode(JSON.stringify(doc, null, 1) + '\n') });
      if (!canceled) await PX.download(PX.makeZip(files), 'pixmotor-exportacion.zip');
    }
    showResult({ count: index.length, files: files.length, seconds: (performance.now() - t0) / 1000, errors, canceled, outDir: '' });
  }

  async function start() {
    const items = resolveItems();
    if (!items.length || !X.sizes.length || run.active) return;
    if (DESK && !X.outDir) { toast('Elige primero la carpeta de salida.', true); return; }
    X.res = normRes(X.res); $('xRes').value = X.res; save();
    if (DESK) await runDesktop(items); else await runWeb(items);
  }

  // ------------------------------------------------------------------ interfaz
  function init() {
    $('xRes').value = X.res;
    for (const r of document.querySelectorAll('input[name=xwhat]')) {
      r.checked = r.value === X.what;
      r.addEventListener('change', () => { if (r.checked) { X.what = r.value; save(); refresh(); } });
    }
    $('xCat').addEventListener('change', (e) => { X.cat = e.target.value; const r = document.querySelector('input[name=xwhat][value=category]'); r.checked = true; X.what = 'category'; save(); refresh(); });
    const sz = $('xSizes');
    for (const s of SIZES) {
      const id = 'xs' + s, cb = el('input', { type: 'checkbox', id, value: s });
      cb.checked = X.sizes.includes(s);
      cb.addEventListener('change', () => { X.sizes = SIZES.filter((v) => document.getElementById('xs' + v).checked); save(); refresh(); });
      sz.append(el('label', { for: id }, cb, s + ' px'));
    }
    radioGroup($('xDirs'), 'xdirs', [{ value: 8, label: '8 (Paradice)' }, { value: 4, label: '4' }, { value: 1, label: '1' }], X.dirs, (v) => { X.dirs = Number(v); save(); refresh(); });
    radioGroup($('xView'), 'xview', PX.VIEWS.map(([v, l]) => ({ value: v, label: l })), X.view, (v) => { X.view = v; save(); });
    $('xVariants').value = X.variants;
    $('xVariants').addEventListener('input', () => { const n = Math.max(0, Math.min(64, Math.floor(Number($('xVariants').value) || 0))); X.variants = n; save(); refresh(); });
    $('xIcon').checked = X.icon;
    $('xIcon').addEventListener('change', (e) => { X.icon = e.target.checked; save(); refresh(); });
    $('xRes').addEventListener('change', (e) => { X.res = normRes(e.target.value); e.target.value = X.res; save(); });
    $('btnXRun').addEventListener('click', start);
    $('btnXCancel').addEventListener('click', () => {
      if (DESK) B.call('export_cancel').catch(() => {}); else cancelWeb = true;
      $('btnXCancel').disabled = true;
    });
    if (DESK) {
      $('xOutDir').value = X.outDir;
      $('btnXPick').addEventListener('click', async () => {
        try {
          const r = await B.call('pick_folder', 'Carpeta de salida (dentro del proyecto de Godot)', X.outDir || '');
          if (!r.path) return;
          X.outDir = r.path; $('xOutDir').value = r.path;
          try { // si la carpeta está dentro de un proyecto de Godot, proponer el prefijo res://
            const g = await B.call('godot_hint', r.path);
            if (g.res) { X.res = g.res; $('xRes').value = g.res; toast('Proyecto de Godot detectado: ' + g.project); }
          } catch (e) { /* sin pista */ }
          save(); refresh();
        } catch (e) { toast(e.message, true); }
      });
      $('btnXOpen').addEventListener('click', () => B.call('open_folder', run.lastOut || X.outDir).catch((e) => toast(e.message, true)));
    }
    C.onChange(() => { fillCats(); refresh(); });
    window.addEventListener('px:view', (e) => { if (e.detail === 'export') { fillCats(); refresh(); } });
    fillCats(); refresh();
  }
  init();
  PX.exportApi = { X, start, resolveItems, request, run };
});
