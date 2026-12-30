# Dessins des 6 cartes de l'issue 227 (600x400, bords adoucis), dans le style des autres.
# Usage : python art/cartes-bonus/dessins.py [noms], puis ouvrir http://localhost:8765 dans un navigateur :
# la page dessine les images et les renvoie ici, et le script s'arrete quand elles sont toutes enregistrees.
import base64, json, math, os, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

ICI = os.path.dirname(os.path.abspath(__file__))
NOIR = "#0d0f16"
def trait(epaisseur):
    return f'stroke="{NOIR}" stroke-width="{epaisseur}" stroke-linejoin="round" stroke-linecap="round"'

TRAIT = trait(10)

def degrade(nom, haut, bas):
    return f'<linearGradient id="{nom}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{haut}"/><stop offset="1" stop-color="{bas}"/></linearGradient>'

DEFS = "".join([
    degrade("bleu", "#5b9dff", "#1f5fe0"), degrade("or", "#ffe680", "#f5a51c"), degrade("vert", "#7cf08a", "#1c9c46"),
    degrade("violet", "#d9a6ff", "#7a2be0"), degrade("orange", "#ffd84a", "#ff6a1a"), degrade("rouge", "#ff7a86", "#e0203c"),
    degrade("bois", "#c98a4e", "#8a5427"), degrade("rose", "#ff8ac4", "#ff2f8e"), degrade("cyan", "#8be9ff", "#1fb4f0"),
])

# Fond plein ; le bord fondu vient de Shockwave.png (voir PAGE), le meme pour toutes les cartes.
def fond(couleur):
    return (degrade("nuit", "#14172a", "#2a2a4c") + f'<radialGradient id="halo" cx="0.5" cy="0.52" r="0.5"><stop offset="0" stop-color="{couleur}"/>'
            f'<stop offset="1" stop-color="{couleur}" stop-opacity="0"/></radialGradient>'
            '<rect width="600" height="400" fill="url(#nuit)"/><rect width="600" height="400" fill="url(#halo)"/>')

def eclat(x, y, r, couleur="#fff3c4"):
    q = r * 0.22
    return f'<path d="M{x} {y-r}L{x+q} {y-q}L{x+r} {y}L{x+q} {y+q}L{x} {y+r}L{x-q} {y+q}L{x-r} {y}L{x-q} {y-q}Z" fill="{couleur}"/>'

# La piece du jeu, la meme partout ; r : rayon, contour compris (45,3 sur les 100 du dessin, posees au milieu de 256 px).
with open(os.path.join(ICI, "..", "monnaie", "piece.png"), "rb") as f:
    PIECE = base64.b64encode(f.read()).decode()

def piece(x, y, r):
    c = r * 256 / 248 / 0.453
    return f'<image href="data:image/png;base64,{PIECE}" x="{x-c/2:.1f}" y="{y-c/2:.1f}" width="{c:.1f}" height="{c:.1f}"/>'

def etoile(x, y, r, creux, pointes, **a):
    pts = []
    for i in range(pointes * 2):
        rr = r if i % 2 == 0 else r * creux
        t = -math.pi / 2 + i * math.pi / pointes
        pts.append(f"{x+rr*math.cos(t):.1f},{y+rr*math.sin(t):.1f}")
    attrs = " ".join(f'{k.replace("_", "-")}="{v}"' for k, v in a.items())
    return f'<polygon points="{" ".join(pts)}" {attrs}/>'

# Le petit bonhomme de la carte Onde de choc : pieds vers y = 295, tete vers y = 45.
def bonhomme(dx=0, dy=0, taille=1.0):
    peau, pantalon = "#ffd39a", "#27304f"
    bras = lambda x1, y1, x2, y2, xm, ym: (
        f'<path d="M{x1} {y1}L{x2} {y2}" stroke="{NOIR}" stroke-width="42" stroke-linecap="round"/>'
        f'<path d="M{x1} {y1}L{x2} {y2}" stroke="{peau}" stroke-width="24" stroke-linecap="round"/>'
        f'<path d="M{x1} {y1}L{xm} {ym}" stroke="#2f6df0" stroke-width="24" stroke-linecap="round"/>')
    jambe = lambda x1, x2: (
        f'<path d="M{x1} 215L{x2} 280" stroke="{NOIR}" stroke-width="46" stroke-linecap="round"/>'
        f'<path d="M{x1} 215L{x2} 268" stroke="{pantalon}" stroke-width="28" stroke-linecap="round"/>'
        f'<path d="M{x2-3} 283h6" stroke="#fff" stroke-width="22" stroke-linecap="round"/>')
    return (f'<g transform="translate({300*(1-taille)+dx} {200*(1-taille)+dy}) scale({taille})">'
            + jambe(278, 254) + jambe(322, 346) + bras(248, 134, 190, 94, 232, 123) + bras(352, 134, 410, 94, 368, 123)
            + f'<rect x="254" y="122" width="92" height="98" rx="14" fill="url(#bleu)" {TRAIT}/>'
            + '<path d="M290 156h26l-9 18h15l-32 32 7-24h-15z" fill="#ffd23d"/>'
            + f'<rect x="258" y="44" width="84" height="76" rx="20" fill="{peau}" {TRAIT}/>'
            + f'<path d="M258 74q0-30 42-30t42 30q-42-14-84 0z" fill="#3b3550" {trait(6)}/>'
            + f'<circle cx="284" cy="88" r="5" fill="{NOIR}"/><circle cx="316" cy="88" r="5" fill="{NOIR}"/>'
            + f'<path d="M272 74l20 8M328 74l-20 8" stroke="{NOIR}" stroke-width="6" stroke-linecap="round"/><path d="M288 104h24" stroke="{NOIR}" stroke-width="5" stroke-linecap="round"/></g>')

