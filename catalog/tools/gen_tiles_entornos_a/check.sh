#!/bin/bash
# validate filtrado a mis carpetas
cd /home/user/paradice_assets.err/catalog
/tmp/claude-0/pm-frozen/pixmotor-cli tiles validate --jobs 4 --catalog . 2>&1 | grep -E "tile_entries/(caminos|rieles|rocas|interiores|urbano)|tiles/(caminos|rieles|rocas|interiores|urbano)|biomes/|bioma" | sed 's/^ *\[error\] //'
