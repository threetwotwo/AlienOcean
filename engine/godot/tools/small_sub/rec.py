"""rec.py RECORD < what solid.py printed: writes hull_balls, probes, dish_free and the wheels' axles into the ship's record."""
import json,re,sys
f=sys.argv[1]; s=open(f).read()
for l in sys.stdin:
    m=re.match(r'"(\w+)": (.*)$',l.strip())
    if not m: continue
    i=s.index('"%s":'%m[1]); j=i+len(m[1])+3
    while s[j]==' ': j+=1
    d=0
    for k in range(j,len(s)):
        d+=s[k] in '[{'; d-=s[k] in ']}'
        if d==0: break
    s=s[:j]+m[2]+s[k+1:]
json.loads(s); open(f,'w').write(s)
