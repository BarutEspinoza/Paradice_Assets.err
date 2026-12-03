// © 2026 Byleem Codex.
// Pixmotor Studio: pestañas principales (Personajes · Catálogo · Exportar · Tiles), gancho para la pestaña Tiles y
// autoprueba de la app de escritorio (`--selftest`).
'use strict';
window.PXModules.push(async function studioModule(PX) {
  const { $, DESK } = PX;
  const B = window.PXBridge;
  const VIEWS = [['chars', 'mtChars', 'view-chars'], ['cat', 'mtCat', 'view-cat'], ['export', 'mtExport', 'view-export'], ['tiles', 'mtTiles', 'view-tiles']];
  const tilesHost = $('tilesHost');
  let tilesMount = null, tilesMounted = false;

  PX.showView = function showView(name, focus) {
    const i = VIEWS.findIndex((v) => v[0] === name); if (i < 0) return;
    for (const [n, t, p] of VIEWS) {
      const on = n === name;
      $(t).setAttribute('aria-selected', String(on)); $(t).tabIndex = on ? 0 : -1; $(p).hidden = !on;
    }
    PX.activeView = name;
    if (name === 'chars') PX.markCharsDirty();
    if (name === 'tiles' && tilesMount && !tilesMounted) { tilesMounted = true; tilesHost.textContent = ''; tilesHost.classList.remove('empty', 'big'); tilesMount(tilesHost); }
    window.dispatchEvent(new CustomEvent('px:view', { detail: name }));
    if (focus) $(VIEWS[i][1]).focus();
  };
  // Gancho para el futuro motor de tiles: `PX.registerTiles(host => { ...montar la interfaz... })`.
  PX.registerTiles = (fn) => { tilesMount = fn; if (PX.activeView === 'tiles') PX.showView('tiles'); };

  VIEWS.forEach(([n, t], i) => {
    $(t).addEventListener('click', () => PX.showView(n));
    $(t).addEventListener('keydown', (e) => {
      let j = -1;
      if (e.key === 'ArrowRight') j = (i + 1) % VIEWS.length; else if (e.key === 'ArrowLeft') j = (i + VIEWS.length - 1) % VIEWS.length;
      else if (e.key === 'Home') j = 0; else if (e.key === 'End') j = VIEWS.length - 1;
      if (j >= 0) { e.preventDefault(); PX.showView(VIEWS[j][0], true); }
    });
  });
  window.addEventListener('keydown', (e) => { // Alt+1..4 cambia de módulo
    if (!e.altKey || e.ctrlKey || e.metaKey) return;
    const i = Number(e.key) - 1; if (i >= 0 && i < VIEWS.length) { e.preventDefault(); PX.showView(VIEWS[i][0], true); }
  });
  if (DESK) { const b = $('envBadge'); b.hidden = false; b.textContent = 'Escritorio · ' + B.info.platform; b.title = 'Pixmotor Studio ' + B.info.version; }

  if (DESK && B.info.startView) { // PIXMOTOR_START_VIEW / PIXMOTOR_START_ENTRY: abrir directamente una pestaña (capturas, diagnóstico)
    if (B.info.startEntry && window.PXCatalog && window.PXCatalog.byId.has(B.info.startEntry)) window.PXCatalog.select(B.info.startEntry);
    PX.showView(B.info.startView);
  }

  // ---------------------------------------------------------------- autoprueba (solo escritorio, `--selftest`)
  async function selftest() {
    const out = { ok: false, steps: [] };
    const step = (n, ok, extra) => { out.steps.push({ step: n, ok: !!ok, extra: extra || '' }); if (!ok) throw new Error('falló: ' + n + (extra ? ' (' + extra + ')' : '')); };
    try {
      const C = window.PXCatalog;
      step('interfaz', document.querySelectorAll('#mainTabs [role=tab]').length === 4 && !!$('tilesHost'));
      step('motor wasm', typeof PX.E.version() === 'string', PX.E.version());
      step('catálogo', C.ready && C.entries.length >= 3, C.entries.length + ' entradas');
      const im = C.renderThumb(C.entries[0].id, 32);
      let opaque = 0; if (im) for (let i = 3; i < im.data.length; i += 4) if (im.data[i] > 0) opaque++;
      step('miniatura', opaque > 20, opaque + ' px opacos');
      // personajes como archivos, ajustes y detección del proyecto de Godot (todo en una carpeta temporal)
      const ch = { id: 'autoprueba1', name: 'Prueba ñandú', archetype: 'humanoid', params: {}, seed: 5, ts: Date.now() };
      await B.call('chars_save', ch);
      step('personajes: guardar y listar', (await B.call('chars_list')).items.some((x) => x.id === 'autoprueba1' && x.name === 'Prueba ñandú'));
      await B.call('chars_delete', 'autoprueba1');
      step('personajes: borrar', !(await B.call('chars_list')).items.some((x) => x.id === 'autoprueba1'));
      await B.call('settings_set', { prueba: 7 });
      step('ajustes', ((await B.call('settings_get')).settings || {}).prueba === 7);
      const gh = await B.call('godot_hint', B.info.selftestProject);
      step('proyecto de Godot', gh.res === 'res://sprites/generado/', gh.res);
      const items = C.entries.slice(0, 3).map((e) => ({ id: e.id }));
      const done = new Promise((res) => B.on((ev) => { if (ev.type === 'export_done') res(ev); }));
      const t = setTimeout(() => { B.call('export_cancel').catch(() => {}); }, 100000);
      await B.call('export_start', { outDir: B.info.selftestDir, catalogDir: C.dir, items, sizes: [16, 32], dirs: 4, view: 'rpg34', variants: 0, resPrefix: 'res://sprites/generado/', icon: true });
      const r = await done; clearTimeout(t);
      out.export = r;
      step('exportación nativa', r.count === 6 && !(r.errors || []).length && !r.canceled, r.count + ' objetos, ' + r.files + ' archivos');
      out.ok = true;
    } catch (e) { out.error = e.message || String(e); }
    try { await B.call('selftest_done', out); } catch (e) { /* la app ya se cierra */ }
  }
  if (DESK && B.info.selftest) setTimeout(selftest, 300);
});
