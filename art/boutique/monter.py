# Assemble les images filmées en planches (4 x 6 cases de 256 x 170). usage: monter.py DOSSIER ids.txt SORTIE [numeros]
import sys,glob,os
import numpy as np
from PIL import Image
D,idsf,out=sys.argv[1:4]; ids=open(idsf).read().split(); only=sys.argv[4].split(",") if len(sys.argv)>4 else None
os.makedirs(out,exist_ok=True); W,H=256,170
yy,xx=np.mgrid[0:H,0:W]; r=np.hypot((xx-W/2)/(W/2),(yy-H/2)/(H/2)); vig=np.clip(1.12-.42*np.clip(r-.25,0,1),.62,1.12)[...,None]
for e in ids:
    n,cat,name=e.split(":")
    if only and n not in only: continue
    fr={int(os.path.basename(f)[3:5]):f for f in glob.glob(f"{D}/brut/{int(n):02d}_*.png")}
    if len(fr)<16: print("INCOMPLET",name,len(fr)); continue
    load=lambda k: np.asarray(Image.open(fr[min(fr,key=lambda j:abs(j-k))]).resize((W,H),Image.LANCZOS),float)
    f=[load(k) for k in range(24)]
    for im in f: im[:9,:36]=im[9:10,:36]  # reperes de tournage
    if cat=="Auras":
        for i in range(8): a=i/8; f[i]=load(24+i)*(1-a)+f[i]*a
    s=np.zeros((1024,1024,3),np.uint8)
    for i,im in enumerate(f):
        y,x=i//4*H,i%4*W; s[y:y+H,x:x+W]=np.clip(im*vig,0,255)
    Image.fromarray(s).save(f"{out}/{name}.png",optimize=True)
    print(name,len(fr),end=" | ")
