#!/bin/bash
# lineup.sh <out> <turn> <W> <H> <samples> <name:#tint[:pose]>...   one row of characters, seen from the front
PY=${PY:-python}; out=$1 turn=$2 W=$3 H=$4 S=$5; shift 5; n=$#; i=0; a=()
for c in "$@"; do IFS=: read nm tint pose <<<"$c"; x=$(python3 -c "print(round((($n-1)/2-$i)*3.0*(1 if '$turn'=='0' else 1),2))"); a+=("$nm:$tint:${pose:-rest}:$x:$turn"); i=$((i+1)); done
$PY pose.py crowd w/_$out.npz "${a[@]}" >/dev/null
$PY - <<P
import numpy as np; f='w/_$out.npz'; d=dict(np.load(f,allow_pickle=True)); n=$n; w=3.0*n+.6; asp=$W/$H; import math; fov=20; D=max(w/2/math.tan(math.radians(fov/2)), 7.0*asp/2/math.tan(math.radians(fov/2)))
d['cams']=np.array({'all':((0,.2,-D),(0,-.62,0),fov),'face':((0,1.75,-D),(0,1.55,0),fov)},dtype=object); np.savez(f,**d)
P
./view.sh w/_$out.npz w/$out ${VIEW:-all} $W $H $S >/dev/null 2>&1; ls w/${out}_*.png | grep -v sheet