def balle_eclatee(x, y, r):
    return (etoile(x, y, r, 0.55, 9, fill="url(#orange)", stroke=NOIR, stroke_width=8, stroke_linejoin="round")
            + f'<circle cx="{x}" cy="{y}" r="{r*0.3}" fill="url(#rouge)" stroke="{NOIR}" stroke-width="6"/>')

def texte(t, x, y, taille, remplir, angle=0):
    return (f'<text x="{x}" y="{y}" font-family="Segoe UI Black, Arial Black" font-weight="900" font-size="{taille}" text-anchor="middle" '
            f'fill="{remplir}" stroke="{NOIR}" stroke-width="16" stroke-linejoin="round" paint-order="stroke" transform="rotate({angle} {x} {y})">{t}</text>')

def trefle():
    feuille = f'<path d="M0 -4C-14 -34 -70 -40 -66 -82C-62 -118 -16 -116 0 -84C16 -116 62 -118 66 -82C70 -40 14 -34 0 -4Z" fill="url(#vert)" {TRAIT}/><path d="M0 -22L0 -62" stroke="#0f6b30" stroke-width="6" stroke-linecap="round"/><path d="M-44 -88q6 -10 18 -9" stroke="#dcffe0" stroke-width="8" stroke-linecap="round" fill="none"/>'
    cartes = "".join(f'<g transform="rotate({a} {x} 210)"><rect x="{x-46}" y="140" width="92" height="132" rx="12" fill="url(#{c})" {TRAIT}/>{eclat(x, 206, 24, "#fff")}</g>'
                     for a, x, c in [(-16, 138, "violet"), (16, 462, "or")])
    feuilles = "".join(f'<g transform="translate(300 182) rotate({a})">{feuille}</g>' for a in (45, 135, 225, 315))
    tige = f'<path d="M302 190C306 260 322 300 352 330" stroke="{NOIR}" stroke-width="30" fill="none" stroke-linecap="round"/><path d="M302 190C306 260 322 300 352 330" stroke="#1c9c46" stroke-width="13" fill="none" stroke-linecap="round"/>'
    return fond("#1f8f4c") + cartes + tige + feuilles + eclat(214, 60, 18) + eclat(398, 52, 24) + eclat(236, 318, 16)

def sans_faute():
    ruban = (f'<path d="M232 40L288 40L318 176L270 190Z" fill="url(#bleu)" {TRAIT}/><path d="M368 40L312 40L282 176L330 190Z" fill="url(#rouge)" {TRAIT}/>')
    medaille = (etoile(300, 236, 104, 0.86, 16, fill="url(#or)", stroke=NOIR, stroke_width=10, stroke_linejoin="round")
                + '<circle cx="300" cy="236" r="70" fill="#ffc83a" stroke="#c77a1c" stroke-width="6"/>'
                + f'<path d="M264 238L291 266L340 210" fill="none" stroke="{NOIR}" stroke-width="34" stroke-linecap="round" stroke-linejoin="round"/>'
                + '<path d="M264 238L291 266L340 210" fill="none" stroke="#fff" stroke-width="17" stroke-linecap="round" stroke-linejoin="round"/>')
    return fond("#a56a10") + ruban + medaille + piece(132, 262, 38) + piece(468, 262, 38) + piece(160, 142, 26) + piece(440, 142, 26) + eclat(92, 186, 18) + eclat(508, 186, 18)

