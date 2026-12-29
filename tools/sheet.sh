#!/usr/bin/env bash
# Contact sheet: tools/sheet.sh "cmds|extra args" "cmds|extra" ... (two at a time)
cd "$(dirname "$0")/.."; i=0; rm -f screenshots/s_*.png
for a in "$@"; do i=$((i+1)); LINES_MAX=6 tools/shot.sh s_$i "clean;${a%%|*}" ${a#*|} & [ $((i%2)) = 0 ] && wait; done; wait
python - $i <<'P'
import sys
from PIL import Image
n=int(sys.argv[1]); s=Image.new('RGB',(1600,450*((n+1)//2)))
for i in range(n):
    try: s.paste(Image.open(f'screenshots/s_{i+1}.png').convert('RGB').resize((800,450)),((i%2)*800,(i//2)*450))
    except Exception as e: print(i+1,'missing')
s.save('screenshots/_s.png')
P
