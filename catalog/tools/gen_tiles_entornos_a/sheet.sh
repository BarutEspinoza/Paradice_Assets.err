#!/bin/bash
# uso: sheet.sh <categoria> [size] [scale] -> /tmp/claude-0/sheet_<cat>.png
cd /home/user/paradice_assets.err/catalog
/tmp/claude-0/pm-frozen/pixmotor-cli tiles entries sheet "$1" --size ${2:-16} --scale ${3:-3} --cols ${4:-8} --catalog . --out /tmp/claude-0/sheet_$1.png