def filet():
    # Mailles : 3 rangees de points sur une courbe qui pend au milieu, reliees en croix.
    def noeud(i, r):
        x = 110 + i * 38
        creux = 1 - ((x - 300) / 190) ** 2
        return f"{x} {232 + 76 * creux + r * (16 + 12 * creux):.0f}"
    lignes = "".join(f"M{noeud(i, r)}L{noeud(i + s, r + 1)}" for r in range(3) for i in range(11) for s in (-1, 1) if 0 <= i + s <= 10)
    corde = lambda r: "M" + "L".join(noeud(i, r) for i in range(11))
    trace = lambda d, c, w: f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
    mailles = trace(lignes, NOIR, 13) + trace(corde(3), NOIR, 17) + trace(lignes, "#e9f3ff", 5) + trace(corde(3), "#e9f3ff", 8)
    bord = trace(corde(0), NOIR, 24) + trace(corde(0), "#ffd23d", 11)
    poteaux = "".join(f'<rect x="{x-14}" y="190" width="28" height="160" rx="12" fill="url(#bois)" {TRAIT}/>' for x in (104, 496))
    chute = "".join(f'<path d="M{x} {y}v{l}" stroke="#bfe0ff" stroke-width="9" stroke-linecap="round"/>' for x, y, l in ((206, 50, 44), (300, 30, 50), (394, 50, 44)))
    return fond("#2468b8") + chute + mailles + texte("x20", 300, 254, 142, "url(#orange)", -7) + bord + poteaux + eclat(150, 128, 16) + eclat(452, 128, 20)

def artiste():
    # Eclaboussure : un rond et des bras a bout rond, dessines une fois en noir puis une fois en couleur.
    def tache(x, y, r, couleur, tour):
        corps = ""
        for contour, teinte in ((20, NOIR), (0, couleur)):
            corps += f'<circle cx="{x}" cy="{y}" r="{r*0.7+contour/2:.0f}" fill="{teinte}"/>'
            for i in range(9):
                t, loin = tour + i * 2 * math.pi / 9, r * (0.95 if i % 2 else 1.18)
                bx, by, bout = x + loin * math.cos(t), y + loin * math.sin(t), r * (0.13 if i % 3 else 0.18)
                corps += (f'<path d="M{x} {y}L{bx:.0f} {by:.0f}" stroke="{teinte}" stroke-width="{r*0.2+contour:.0f}" stroke-linecap="round"/>'
                          f'<circle cx="{bx:.0f}" cy="{by:.0f}" r="{bout+contour/2:.0f}" fill="{teinte}"/>')
        return corps + f'<path d="M{x-r*0.46:.0f} {y-r*0.2:.0f}q{r*0.1:.0f} -{r*0.24:.0f} {r*0.34:.0f} -{r*0.28:.0f}" stroke="#fff" stroke-opacity="0.85" stroke-width="10" stroke-linecap="round" fill="none"/>'
    pinceau = (f'<g transform="translate(462 98) rotate(42)"><rect x="-13" y="-76" width="26" height="118" rx="12" fill="url(#bois)" {TRAIT}/>'
               f'<rect x="-18" y="36" width="36" height="32" fill="#cfd6e6" {TRAIT}/><path d="M-20 68h40q6 40 -20 66q-26 -26 -20 -66z" fill="url(#rose)" {TRAIT}/></g>')
    return (fond("#6a35b8") + tache(150, 178, 84, "#ff4fa0", 0.2) + tache(446, 262, 80, "#35c3f7", 0.5) + tache(292, 214, 122, "#ffc02e", 0.1)
            + pinceau + texte("+3", 288, 264, 146, "#ffffff", -6) + eclat(108, 306, 18) + eclat(214, 60, 18) + eclat(520, 168, 14))

def bulle_aura():
    flammes = "".join(f'<path d="M{x} {330-h*0.1:.0f}C{x-34} {330-h*0.5:.0f} {x-6} {330-h*0.6:.0f} {x+dx} {330-h}C{x+22} {330-h*0.66:.0f} {x+40} {330-h*0.4:.0f} {x+16} 330Z" fill="{c}"/>'
                      for x, h, dx, c in ((170, 190, 20, "#7a2be0"), (418, 190, -10, "#7a2be0"), (212, 262, 14, "#a855ff"), (374, 262, -4, "#a855ff"), (250, 300, 10, "#c88bff"), (336, 300, 0, "#c88bff")))
    bulle = ('<radialGradient id="verre" cx="0.5" cy="0.5" r="0.5"><stop offset="0.6" stop-color="#c88bff" stop-opacity="0.08"/><stop offset="1" stop-color="#b05cff" stop-opacity="0.6"/></radialGradient>'
             f'<circle cx="300" cy="198" r="158" fill="url(#verre)" stroke="{NOIR}" stroke-width="20"/><circle cx="300" cy="198" r="158" fill="none" stroke="#d9a6ff" stroke-width="9"/>'
             '<path d="M186 140Q206 88 256 68" stroke="#fff" stroke-width="16" stroke-linecap="round" fill="none"/><circle cx="178" cy="170" r="8" fill="#fff"/>')
    return fond("#6a2cc9") + '<clipPath id="rond"><circle cx="300" cy="198" r="158"/></clipPath><g clip-path="url(#rond)">' + flammes + '</g>' + bonhomme(0, 22, 0.86) + bulle + eclat(92, 96, 22, "#ecd2ff") + eclat(506, 88, 26, "#ecd2ff") + eclat(500, 312, 18, "#ecd2ff")

