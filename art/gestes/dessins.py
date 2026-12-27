# Images des effets des gestes (IMAGES de src/client/Controllers/MoveFx.luau) : pinceau blanc, halo chaud, 512 x 512.
# Usage : python art/gestes/dessins.py   (il faut numpy) ; sortie : art/gestes/*.png
import numpy as np, zlib, struct, os
N=512; ax=(np.arange(N)+.5)/N*2-1; X,Y=np.meshgrid(ax,ax); R=np.hypot(X,Y); T=np.arctan2(Y,X)
rng=np.random.default_rng(4)
def arc(core,halo,start,span,rad,width,drift=0,peak=.5,glow=.045,seed=0):
    r=np.random.default_rng(seed); ph=r.uniform(0,6.28,3)
    u=np.mod(T-np.radians(start),2*np.pi)/np.radians(span); ok=u<=1; u=np.clip(u,0,1)
    v=np.where(u<peak,u/peak*.5,.5+(u-peak)/(1-peak)*.5)
    w=width*np.sin(np.pi*v)**.75*(1+.18*np.sin(5*u+ph[0])+.10*np.sin(11*u+ph[1]))
    d=np.abs(R-(rad+drift*(u-.5)))
    a=np.clip((w/2-d)*N/2+.5,0,1)*ok
    h=np.exp(-(np.maximum(d-w/2,0)/glow)**2)*ok*np.sin(np.pi*v)**.6*.42
    return np.maximum(core,a),np.maximum(halo,h)
def save(path,core,halo):
    a=np.clip(core+(1-core)*halo,0,1); a*=np.clip((1-R)/.03,0,1)
    c=core[...,None]*np.array([255,253,247])+(1-core[...,None])*np.array([255,238,205])
    px=np.dstack([c,a*255]).round().astype(np.uint8)
    raw=b''.join(b'\0'+px[i].tobytes() for i in range(N))
    ch=lambda t,d:struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
    open(path,'wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',N,N,8,6,0,0,0))+ch(b'IDAT',zlib.compress(raw,9))+ch(b'IEND',b''))
def make(name,arcs):
    c=np.zeros((N,N)); h=np.zeros((N,N))
    for i,k in enumerate(arcs): c,h=arc(c,h,seed=i+7,**k)
    save(os.path.join(os.path.dirname(os.path.abspath(__file__)),name+'.png'),c,h)
make('ring',[dict(start=20,span=325,rad=.84,width=.085,drift=.05,peak=.4),dict(start=190,span=215,rad=.74,width=.026,drift=-.05,glow=.03),dict(start=70,span=130,rad=.92,width=.02,glow=.03)])
make('middle',[dict(start=130,span=310,rad=.80,width=.12,drift=-.08,peak=.6),dict(start=-30,span=170,rad=.90,width=.028,glow=.03)])
make('heart',[dict(start=-60,span=250,rad=.72,width=.22,drift=.12,peak=.45,glow=.07)])
make('crescent',[dict(start=0,span=245,rad=.82,width=.19,drift=.06,peak=.82),dict(start=35,span=180,rad=.66,width=.045,drift=.05,peak=.7,glow=.03)])
