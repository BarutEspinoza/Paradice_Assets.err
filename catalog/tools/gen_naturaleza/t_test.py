from lib import *
for rid,(sub,r) in list(RECIPES.items()):
    if sub.split('/')[0] in ('hongos','cultivos','desierto_agua','rocas','minerales'):
        entry("tst_"+rid.replace('.','_'), rid, sub.split('/')[0]+"/test", "T "+rid, {}, {})
