# Une image fixe par objet : 2 planches de 1024 px, 6 colonnes x 9 rangees, cases de 170 x 113.
import sys,glob,os
from PIL import Image,ImageChops,ImageStat
src,out=sys.argv[1:3]
# Ordre de la derniere planche (ordre.txt), puis les nouveaux : une case ne change jamais de place.
known=open(out+"/ordre.txt").read().split() if os.path.exists(out+"/ordre.txt") else []
ids=known+sorted(set(os.path.basename(f)[:-4] for f in glob.glob(src+"/*.png"))-set(known))
W,H=170,113
sheets=[Image.new("RGB",(1024,1024)) for _ in range(2)]
for n,i in enumerate(ids):
    s=Image.open(f"{src}/{i}.png")
    fr=[s.crop((c*256,r*170,c*256+256,r*170+170)) for r in range(6) for c in range(4)]
    small=[f.resize((64,42)) for f in fr]
    mean=small[0]
    for k,f in enumerate(small[1:],2): mean=Image.blend(mean,f,1/k)
    # image la plus differente de la moyenne : l'effet y est le plus present
    best=max(range(24),key=lambda k:sum(ImageStat.Stat(ImageChops.difference(small[k],mean)).mean)+0.15*sum(ImageStat.Stat(small[k].convert("HSV")).mean[1:]))
    k=n%54; sheets[n//54].paste(fr[best].resize((W,H),Image.LANCZOS),(k%6*W,k//6*H))
for k,s in enumerate(sheets,1): s.save(f"{out}/FilmsAffiches{k}.png",optimize=True); print(k,os.path.getsize(f"{out}/FilmsAffiches{k}.png"))
open(out+"/ordre.txt","w").write("\n".join(ids))
