"""Image de fumée sur fond noir -> PNG blanc transparent 1024. Usage : python image_fumee.py source sortie.png"""
import sys
from PIL import Image, ImageStat

a = Image.open(sys.argv[1]).convert("L").resize((1024, 1024), Image.LANCZOS)
bord = max(a.crop(c).getextrema()[1] for c in ((0, 0, 1024, 8), (0, 1016, 1024, 1024), (0, 0, 8, 1024), (1016, 0, 1024, 1024)))
assert bord <= 6, f"la fumée touche le bord ({bord}) : on verrait un carré"
al = a.point(lambda p: max(0, min(255, round((p - 6) * 255 / 249))))
h = al.histogram()
print(f"bord {bord}, couverture {100 * sum(h[26:]) / sum(h):.1f} %, moyenne {ImageStat.Stat(al).mean[0]:.1f}")
o = Image.new("RGBA", a.size, (255, 255, 255, 0))
o.putalpha(al)
o.save(sys.argv[2])
