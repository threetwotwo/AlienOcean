"""Adds up what Godot's script profiler wrote between COST start and COST end: ms a picture for each function, with and without what it calls. read.py LOG [ROWS]"""
import re,sys
from collections import defaultdict
on=False;tot=defaultdict(float);slf=defaultdict(float);calls=defaultdict(float);frames=0;ft=st=0;name=None
for l in open(sys.argv[1],errors='replace'):
    if 'COST start' in l: on=True
    if 'COST end' in l: break
    if not on: continue
    m=re.match(r'FRAME: total: ([\d.]+) script: ([\d.]+)',l)
    if m: frames+=1;ft+=float(m[1]);st+=float(m[2]);continue
    m=re.match(r'\d+:(\S.*)',l)
    if m: name=re.sub(r'res://','',m[1].strip());continue
    m=re.search(r'total: ([\d.e-]+)/.*self: ([\d.e-]+)/.*tcalls: (\d+)',l)
    if m and name: tot[name]+=float(m[1]);slf[name]+=float(m[2]);calls[name]+=int(m[3]);name=None
print('frames',frames,'frame ms %.2f script %.2f'%(ft/frames*1e3,st/frames*1e3))
n=int(sys.argv[2]) if len(sys.argv)>2 else 45
print('--- by total');[print('%6.3f self %6.3f x%.1f %s'%(tot[k]/frames*1e3,slf[k]/frames*1e3,calls[k]/frames,k)) for k in sorted(tot,key=tot.get,reverse=True)[:n]]
print('--- by self');[print('%6.3f x%.1f %s'%(slf[k]/frames*1e3,calls[k]/frames,k)) for k in sorted(slf,key=slf.get,reverse=True)[:n]]
