import os
import gzip,json,numpy as np
A=os.environ.get('FOTO_WORK','/tmp/foto')+'/ara/package/assets/'
def load(name):
    b=gzip.decompress(open(A+name,'rb').read())
    n=int.from_bytes(b[4:8],'little'); h=json.loads(b[8:8+n]); d0=8+n
    d0+=(-d0)%4
    out={}
    for a in h['arrays']:
        t=np.dtype(a['type'].replace('Array','').lower())
        out[a['name']]=np.frombuffer(b,t,a['length'],d0+a['offset'])
    return h['meta'],out
