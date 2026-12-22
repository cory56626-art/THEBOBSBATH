#!/bin/bash
# view.sh <npz> <out prefix> <views,...> [w h samples]: renders two views at a time, joins them in one sheet
cd "$(dirname "$0")"
IFS=, read -ra V <<< "$3"; W=${4:-700}; HH=${5:-900}; SP=${6:-20}
half=$(( (${#V[@]}+1)/2 )); A=$(IFS=,; echo "${V[*]:0:$half}"); B=$(IFS=,; echo "${V[*]:$half}")
r(){ "${BLENDER_PY:-python}" look.py $1 $2 $3 $W $HH 2 $SP >/dev/null 2>$2_$4.err || tail -3 $2_$4.err; }
r $1 $2 $A a & [ -n "$B" ] && r $1 $2 $B b & wait
"${PY:-python}" - "$2" "$3" <<'PY'
import sys; from PIL import Image
o,n=sys.argv[1],sys.argv[2].split(','); ims=[Image.open(f'{o}_{k}.png').convert('RGB') for k in n]; w,h=ims[0].size
c=min(4,len(n)) if w<=h else 2
s=Image.new('RGB',(w*c,h*((len(n)+c-1)//c)),'white'); [s.paste(im,((i%c)*w,(i//c)*h)) for i,im in enumerate(ims)]; s.save(o+'_sheet.png')
PY
