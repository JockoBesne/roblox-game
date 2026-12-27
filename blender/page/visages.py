"""Visages dessinés (comme sur les cartes bonus) : python visages.py dossier"""
import sys

from PIL import Image, ImageDraw

INK, S = (27, 16, 48, 255), 1024


def visage(sorte):
    im = Image.new("RGBA", (S, S), (240, 185, 138, 0))
    d = ImageDraw.Draw(im)
    for c in (-1, 1):
        x = 512 + c * 150
        d.rounded_rectangle((x - 46, 440, x + 46, 610), 46, INK)
        d.ellipse((x - 26, 458, x + 14, 506), (255, 255, 255, 255))
        if sorte != "content":  # sourcils froncés
            d.line([(512 + c * 62, 432), (512 + c * 236, 352)], INK, 44)
            for p in ((512 + c * 62, 432), (512 + c * 236, 352)):
                d.ellipse((p[0] - 22, p[1] - 22, p[0] + 22, p[1] + 22), INK)
        else:
            d.arc((x - 78, 330, x + 78, 450), 200, 340, INK, 32)
    if sorte == "sourire":  # sourire en coin, dents visibles
        P = [(372, 690), (520, 716), (668, 664), (640, 760), (540, 806), (430, 774)]
        d.polygon(P, INK)
        d.polygon([(396, 706), (520, 730), (648, 684), (636, 722), (524, 764), (410, 740)], (255, 255, 255, 255))
        d.line([(660, 666), (704, 640)], INK, 26)
    elif sorte == "content":
        d.chord((372, 580, 652, 850), 0, 180, INK)
        d.rectangle((396, 716, 628, 744), (255, 255, 255, 255))
        d.chord((452, 760, 572, 850), 0, 180, (255, 106, 122, 255))
    else:  # peur : bouche ouverte
        d.ellipse((440, 690, 584, 840), INK)
        d.ellipse((474, 768, 550, 834), (255, 106, 122, 255))
    return im


for n in ("sourire", "content", "surpris"):
    visage(n).save(f"{sys.argv[1]}/visage_{n}.png")
