import sys
sys.path.insert(0, '/home/user/paradice_assets.err/catalog/tools/gen_tiles_muros_elev')
from lib import *
import recipes_muros, recipes_other
import entries_muros, entries_vallas, entries_rasgos, entries_elev, entries_tejados
for m in sys.argv[1:]: __import__(m)
import os
from lib import IDS, DROPPED, DROP
flush(['tile_entries/muros','tile_entries/elevacion','tile_entries/tejados'])
print(len(IDS),'entradas; descartadas', len(DROPPED), 'de', len(DROP))