def tempete():
    ondes = "".join(f'<ellipse cx="300" cy="286" rx="{rx}" ry="{ry}" fill="none" stroke="{c}" stroke-width="{w}" stroke-opacity="{o}"/>'
                    for rx, ry, w, c, o in ((276, 100, 9, "#ffb52e", 0.6), (214, 76, 14, "#ffd23d", 0.85), (146, 50, 20, "#fff0a8", 1)))
    rayons = "".join(f'<path d="M300 170L{300+330*math.cos(t-0.07):.0f} {170+330*math.sin(t-0.07):.0f}L{300+330*math.cos(t+0.07):.0f} {170+330*math.sin(t+0.07):.0f}Z" fill="#ffe680" fill-opacity="0.28"/>'
                     for t in [math.pi + i * math.pi / 8 for i in range(9)])
    eclairs = "".join(f'<path transform="translate({x} {y}) scale({s} 1)" d="M0 0L34 0L18 34L40 34L-10 96L4 52L-18 52Z" fill="url(#or)" {trait(8)}/>' for x, y, s in ((176, 34, 1), (424, 34, -1)))
    return (fond("#b57c12") + rayons + ondes + balle_eclatee(92, 178, 50) + balle_eclatee(508, 178, 50) + balle_eclatee(120, 318, 36)
            + balle_eclatee(480, 318, 36) + eclairs + bonhomme(0, 14) + eclat(300, 24, 16))

DESSINS = {"Clover": trefle, "Flawless": sans_faute, "SafetyNet": filet, "Artist": artiste, "AuraBubble": bulle_aura, "AuraStorm": tempete}

def svg(dessin):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="600" height="400" viewBox="0 0 600 400"><defs>{DEFS}</defs>'
            f'{dessin()}</svg>')

A_FAIRE = {nom: svg(d) for nom, d in DESSINS.items() if len(sys.argv) < 2 or nom in sys.argv[1:]}

PAGE = """<!doctype html><meta charset="utf-8"><body style="background:#26223c;color:#fff"><script>
const charger = async src => { const i = new Image(); i.src = src; await i.decode(); return i; };
(async () => { const bord = await charger("/Shockwave.png");
for (const [nom, svg] of Object.entries(DESSINS)) {
  const image = await charger(URL.createObjectURL(new Blob([svg], {type: "image/svg+xml"})));
  const c = document.createElement("canvas"); c.width = 600; c.height = 400; const d = c.getContext("2d"); d.drawImage(image, 0, 0);
  d.globalCompositeOperation = "destination-in"; d.drawImage(bord, 0, 0);
  document.body.append(c);
  await fetch("/" + nom, {method: "POST", body: await new Promise(r => c.toBlob(r, "image/png"))});
} document.title = "fini"; })()</script>""".replace("DESSINS", json.dumps(A_FAIRE).replace("</", "<\\/"))

class Serveur(BaseHTTPRequestHandler):
    def repondre(self, corps, genre="text/html; charset=utf-8"):
        self.send_response(200)
        self.send_header("Content-Type", genre)
        self.send_header("Content-Length", str(len(corps)))
        self.end_headers()
        self.wfile.write(corps)

    def do_GET(self):
        if self.path == "/Shockwave.png":
            with open(os.path.join(ICI, "Shockwave.png"), "rb") as f:
                return self.repondre(f.read(), "image/png")
        self.repondre(PAGE.encode())

    def do_POST(self):
        nom = self.path[1:]
        image = self.rfile.read(int(self.headers["Content-Length"]))
        if nom in A_FAIRE and image.startswith(b"\x89PNG"):
            with open(os.path.join(ICI, nom + ".png"), "wb") as f:
                f.write(image)
            RESTE.discard(nom)
            print(nom, flush=True)
        self.repondre(b"")

RESTE = set(A_FAIRE)
serveur = HTTPServer(("127.0.0.1", 8765), Serveur)
while RESTE:
    serveur.handle_request()
