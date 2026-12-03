import json,os
cats=[{"id":"naturaleza","label_es":"Naturaleza","children":[
 {"id":"arboles","label_es":"Árboles"},{"id":"arbustos","label_es":"Arbustos y setos"},{"id":"flores","label_es":"Flores"},
 {"id":"hierbas","label_es":"Hierbas, helechos y enredaderas"},{"id":"hongos","label_es":"Hongos"},{"id":"cultivos","label_es":"Cultivos"},
 {"id":"desierto_agua","label_es":"Desierto y acuáticas"},{"id":"rocas","label_es":"Rocas y ruinas"},{"id":"minerales","label_es":"Menas, cristales y fósiles"}]}]
os.makedirs('/home/user/paradice_assets.err/catalog/_proposals',exist_ok=True)
json.dump(cats,open('/home/user/paradice_assets.err/catalog/_proposals/categories_naturaleza.json','w'),ensure_ascii=False,indent=1)
