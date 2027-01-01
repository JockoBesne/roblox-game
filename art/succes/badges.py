# Badges Roblox (#249) : les médailles du jeu sur un fond rond coloré, une image 512 x 512 par succès, dans badges/.
# python -X utf8 badges.py : demande Pillow, et Edge ou Chrome. Difficulté, pastille et couleurs sont lues dans le code du jeu.
import io, math, os, re, subprocess, tempfile
from PIL import Image
from exporter import CADRES, DESSINS, DEFS, INK, ici, k, nav

# Ordre de création : 5 par jour (voir BadgeIds)
BADGES='NPC LockedIn FinalBoss MainCharacter VampireSlayer IntoTheWoods CityLights Gladiator IntoTheFire FirstFigure OnFire AuraFarmer Combo100 Jackpot Wins10'.split()
CADRE={'Bronze':(0,9),'Silver':(1,10),'Gold':(2,9),'Aura':(3,9)} # cadre et fond, comme LOOKS dans Badge
COTE=512
RAYONS=[(math.cos(a),math.sin(a),math.cos(a+.26),math.sin(a+.26)) for a in (n*math.pi/6 for n in range(12))]
lire=lambda chemin:open(os.path.join(ici,'..','..','src',*chemin.split('/')),encoding='utf8').read()
couleurs={i:(a,b) for i,a,b in re.findall(r'\{ "(\w+)", "(\w{6})", "(\w{6})", "\w+" \}',lire('client/Controllers/Badge.luau'))}
fiches={re.match(r'"(\w+)"',b)[1]:b for b in lire('shared/Achievements.luau').split('\n\t\tid = ')[1:]}
champ=lambda i,nom:(re.search(r'\n\t\t'+nom+r' = "([^"]*)"',fiches[i]) or [0,''])[1]
fonce=lambda c,q:'#'+''.join(f'{int(int(c[j:j+2],16)*q):02x}' for j in (0,2,4))

def badge(i):
    rang=champ(i,'tier'); cadre,fond=CADRE[rang]; clair,sombre=couleurs[i]; aura=rang=='Aura'; texte=champ(i,'badge')
    rayons=''.join(f'<path d="M50 50L{50+90*c:.1f} {50+90*s:.1f}L{50+90*c2:.1f} {50+90*s2:.1f}z" fill="#fff" opacity=".09"/>' for c,s,c2,s2 in RAYONS)
    o=f'''<defs><radialGradient id="f{i}"><stop offset="0" stop-color="#{sombre}"/><stop offset="1" stop-color="{fonce(sombre,.3)}"/></radialGradient>
<linearGradient id="c{i}" x2="0" y2="1"><stop offset="0" stop-color="#{clair}"/><stop offset="1" stop-color="#{sombre}"/></linearGradient></defs>
<rect width="100" height="100" fill="url(#f{i})"/>{rayons}'''
    t=.63 if aura else .72 if rang=='Gold' else .76 # les ailes et les lauriers dépassent : rien hors du rond
    o+=f'<g transform="translate({50-50*t} {50-50*t}) scale({t})">{CADRES[cadre]}{CADRES[fond].replace("url(#fond)",f"url(#c{i})")}'
    d=.48 # le dessin, un peu plus haut quand il y a une pastille
    o+=f'<g transform="translate({50-50*d} {(46 if texte else 50)-50*d}) scale({d})">{DESSINS[i]}</g></g>'
    if texte:
        l=13+6.5*len(texte); y=79
        o+=f'<rect x="{50-l/2}" y="{y-7.5}" width="{l}" height="15" rx="7.5" fill="#fff" {k(2.5)}/><text x="50" y="{y+4.3}" text-anchor="middle" font-family="Segoe UI Black,Arial Black" font-size="12" fill="{INK}">{texte}</text>'
    return o

if __name__=='__main__':
    L,H=5*COTE,3*COTE
    page=''.join(f'<svg x="{n%5*COTE}" y="{n//5*COTE}" width="{COTE}" height="{COTE}" viewBox="0 0 100 100">{badge(i)}</svg>' for n,i in enumerate(BADGES))
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        html=os.path.join(tmp,'p.html'); png=os.path.join(tmp,'p.png')
        open(html,'w',encoding='utf8').write(f'<meta charset="utf8"><body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="{L}" height="{H}" style="display:block">{DEFS}{page}</svg>')
        subprocess.run([nav,'--headless=new','--disable-gpu','--hide-scrollbars',f'--user-data-dir={tmp}/u',f'--window-size={L},{H}',f'--screenshot={png}','file:///'+html.replace('\\','/')],timeout=60,check=True)
        planche=Image.open(io.BytesIO(open(png,'rb').read())).convert('RGB')
    assert planche.size==(L,H),planche.size
    os.makedirs(os.path.join(ici,'badges'),exist_ok=True)
    for n,i in enumerate(BADGES):
        x,y=n%5*COTE,n//5*COTE
        planche.crop((x,y,x+COTE,y+COTE)).save(os.path.join(ici,'badges',i+'.png'),optimize=True)
