// © 2026 Byleem Codex.
// Prueba de interfaz con Playwright: sirve dist/ en local, comprueba consola limpia, sliders, arquetipos,
// exportación .zip, guardado local y capturas (móvil 390x844 y escritorio 1440x900) en creator/screens/.
// También mide los ms por cambio de parámetro (todos los fotogramas del clip en la dirección actual).
'use strict';
const path = require('path'), fs = require('fs'), zlib = require('zlib');
const { chromium } = require('playwright');
const { serve } = require('./serve');
const ROOT = path.resolve(__dirname, '..');
const SHOTS = path.resolve(ROOT, '..', 'desktop', 'screens');   // capturas de las pestañas nuevas (1440x900, deviceScaleFactor 1)
let fails = 0;
const ok = (c, m) => { if (!c) { fails++; console.error('FALLO: ' + m); } else console.log('ok: ' + m); };

function zipEntries(buf) { // lee el directorio central de un zip
  let e = buf.length - 22; while (e >= 0 && buf.readUInt32LE(e) !== 0x06054b50) e--;
  const n = buf.readUInt16LE(e + 10); let p = buf.readUInt32LE(e + 16); const out = [];
  for (let i = 0; i < n; i++) {
    const nl = buf.readUInt16LE(p + 28), xl = buf.readUInt16LE(p + 30), cl = buf.readUInt16LE(p + 32), off = buf.readUInt32LE(p + 42);
    const size = buf.readUInt32LE(p + 24), crc = buf.readUInt32LE(p + 16), name = buf.toString('utf8', p + 46, p + 46 + nl);
    const lnl = buf.readUInt16LE(off + 26), lxl = buf.readUInt16LE(off + 28);
    out.push({ name, size, crc, data: buf.subarray(off + 30 + lnl + lxl, off + 30 + lnl + lxl + size) });
    p += 46 + nl + xl + cl;
  }
  return out;
}
const median = (a) => [...a].sort((x, y) => x - y)[Math.floor(a.length / 2)];

