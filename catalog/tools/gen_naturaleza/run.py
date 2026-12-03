import sys, importlib
sys.path.insert(0,'.')
import lib
for m in sys.argv[1].split(','): importlib.import_module(m)
lib.write_all()
print(len(lib.RECIPES),'recipes',len(lib.ENTRIES),'entries')
