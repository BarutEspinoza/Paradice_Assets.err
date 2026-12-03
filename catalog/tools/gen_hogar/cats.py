import json, os
ROOT = '/home/user/paradice_assets.err/catalog'
os.makedirs(ROOT + '/_proposals', exist_ok=True)
def w(area, obj): json.dump(obj, open(f'{ROOT}/_proposals/categories_{area}.json', 'w'), ensure_ascii=False, indent=1)
w('iluminacion', [{"id": "iluminacion", "label_es": "Iluminación", "children": [
  {"id": "velas", "label_es": "Velas y candelabros"}, {"id": "antorchas", "label_es": "Antorchas"}, {"id": "faroles", "label_es": "Faroles"},
  {"id": "lamparas", "label_es": "Lámparas"}, {"id": "fuego", "label_es": "Fogatas, braseros y chimeneas"}]}])
w('contenedores', [{"id": "contenedores", "label_es": "Contenedores", "children": [
  {"id": "cofres", "label_es": "Cofres y baúles"}, {"id": "barriles", "label_es": "Barriles y toneles"}, {"id": "cajas", "label_es": "Cajas y cestas"},
  {"id": "sacos", "label_es": "Sacos y bolsas"}, {"id": "vasijas", "label_es": "Vasijas y jarrones"}]}])
w('mobiliario', [{"id": "mobiliario", "label_es": "Mobiliario", "children": [
  {"id": "sillas", "label_es": "Sillas, tronos y bancos"}, {"id": "sofas", "label_es": "Sillones y sofás"}, {"id": "mesas", "label_es": "Mesas"},
  {"id": "camas", "label_es": "Camas"}, {"id": "almacenaje", "label_es": "Estantes y armarios"}, {"id": "cocina", "label_es": "Cocina"},
  {"id": "bano", "label_es": "Baño"}, {"id": "taller", "label_es": "Taller y oficios"}]}])
w('decoracion', [{"id": "decoracion", "label_es": "Decoración", "children": [
  {"id": "interior", "label_es": "Interior"}, {"id": "jardin", "label_es": "Jardín y exterior"}, {"id": "urbano", "label_es": "Urbano"},
  {"id": "estandartes", "label_es": "Estandartes y banderas"}, {"id": "cementerio", "label_es": "Cementerio"}]}])
w('vehiculos', [{"id": "vehiculos", "label_es": "Vehículos", "children": [
  {"id": "medieval", "label_es": "Medieval y granja"}, {"id": "agua", "label_es": "Agua"}, {"id": "moderno", "label_es": "Moderno"}, {"id": "fantasia", "label_es": "Fantasía"}]}])
