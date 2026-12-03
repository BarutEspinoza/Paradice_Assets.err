// © 2026 Byleem Codex.
// Empaqueta catalog/ (categories.json + recipes/** + entries/**) en un único JS: `window.PX_CATALOG = {...}`.
// Mismo formato que produce la app de escritorio al leer una carpeta (ver desktop/src/catalog_bundle.cpp):
//   { format: 1, categories, recipes: [{source, category, data}], entries: [{source, category, data}] }
// `category` es la ruta de la carpeta dentro de recipes/ o entries/ (la categoría por defecto del archivo).
// Uso: node bundle_catalog.js <carpeta catalog> <salida.js>
'use strict';
const fs = require('fs'), path = require('path');

function walk(dir) {
  const out = [];
  if (!fs.existsSync(dir)) return out;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) out.push(...walk(p)); else if (e.isFile() && p.endsWith('.json')) out.push(p);
  }
  return out;
}
const byPath = (a, b) => { const x = a.split(path.sep), y = b.split(path.sep); for (let i = 0; i < Math.min(x.length, y.length); i++) { if (x[i] < y[i]) return -1; if (x[i] > y[i]) return 1; } return x.length - y.length; };

function bundle(base) {
  const out = { format: 1, categories: null, recipes: [], entries: [] };
  const cf = path.join(base, 'categories.json');
  if (fs.existsSync(cf)) out.categories = JSON.parse(fs.readFileSync(cf, 'utf8'));
  for (const sub of ['recipes', 'entries']) {
    const root = path.join(base, sub);
    for (const f of walk(root).sort(byPath)) {
      let cat = path.relative(root, path.dirname(f)).split(path.sep).join('/'); if (cat === '.') cat = '';
      out[sub].push({ source: path.relative(base, f).split(path.sep).join('/'), category: cat, data: JSON.parse(fs.readFileSync(f, 'utf8')) });
    }
  }
  return out;
}
module.exports = { bundle };
if (require.main === module) {
  const [src, dst] = process.argv.slice(2);
  if (!src || !dst) { console.error('uso: bundle_catalog.js <catalog> <salida.js>'); process.exit(2); }
  const b = bundle(path.resolve(src));
  fs.writeFileSync(dst, '// © 2026 Byleem Codex. Generado por creator/tools/bundle_catalog.js; no editar.\nwindow.PX_CATALOG = ' + JSON.stringify(b) + ';\n');
  console.log(`catálogo: ${b.recipes.length} archivos de recetas, ${b.entries.length} de entradas -> ${dst}`);
}
