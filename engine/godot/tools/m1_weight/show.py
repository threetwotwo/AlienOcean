import sys,re
n,p=sys.argv[1:3]; H=int(sys.argv[3]) if len(sys.argv)>3 else 6
t=open(p,errors='ignore').read(); t=t[t.find('AGXBEGIN'):]; rows=set()
for m in re.finditer(r'AGX (\w+) spec \w+ \| (\d+) tex (\d+) disc \| (\w+) shader: (\d+) instrs, (\d+) alu, \d+ fscib, (\d+) ic, (\d+) code size, (\d+) gprs, (\d+) uniforms, (\d+) scratch, (\d+) threads, (\d+) loops, (\d+:\d+)',t):
    g=m.groups(); rows.add((g[3],int(g[4]),int(g[1]),int(g[8]),int(g[11]),int(g[12]),g[13],int(g[7])//1024,g[0],int(g[2])))
for r in sorted(rows,key=lambda r:(r[0],-r[1])):
    if r[0]=='VS' and r[1]<200 or r[1]<60: continue
    print("%-14s %s %6d instr %4d tex %3d gprs %4d thr %3d loops %8s spill %4d KB %s disc %d"%((n,)+r))
