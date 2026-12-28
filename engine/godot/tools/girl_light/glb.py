# reads the parts of a .glb that the skin and hand tools need: names, points, sheets, weights
import json,struct,numpy as np
C={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; N={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class G:
    def __init__(s,p):
        b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; s.j=json.loads(b[20:20+n]); s.b=b[28+n:]
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; d=C[a['componentType']]; k=N[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0) or d().itemsize*k
        r=np.ndarray((a['count'],k),d,s.b,o,(st,d().itemsize)).copy()
        if a.get('normalized'): r=r.astype(np.float32)/np.iinfo(d).max
        return r
    def mesh(s,name):
        for nd in s.j['nodes']:
            if nd.get('name')==name and 'mesh' in nd:
                pr=s.j['meshes'][nd['mesh']]['primitives'][0]; o={k:s.acc(v) for k,v in pr['attributes'].items()}; o['idx']=s.acc(pr['indices']).reshape(-1,3); return o
