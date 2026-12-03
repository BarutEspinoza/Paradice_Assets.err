import sys
from lib import *
areas = sys.argv[1:]   # module names
FOLDER = {'ilum': 'iluminacion', 'cont': 'contenedores', 'mobi': 'mobiliario', 'deco': 'decoracion', 'vehi': 'vehiculos'}
reset([FOLDER[a] for a in areas])
for a in areas:
    __import__(a); __import__(a + '_e')
flush()
