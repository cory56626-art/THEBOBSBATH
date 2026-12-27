#!/bin/sh
# builds the place file: tools/build.sh OUT.rbxl
cd "$(dirname "$0")/.." || exit 1
python3 - <<'P'
import json
d = json.load(open('assets/ids.json')); open('src/shared/Assets.luau', 'w').write('--!strict\n-- made from assets/ids.json by tools/build.sh\nreturn {\n' + ''.join('\t%s = %d,\n' % kv for kv in d.items()) + '}\n')
P
rojo build default.project.json -o "${1:-game.rbxl}"