(async () => {
  const srv = await serve(path.join(ROOT, 'dist'));
  const origin = 'http://127.0.0.1:' + srv.address().port;
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1, acceptDownloads: true });
  const page = await ctx.newPage();
  const errors = [], external = [];
  page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('request', (r) => { if (!r.url().startsWith(origin) && !r.url().startsWith('data:') && !r.url().startsWith('blob:')) external.push(r.url()); });
  await page.goto(origin + '/');
  await page.waitForFunction(() => window.__creator && window.__creator.stats.count > 0);
  const hash = () => page.evaluate(() => { const c = document.getElementById('stage'); const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let h = 2166136261; for (let i = 0; i < d.length; i++) h = Math.imul(h ^ d[i], 16777619) >>> 0; return h; });
  const settle = () => page.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(r)))));

  // la interfaz sale del esquema
  const nSliders = await page.locator('#params input[type=range]').count();
  const nSchema = await page.evaluate(() => JSON.parse(window.__creator.engine.schema('humanoid')).filter((p) => p.type === 'float' || p.type === 'int').length);
  ok(nSliders === nSchema && nSliders > 8, `sliders generados (${nSliders}) = parámetros numéricos del esquema (${nSchema})`);

  // pausa -> mover un slider cambia los píxeles
  await page.locator('label.switch:has(#chkPause)').click();
  await settle();
  const h0 = await hash();
  await page.locator('#c-height').fill('1.2'); await settle();
  const h1 = await hash();
  ok(h0 !== h1, 'mover el slider de altura cambia los píxeles del canvas');
  await page.locator('#c-hand').fill('1.5'); await settle();
  ok((await hash()) !== h1, 'mover el slider de manos cambia los píxeles');

  // deshacer / rehacer por teclado
  await page.locator('#c-hand').focus();
  await page.keyboard.press('Control+z'); await settle();
  ok((await page.evaluate(() => window.__creator.state.params.hand)) === 1, 'Ctrl+Z deshace el cambio de manos');
  await page.keyboard.press('Control+Shift+z'); await settle();
  ok((await page.evaluate(() => window.__creator.state.params.hand)) === 1.5, 'Ctrl+Mayús+Z lo rehace');

  // restablecer un control
  await page.locator('.ctl:has(#c-height) .reset').click();
  ok((await page.evaluate(() => window.__creator.state.params.height)) === 1, 'el botón ↺ restablece el valor por defecto');

  // aleatorio muestra semilla
  await page.click('#btnRandom'); await settle();
  const seed = await page.inputValue('#seed');
  ok(/^\d+$/.test(seed), 'Aleatorio muestra la semilla: ' + seed);
  await page.click('#btnReset'); await settle();
  ok((await page.inputValue('#seed')) === '', 'Restablecer limpia la semilla');

  // cambiar de arquetipo
  const hh = await hash();
  await page.locator('#archetypes label:has-text("Cerdo")').click(); await settle();
  ok((await page.locator('#c-fat').count()) === 1 && (await page.locator('#c-height').count()) === 0, 'cambiar a Cerdo regenera los controles');
  ok((await hash()) !== hh, 'el canvas cambia al cambiar de arquetipo');
  for (const a of ['Perro', 'Gato', 'Árbol', 'Objeto', 'Silla']) { await page.locator(`#archetypes label:has-text("${a}")`).click(); await settle(); }
  ok((await page.locator('#c-back').count()) === 1, 'Silla muestra sus controles');
  await page.locator('#archetypes label:has-text("Personaje")').click(); await settle();

  // cuadrícula de 8 direcciones y giro
  await page.locator('label.switch:has(#chkGrid)').click(); await settle();
  ok(await page.locator('#gridCanvas').isVisible(), 'la cuadrícula de 8 direcciones se muestra');
  await page.locator('label.switch:has(#chkGrid)').click();
  await page.locator('label.switch:has(#chkPause)').click();
  await page.locator('#btnRotate').click(); await page.waitForTimeout(250);
  ok((await page.getAttribute('#btnRotate', 'aria-pressed')) === 'true', 'el giro automático se activa');
  await page.locator('#btnRotate').click();

  // guardado local
  await page.locator('#tabSave').click();
  await page.fill('#charName', 'Prueba');
  await page.click('#btnSaveLocal');
  ok((await page.locator('#savedList li').count()) === 1, 'Mis personajes: guardado local con miniatura');
  const [dj] = await Promise.all([page.waitForEvent('download'), page.click('#btnDownloadJson')]);
  const pj = JSON.parse(fs.readFileSync(await dj.path(), 'utf8'));
  ok(pj.archetype === 'humanoid' && typeof pj.params === 'object' && 'seed' in pj, 'JSON descargado con archetype/params/seed');

  // exportación .zip
  await page.locator('#tabExport').click();
  const [dz] = await Promise.all([page.waitForEvent('download'), page.click('#btnExportZip')]);
  const zbuf = fs.readFileSync(await dz.path());
  const ent = zipEntries(zbuf);
  ok(ent.length === 3, 'zip con 3 archivos: ' + ent.map((e) => e.name).join(', '));
  const sheet = ent.find((e) => e.name.endsWith('_sheet.png')), meta = ent.find((e) => e.name.endsWith('.json')), tres = ent.find((e) => e.name.endsWith('.tres'));
  ok(sheet && sheet.data.subarray(1, 4).toString() === 'PNG' && meta && JSON.parse(meta.data.toString()).directions.length === 8 && tres && tres.data.toString().startsWith('[gd_resource'), 'hoja PNG + metadatos de 8 direcciones + .tres válidos');
  ok(ent.every((e) => zlib.crc32(e.data) === e.crc), 'CRC-32 de cada archivo del zip correcto');
  const [dp] = await Promise.all([page.waitForEvent('download'), page.click('#btnExportPng')]);
  ok(fs.readFileSync(await dp.path()).subarray(1, 4).toString() === 'PNG', 'exportar fotograma PNG');

  // ----------------------- pestaña Catálogo (modo navegador)
  await page.keyboard.press('Alt+2');
  await page.waitForFunction(() => window.__catalog && window.__catalog.ready);
  const nEntries = await page.evaluate(() => window.__catalog.entries.length);
  ok(nEntries >= 40 && (await page.locator('#catGrid li').count()) === nEntries, `Catálogo: ${nEntries} entradas en la cuadrícula`);
  await page.waitForTimeout(400);
  const painted = await page.locator('#catGrid .tc canvas').count();
  ok(painted > 0 && painted < nEntries, `miniaturas perezosas: ${painted} de ${nEntries} dibujadas (solo las visibles)`);
  await page.locator('#catGrid').evaluate((g) => g.lastElementChild.scrollIntoView());
  await page.waitForFunction((n) => document.querySelectorAll('#catGrid .tc canvas').length > n, painted);
  ok(true, 'al desplazar se dibujan más miniaturas');
  const nTree = await page.evaluate(() => { let n = 1; const w = (l) => { for (const c of l) { n++; w(c.children || []); } }; w(window.__catalog.categories); return n; });
  ok((await page.locator('#catTree [role=treeitem]').count()) === nTree, 'árbol de categorías generado de categories.json (' + nTree + ' nodos)');
  await page.locator('#catTree [data-path="mobiliario"] > .tline').click();
  const nMob = await page.evaluate(() => window.__catalog.entries.filter((e) => e.category.startsWith('mobiliario')).length);
  ok((await page.locator('#catGrid li').count()) === nMob, `filtrar por categoría «Mobiliario»: ${nMob} entradas`);
  await page.locator('#catTree [data-path=""] > .tline').click();
  await page.fill('#catSearch', 'silla'); await page.waitForTimeout(300);
  const found = await page.locator('#catGrid .tl').allTextContents();
  ok(found.length > 0 && found.length < nEntries && found.some((t) => /silla/i.test(t)), 'búsqueda «silla»: ' + found.join(', '));
  await page.fill('#catSearch', ''); await page.waitForTimeout(300);
  ok((await page.locator('#catGrid li').count()) === nEntries, 'borrar la búsqueda restablece la lista');
  await page.fill('#catSearch', 'roble'); await page.waitForTimeout(300);
  await page.locator('#catGrid .thumb').first().click();
  await page.waitForFunction(() => window.__catalog.P.info && window.__catalog.state.selected);
  const selId = await page.evaluate(() => window.__catalog.state.selected);
  ok(await page.locator('#catDetail').isVisible() && /oak|roble/i.test(selId + ' ' + (await page.textContent('#catDetail'))), 'seleccionar una entrada abre el detalle: ' + selId);
  await page.fill('#catSearch', ''); await page.waitForTimeout(2800);
  await page.evaluate(() => window.__catalog.setSeed(7)); await page.waitForTimeout(500);
  fs.mkdirSync(SHOTS, { recursive: true });
  await page.screenshot({ path: path.join(SHOTS, 'web-catalogo-1440x900.png') });
  await page.evaluate(() => window.__catalog.setSeed(null)); await page.waitForTimeout(200);
  const schema = await page.evaluate(() => window.__catalog.P.schema);
  const nNum = schema.filter((p) => p.type === 'float' || p.type === 'int').length;
  ok((await page.locator('#catParams input[type=range]').count()) === nNum && nNum > 5, `sliders del detalle generados del esquema (${nNum})`);
  ok(schema.some((p) => p.group === 'desgaste') && (await page.locator('#catParams summary', { hasText: /desgaste/i }).count()) === 1, 'incluye el grupo «desgaste»');
  const hashCat = () => page.evaluate(() => { const c = document.getElementById('catStage'); const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let h = 2166136261; for (let i = 0; i < d.length; i++) h = Math.imul(h ^ d[i], 16777619) >>> 0; return h; });
  await page.locator('label.switch:has(#catPause)').click(); await settle();
  const c0 = await hashCat();
  const first = schema.find((p) => p.type === 'float');
  await page.locator('#catParams input[type=range]').first().fill(String(first.default === first.max ? first.min : first.max)); await settle();
  const c1 = await hashCat();
  ok(c0 !== c1, `mover el slider «${first.label_es}» cambia el sprite`);
  const ov = await page.evaluate(() => Object.keys(window.__catalog.state.overrides));
  ok(ov.length === 1 && ov[0] === first.id, 'el cambio manual se guarda como override de un solo parámetro');
  ok((await page.locator('#catAnim option').count()) >= 1, 'selector de animación con las animaciones de la entrada');
  await page.locator('#catCompass [data-dir=right]').click(); await settle();
  ok((await page.getAttribute('#catCompass [data-dir=right]', 'aria-pressed')) === 'true', 'brújula de 8 direcciones');
  ok((await page.locator('#catVariants button').count()) === 12, 'cuadrícula de 12 variantes');
  await page.locator('#catVariants button').nth(2).click(); await settle();
  ok((await page.inputValue('#catSeed')) === '3' && (await hashCat()) !== c1, 'elegir una variante fija la semilla 3 y cambia el sprite');
  await page.click('#btnCatRandom'); await settle();
  ok(/^\d+$/.test(await page.inputValue('#catSeed')), 'semilla aleatoria');
  await page.click('#btnVarNext');
  ok((await page.locator('#catVariants .tl').first().textContent()) === '#13', 'siguientes variantes (semillas 13-24)');
  await page.locator('#catSize label:has-text("16")').click(); await settle(); await settle();
  ok((await page.evaluate(() => document.getElementById('catStage').width)) === 16, 'tamaño 16 px');
  await page.locator('#catSize label:has-text("64")').click(); await settle(); await settle();
  ok((await page.evaluate(() => document.getElementById('catStage').width)) === 64, 'tamaño 64 px');
  await page.locator('#catSize label:has-text("32")').click(); await settle();
  await page.fill('#catSearch', '');
  await page.waitForTimeout(250);
  // marcar y exportar por lotes (en el navegador: .zip)
  await page.click('#btnCatMark');
  ok((await page.textContent('#catMarked')).startsWith('1 marcada'), 'marcar una entrada para exportar');
  await page.locator('#catGrid .mark').nth(1).check();
  await page.keyboard.press('Alt+3');
  await page.locator('input[name=xwhat][value=marked]').check();
  ok(/2 entradas/.test(await page.textContent('#xSummary')), 'Exportar: resumen de 2 entradas marcadas — ' + (await page.textContent('#xSummary')));
  await page.locator('#xSizes label:has-text("16")').click();
  await page.fill('#xVariants', '1');
  ok(/2 entradas × 2 tamaños × 2 versiones = 8 objetos/.test(await page.textContent('#xSummary')), 'el resumen cuenta tamaños y variantes');
  const [dbz] = await Promise.all([page.waitForEvent('download'), page.click('#btnXRun')]);
  const bent = zipEntries(fs.readFileSync(await dbz.path()));
  const bidx = JSON.parse(bent.find((e) => e.name === 'index.json').data.toString());
  ok(bidx.count === 8 && bent.filter((e) => e.name.endsWith('_sheet.png')).length === 8, 'lote en .zip: 8 hojas PNG + index.json');
  ok(bent.some((e) => /^16px\/.+\/.+_v1\/.+_v1\.tres$/.test(e.name)) && bent.every((e) => zlib.crc32(e.data) === e.crc), 'estructura <N>px/<categoría>/<id>/ y CRC correctos');
  const tres2 = bent.find((e) => e.name.endsWith('.tres')).data.toString();
  ok(tres2.includes('path="res://sprites/generado/') && bidx.items[0].res_tres.startsWith('res://sprites/generado/'), 'rutas res:// con el prefijo por defecto');
  await page.waitForSelector('#xResult:has-text("Listo")');
  ok(/8 objetos/.test(await page.textContent('#xResult')), 'resumen final de la exportación');
  // catálogo grande (~1000 entradas): carga rápida y miniaturas solo para lo visible
  await page.keyboard.press('Alt+2');
  const bigStats = await page.evaluate(async () => {
    const orig = window.PX_CATALOG, b = JSON.parse(JSON.stringify(orig)), base = b.entries.slice();
    const nBase = window.PXCatalog.entries.length, reps = Math.max(0, Math.ceil(1000 / Math.max(1, nBase)) - 1);
    for (let k = 1; k <= reps; k++) for (const f of base) {
      const copy = JSON.parse(JSON.stringify(f)); copy.source = 'k' + k + '/' + f.source;
      const arr = Array.isArray(copy.data) ? copy.data : [copy.data];
      for (const e of arr) e.id = e.id + '_k' + k;
      b.entries.push(copy);
    }
    window.PX_CATALOG = b;
    const t0 = performance.now(); await window.PXCatalog.reload();
    const t1 = performance.now();
    await new Promise((r) => setTimeout(r, 500));
    const res = { n: window.PXCatalog.entries.length, ms: t1 - t0, cells: document.querySelectorAll('#catGrid li').length, painted: document.querySelectorAll('#catGrid .tc canvas').length };
    window.PX_CATALOG = orig; await window.PXCatalog.reload();
    return res;
  });
  console.log(`CATÁLOGO GRANDE: ${bigStats.n} entradas cargadas en ${bigStats.ms.toFixed(0)} ms, ${bigStats.painted} miniaturas dibujadas de ${bigStats.cells}`);
  ok(bigStats.n >= 1000 && bigStats.painted < 200 && bigStats.painted > 0 && bigStats.ms < 4000, 'catálogo de ~1000 entradas: carga y miniaturas perezosas');
  await page.keyboard.press('Alt+3'); await page.waitForTimeout(200);
  await page.screenshot({ path: path.join(SHOTS, 'web-exportar-1440x900.png') });
  await page.keyboard.press('Alt+4'); await page.waitForTimeout(200);
  await page.screenshot({ path: path.join(SHOTS, 'web-tiles-1440x900.png') });
  ok((await page.textContent('#tilesHost')).includes('Próximamente'), 'pestaña Tiles: estado vacío «Próximamente»');
  await page.keyboard.press('Alt+1');
  ok(await page.locator('#view-chars').isVisible(), 'Alt+1 vuelve a Personajes');

  // recarga: no hay peticiones externas ni errores de consola
  ok(external.length === 0, 'sin peticiones externas' + (external.length ? ': ' + external.join(' ') : ''));
  ok(errors.length === 0, 'consola sin errores/avisos' + (errors.length ? ': ' + errors.join(' | ') : ''));

  // ----------------------- medición: ms por cambio de parámetro
  await page.locator('#tabEdit').click();
  const bench = {};
  for (const size of [32, 64]) {
    const r = await page.evaluate(async (size) => {
      const C = window.__creator; C.prefs.size = size; C.prefs.anim = 'walk'; C.prefs.dir = 'down'; C.markDirty();
      const raf = () => new Promise((r) => requestAnimationFrame(() => r()));
      await raf(); await raf();
      const times = [];
      for (let i = 0; i < 60; i++) {
        const before = C.stats.count;
        C.setParam('build', 0.7 + (i % 30) * 0.025); C.setParam('hand', 0.7 + (i % 20) * 0.045);
        await raf(); await raf();
        if (C.stats.count > before) times.push(C.stats.lastMs);
      }
      return { times, frames: C.stats.frames, clip: C.stats.clip, w: C.info.w };
    }, size);
    bench[size] = r;
    const t = r.times;
    console.log(`BENCH ${size}px (${r.clip}, ${r.frames} fotogramas, 1 dirección): mediana ${median(t).toFixed(2)} ms, p95 ${[...t].sort((a, b) => a - b)[Math.floor(t.length * 0.95)].toFixed(2)} ms, máx ${Math.max(...t).toFixed(2)} ms (n=${t.length})`);
    ok(r.w === size && t.length > 20, `medición a ${size}px`);
  }
  await page.evaluate(() => { const C = window.__creator; C.prefs.size = 32; C.prefs.anim = 'idle'; C.markDirty(); });

  // ----------------------- capturas
  fs.mkdirSync(path.join(ROOT, 'screens'), { recursive: true });
  await page.evaluate(() => { window.__creator.rollSeed(20260); });
  await page.waitForTimeout(400);
  await page.screenshot({ path: path.join(ROOT, 'screens', 'escritorio-1440x900.png') });
  const mob = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 });
  const mp = await mob.newPage();
  const merrors = []; mp.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') merrors.push(m.text()); }); mp.on('pageerror', (e) => merrors.push(e.message));
  await mp.goto(origin + '/'); await mp.waitForFunction(() => window.__creator && window.__creator.stats.count > 0);
  await mp.evaluate(() => window.__creator.rollSeed(20260)); await mp.waitForTimeout(400);
  await mp.screenshot({ path: path.join(ROOT, 'screens', 'movil-390x844.png') });
  const overflow = await mp.evaluate(() => document.documentElement.scrollWidth > window.innerWidth);
  ok(!overflow, 'móvil sin desbordamiento horizontal');
  ok(merrors.length === 0, 'móvil sin errores de consola');
  await mp.locator('details.viewopts > summary').click(); await mp.waitForTimeout(200);
  await mp.screenshot({ path: path.join(ROOT, 'screens', 'movil-vista-390x844.png') });
  // movimiento reducido: el giro no se activa solo
  const rm = await browser.newContext({ viewport: { width: 1000, height: 700 }, reducedMotion: 'reduce' });
  const rp = await rm.newPage(); await rp.goto(origin + '/'); await rp.waitForFunction(() => window.__creator && window.__creator.stats.count > 0);
  ok(!(await rp.evaluate(() => window.__creator.live.rotate)), 'con prefers-reduced-motion el giro está desactivado');

  await browser.close(); srv.close();
  console.log(fails ? `${fails} FALLOS` : 'TODO OK');
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
