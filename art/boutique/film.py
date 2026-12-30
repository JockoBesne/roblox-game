# Filme la fenêtre Studio du studio photo pendant N secondes et range chaque image par objet.
import ctypes,sys,time,os
from ctypes import wintypes
import numpy as np
from PIL import ImageGrab,Image
u=ctypes.windll.user32; ctypes.windll.shcore.SetProcessDpiAwareness(2)
D,secs=sys.argv[1],float(sys.argv[2]); found=[]
def cb(h,_):
    b=ctypes.create_unicode_buffer(300); u.GetWindowTextW(h,b,300)
    if "photo-studio" in b.value and "Studio" in b.value: found.append((h,b.value))
    return True
u.EnumWindows(ctypes.WINFUNCTYPE(ctypes.c_bool,wintypes.HWND,wintypes.LPARAM)(cb),0)
print(found); h=found[0][0]
grab=lambda: np.asarray(ImageGrab.grab(window=h).convert("RGB"))
a=grab(); m=(a[...,0]>240)&(a[...,1]<15)&(a[...,2]>240); ys,xs=np.nonzero(m)
print("fenetre",a.shape,"magenta",len(ys))
x0,y0,x1,y1=xs.min(),ys.min(),xs.max()+1,ys.max()+1; print("vue",x0,y0,x1,y1)
row=m[y0+2,x0:x0+60]; s=int(np.argmin(row)); print("carre",s)
seen=set(); n=0; end=time.time()+secs
while time.time()<end:
    a=grab(); n+=1
    v=sum(1<<i for i in range(14) if a[y0+s//2,x0+s*(i+1)+s//2,1]>128)
    if not v&1: continue
    k=(v>>7,(v>>1)&63)
    if k in seen: continue
    seen.add(k); v=a[y0:y1,x0:x1]; hh=v.shape[0]; w=int(hh*256/170); c=(v.shape[1]-w)//2
    im=Image.fromarray(v[:,max(c,0):c+w]).resize((512,340),Image.LANCZOS)
    im.save(f"{D}/brut/{k[0]:02d}_{k[1]:02d}.png",compress_level=1)
print("images/s",round(n/secs,1),"gardees",len(seen))
