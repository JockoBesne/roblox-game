# Planche des haltères : python blender/halteres_planche.py dossier sortie.png   (images de halteres.py --preview dossier)
# Ajoute le contour noir du jeu (Highlight), le fond et les noms. Dans le coin : l'ombre, comme la vignette du prochain haltère.
import glob
import json
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

INK, W, H = (26, 18, 52), 900, 640
FONT = "C:/Windows/Fonts/ariblk.ttf"


def scene(folder: str, t: int, feet: float) -> Image.Image:
    art, mask = (Image.open(os.path.join(folder, f"T{t}_dos{x}.png")).convert("RGBA") for x in ("", "_masque"))
    white = ImageChops.multiply(mask.getchannel("R"), mask.getchannel("A"))
    line = ImageChops.subtract(white.filter(ImageFilter.MaxFilter(9)), white)
    back = Image.new("RGBA", (W, H), (150, 190, 226, 255))
    ImageDraw.Draw(back).rectangle((0, int(H * (feet - 0.02)), W, H), fill=(104, 176, 98, 255))
    back.alpha_composite(art)
    back.paste(Image.new("RGBA", (W, H), INK + (255,)), (0, 0), line)
    alpha = Image.open(os.path.join(folder, f"T{t}_ombre.png")).convert("RGBA").getchannel("A").resize((W * 3 // 10, H * 3 // 10), Image.LANCZOS)
    card = Image.new("RGBA", alpha.size, (240, 240, 246, 255))
    card.paste(Image.new("RGBA", alpha.size, INK + (255,)), (0, 0), alpha)
    back.paste(card, (W - card.width - 10, H - card.height - 10))
    return back.convert("RGB")


def frise(folder: str, path: str):
    """Haltères côte à côte à la même échelle : on voit l'écart de taille."""
    art, mask = (Image.open(os.path.join(folder, f"frise{x}.png")).convert("RGBA") for x in ("", "_masque"))
    *spots, floor = json.load(open(os.path.join(folder, "frise.json"), encoding="utf-8"))
    white = ImageChops.multiply(mask.getchannel("R"), mask.getchannel("A"))
    line = ImageChops.subtract(white.filter(ImageFilter.MaxFilter(5)), white)
    back = Image.new("RGBA", art.size, (150, 190, 226, 255))
    draw, font = ImageDraw.Draw(back), ImageFont.truetype(FONT, 26)
    draw.rectangle((0, int(art.height * floor), art.width, art.height), fill=(104, 176, 98, 255))
    back.alpha_composite(art)
    back.paste(Image.new("RGBA", art.size, INK + (255,)), (0, 0), line)
    for n, _, x in spots:
        draw.text((x * art.width, art.height - 6), str(n), font=font, fill=INK, anchor="ms")
    back.convert("RGB").save(path)


if __name__ == "__main__":
    if sys.argv[1] == "--frise":
        frise(*sys.argv[2:4])
        sys.exit()
    folder = sys.argv[1]
    names = {}
    for path in glob.glob(os.path.join(folder, "noms_*.json")):
        names |= {int(t): n for t, n in json.load(open(path, encoding="utf-8")).items()}
    cols = 4 if len(names) > 6 else 3
    cw, ch, top = 500, 500 * H // W, 46
    rows = -(-len(names) // cols)
    out = Image.new("RGB", (cols * (cw + 12) + 12, rows * (ch + top + 8) + 8), (28, 24, 44))
    draw, font = ImageDraw.Draw(out), ImageFont.truetype(FONT, 26)
    for i, (t, (name, feet)) in enumerate(sorted(names.items())):
        x, y = 12 + i % cols * (cw + 12), 8 + i // cols * (ch + top + 8)
        draw.text((x + 4, y + 4), f"{t + 1}. {name}", font=font, fill=(255, 224, 102))
        out.paste(scene(folder, t, feet).resize((cw, ch), Image.LANCZOS), (x, y + top))
    out.save(sys.argv[2])
