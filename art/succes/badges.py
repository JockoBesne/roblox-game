# Badges Roblox (#249) : une image 512 x 512 par succès, dans badges/. Mêmes sujets, couleurs et difficultés que les médailles du
# jeu (exporter.py), redessinés en formes douces avec du volume : Roblox les montre en grand et sans animation.
# python -X utf8 badges.py : demande Pillow, et Edge ou Chrome. Difficulté, pastille et couleurs sont lues dans le code du jeu.
import io, math, os, re, subprocess, tempfile
from PIL import Image
from exporter import ici, nav

# Ordre de création : 5 par jour (voir BadgeIds)
BADGES='NPC LockedIn FinalBoss MainCharacter VampireSlayer IntoTheWoods CityLights Gladiator IntoTheFire FirstFigure OnFire AuraFarmer Combo100 Jackpot Wins10'.split()
COTE=512
lire=lambda chemin:open(os.path.join(ici,'..','..','src',*chemin.split('/')),encoding='utf8').read()
couleurs={i:('#'+a,'#'+b) for i,a,b in re.findall(r'\{ "(\w+)", "(\w{6})", "(\w{6})", "\w+" \}',lire('client/Controllers/Badge.luau'))}
fiches={re.match(r'"(\w+)"',b)[1]:b for b in lire('shared/Achievements.luau').split('\n\t\tid = ')[1:]}
champ=lambda i,nom:(re.search(r'\n\t\t'+nom+r' = "([^"]*)"',fiches[i]) or [0,''])[1]
def mix(a,b,q): return '#'+''.join(f'{round(int(a[j:j+2],16)*(1-q)+int(b[j:j+2],16)*q):02x}' for j in (1,3,5))
fonce=lambda c,q:mix(c,'#0a0418',q)
clair=lambda c,q:mix(c,'#ffffff',q)

# ---- Matière : dégradés, et un filtre qui gonfle la forme (reflet en haut à gauche, ombre en bas, ombre portée)
DEGRADES={}
def deg(*c,rond=False):
    nom='d'+''.join(x[1:] for x in c)+('r' if rond else '')
    arrets=''.join(f'<stop offset="{i/(len(c)-1):.2f}" stop-color="{x}"/>' for i,x in enumerate(c))
    DEGRADES[nom]=f'<radialGradient id="{nom}" cx=".4" cy=".3" r=".8">{arrets}</radialGradient>' if rond else f'<linearGradient id="{nom}" x1=".25" x2=".7" y2="1">{arrets}</linearGradient>'
    return f'url(#{nom})'
def relief(nom,flou,haut,force,ombre): return f'''<filter id="{nom}" x="-30%" y="-30%" width="160%" height="170%" color-interpolation-filters="sRGB">
<feGaussianBlur in="SourceAlpha" stdDeviation="{flou}" result="b"/>
<feSpecularLighting in="b" surfaceScale="{haut}" specularConstant="{force}" specularExponent="26" lighting-color="#fff" result="s"><feDistantLight azimuth="238" elevation="48"/></feSpecularLighting>
<feComposite in="s" in2="SourceAlpha" operator="in" result="s"/>
<feOffset in="b" dx="{-flou*.9}" dy="{-flou*1.5}" result="o"/><feComposite in="SourceAlpha" in2="o" operator="out" result="o"/>
<feFlood flood-color="#1a0836" flood-opacity=".5"/><feComposite in2="o" operator="in" result="o"/>
<feGaussianBlur in="SourceAlpha" stdDeviation="{ombre}"/><feOffset dy="{ombre*1.3}"/><feColorMatrix values="0 0 0 0 .05 0 0 0 0 0 0 0 0 0 .12 0 0 0 .6 0" result="p"/>
<feMerge><feMergeNode in="p"/><feMergeNode in="SourceGraphic"/><feMergeNode in="o"/><feMergeNode in="s"/></feMerge></filter>'''
DEFS=relief('gros',2.2,11,.75,1.6)+relief('fin',1,6,.6,.9)+''.join(f'<filter id="flou{n}" x="-90%" y="-90%" width="280%" height="280%"><feGaussianBlur stdDeviation="{n}"/></filter>' for n in (1,2,4,7))
def v(d,c,f='gros'): return f'<path d="{d}" fill="{c}" filter="url(#{f})"/>'
def trait(d,c,w,f='fin'): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" filter="url(#{f})"/>'
def plat(d,c,o=1): return f'<path d="{d}" fill="{c}" opacity="{o}"/>'
def fil(d,c='#fff',w=3,o=1,flou=0): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" opacity="{o}"'+(f' filter="url(#flou{flou})"' if flou else '')+'/>'
def bulle(x,y,r,c,f='gros'): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}" filter="url(#{f})"/>'
def halo(x,y,rx,ry,c,o,n): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{c}" opacity="{o}" filter="url(#flou{n})"/>'
def g(d,x=0,y=0,s=1): return f'<g transform="translate({x} {y}) scale({s})">{d}</g>'
def miroir(d): return d+f'<g transform="translate(100 0) scale(-1 1)">{d}</g>'
def eclat(x,y,r,c='#fff'): # étincelle à quatre branches courbes
    q=r*.12
    return halo(x,y,r*.5,r*.5,c,.7,1)+plat(f'M{x} {y-r}Q{x+q} {y-q} {x+r} {y}Q{x+q} {y+q} {x} {y+r}Q{x-q} {y+q} {x-r} {y}Q{x-q} {y-q} {x} {y-r}z',c)
def etoile(x,y,r,c): # pointes arrondies par un gros trait
    P=' '.join(f'{x+q*math.sin(n*math.pi/5):.1f},{y-q*math.cos(n*math.pi/5):.1f}' for n in range(10) for q in [r*(.56 if n%2 else 1)])
    return f'<polygon points="{P}" fill="{c}" stroke="{c}" stroke-width="{r*.38}" stroke-linejoin="round" filter="url(#fin)"/>'
def onde(n,r,a): # rond aux bords ondulés : n vagues douces
    return 'M'+'L'.join(f'{50+(r+a*math.cos(n*t))*math.sin(t):.2f} {50-(r+a*math.cos(n*t))*math.cos(t):.2f}' for t in (i*math.pi/180 for i in range(0,360,2)))+'z'

# ---- Dessins, dans un carré de 100
OR=('#fff6b8','#ffc933','#e8801a')
FLAMME='M53 5C58 23 85 35 85 62C85 82 69 95 50 95S15 82 15 62C15 48 24 42 28 31C29 27 33 27 35 31C37 34 38 37 39 41C47 33 50 20 47 7C47 2 52 1 53 5z'
def flamme(a,b,c): return halo(50,62,38,36,b[0],.55,7)+v(FLAMME,deg(*a))+g(plat(FLAMME,deg(*b)),19.5,33,.61)+g(plat(FLAMME,deg(*c)),32,58,.36)
def etage(y,l,h,c): # un étage de sapin, bas en festons
    d=f'M50 {y}C55 {y} 56 {y+h*.35} {50+l*.62} {y+h*.62}C{50+l*.8} {y+h*.74} {50+l} {y+h*.78} {50+l} {y+h*.9}C{50+l} {y+h*1.06} {50+l*.72} {y+h*1.08} {50+l*.55} {y+h*.98}C{50+l*.4} {y+h*1.14} {50+l*.14} {y+h*1.14} 50 {y+h}'
    d+=f'C{50-l*.14} {y+h*1.14} {50-l*.4} {y+h*1.14} {50-l*.55} {y+h*.98}C{50-l*.72} {y+h*1.08} {50-l} {y+h*1.06} {50-l} {y+h*.9}C{50-l} {y+h*.78} {50-l*.8} {y+h*.74} {50-l*.62} {y+h*.62}C44 {y+h*.35} 45 {y} 50 {y}z'
    return v(d,c)
def carte(r,x,y,c,d=''): return f'<g transform="translate({x} {y}) rotate({r} 50 90)"><rect x="27" y="14" width="46" height="68" rx="11" fill="{deg(*c)}" filter="url(#gros)"/><rect x="32" y="19" width="36" height="58" rx="7" fill="none" stroke="#fff" stroke-width="1.6" opacity=".55"/>{d}</g>'
def tour(d,c,fen): return v(d,deg(*c))+''.join(halo(x,y,3.4,4,'#ffe96b',.7,1)+f'<rect x="{x-2.6}" y="{y-3.2}" width="5.2" height="6.4" rx="2.4" fill="#fff3a0"/>' for x,y in fen)
BLEU=('#8fd0ff','#2f86f5','#1c55c8')

DESSINS={
'NPC':v('M50 11C79 11 88 21 88 50S79 89 50 89 12 79 12 50 21 11 50 11z',deg('#ffffff','#cdd5e8','#8b93b5'))
 +miroir('<rect x="29" y="38" width="10.5" height="19" rx="5.2" fill="#2b2a4a"/>')+'<circle cx="32.5" cy="43" r="2.3" fill="#fff"/><circle cx="63.7" cy="43" r="2.3" fill="#fff"/>'+fil('M38 71C45 72.5 55 72.5 62 71','#2b2a4a',5.5),
'LockedIn':v('M6 79C4 44 24 12 58 12C80 12 94 27 92 44C91 51 86 51 83 45C77 36 66 37 62 45C57 56 68 65 88 66C95 66 97 70 97 76C97 85 92 89 84 89H16C9 89 6 86 6 79z',deg('#a5f0ff','#2f9bff','#1750c8'))
 +fil('M17 78C18 52 32 29 55 25M31 79C32 62 40 47 50 41M46 80C47 72 49 66 52 61','#d9f8ff',4.5,.75)
 +'<g filter="url(#fin)" fill="#fff">'+''.join(f'<circle cx="{x}" cy="{y}" r="{r}"/>' for x,y,r in ((55,15,5.5),(64,15,7),(74,18,7.5),(83,26,7.5),(88,36,6.5),(87,45,5)))+'</g>'
 +bulle(80,56,3,'#e6fbff','fin')+bulle(95,54,2.2,'#e6fbff','fin'),
'FinalBoss':miroir(v('M30 34C14 32 4 20 6 5C7 1 11 1 13 5C18 15 26 19 38 20C44 22 38 35 30 34z',deg('#ff9a8a','#f0304a','#8a0f2c')))
 +v('M50 17C75 17 88 33 87 52C86 63 80 67 75 70C72 72 73 76 73 80C73 88 67 92 60 92H40C33 92 27 88 27 80C27 76 28 72 25 70C20 67 14 63 13 52C12 33 25 17 50 17z',deg('#ffffff','#f4eef8','#b3a4c8'))
 +miroir(plat('M23 47C31 48 41 52 45 57C46 66 39 71 32 69C25 67 21 57 23 47z','#3a0820')+halo(34,60,7,6,'#ff2a3a',.9,1)+plat('M28 54C33 55 38 57 41 60C40 65 36 66 33 65C30 63 28 59 28 54z',deg('#ffd23d','#ff3a2e')))
 +plat('M50 65C52 68 56 72 54 75C52 77 51 75 50 74C49 75 48 77 46 75C44 72 48 68 50 65z','#3a0820')+fil('M41 82V90M50 82V91M59 82V90','#6b5580',3),
'MainCharacter':miroir(trait('M26 23C10 20 8 44 32 50',deg(*OR),8))+v('M26 13H74C78 13 80 16 80 20C80 43 69 58 57 61C55 67 57 72 63 76H37C43 72 45 67 43 61C31 58 20 43 20 20C20 16 22 13 26 13z',deg(*OR))
 +'<ellipse cx="50" cy="17" rx="27" ry="4.5" fill="#b8610f"/><ellipse cx="50" cy="18" rx="23" ry="2.8" fill="#ffdf70"/>'
 +v('M33 74H67C74 74 77 79 77 85C77 91 73 93 68 93H32C27 93 23 91 23 85C23 79 26 74 33 74z',deg('#c79bff','#8a45f0','#4f1db0'))+etoile(50,39,10,'#fffdf0')+fil('M29 27C30 38 34 46 39 51','#fff',3.5,.7),
'VampireSlayer':v('M4 37C14 17 36 12 50 22C64 12 86 17 96 37C98 41 96 45 93 49C83 68 68 77 50 77S17 68 7 49C4 45 2 41 4 37z',deg('#ff8a96','#e8203e','#8c0a28'))
 +plat('M14 40C28 31 40 31 50 35C60 31 72 31 86 40C78 57 66 65 50 65S22 57 14 40z','#2c0414')+plat('M34 61C42 54 58 54 66 61C56 66 44 66 34 61z','#ff6a86')
 +v('M17 39C30 31 41 31 50 35C59 31 70 31 83 39C81 45 77 48 72 48C71 58 69 66 65 72C61 66 58 58 57 50C52 52 48 52 43 50C42 58 39 66 35 72C31 66 29 58 28 48C23 48 19 45 17 39z',deg('#ffffff','#fff6f2','#d8c4d2'),'fin')
 +v('M35 78C38 84 41 87 41 91C41 95 38 97 35 97S29 95 29 91C29 87 32 84 35 78z',deg('#ff7a8a','#d0102e'),'fin')+fil('M17 32C25 24 34 22 42 25','#fff',3.5,.7),
'IntoTheWoods':v('M43 72H57C57 82 58 87 61 92C62 95 60 96 57 96H43C40 96 38 95 39 92C42 87 43 82 43 72z',deg('#d9965a','#8a4a22'))
 +etage(42,38,38,deg('#8df08a','#35c25c','#128046'))+etage(22,31,33,deg('#b0f98e','#4dd868','#1d9a50'))+etage(3,23,28,deg('#e6ffb8','#7cec74','#2db458'))+fil('M43 20C41 25 38 28 35 30','#fff',3,.7),
'CityLights':halo(66,28,22,22,'#ff9af0',.45,4)+bulle(74,23,12,deg('#fffbe0','#ffe08a','#ffb35a',rond=True))
 +tour('M10 92V55C10 46 16 42 24 42S38 46 38 55V92z',('#9fb4ff','#5a5cf0','#3420a8'),((19,56),(29,56),(19,69),(29,69)))+tour('M62 92V50C62 42 70 40 78 43C86 45 90 50 90 57V92z',('#8ff0ff','#2f9bff','#1f45c0'),((71,55),(81,57),(71,68),(81,70)))
 +tour('M34 92V34C34 22 41 18 46 12C48 9 48 4 50 4S52 9 54 12C59 18 66 22 66 34V92z',('#ffc0f4','#ff5ad0','#a324c4'),((44,34),(56,34),(44,47),(56,47),(44,60),(56,60)))
 +v('M4 90C4 80 16 77 28 79C42 72 60 73 72 79C86 76 96 81 96 90C96 95 92 96 88 96H12C8 96 4 95 4 90z',deg('#8a6af0','#45219e','#260c6c')),
'Gladiator':v('M50 2C78 0 97 16 97 41C97 49 90 51 86 44C79 29 67 22 50 22S21 29 14 44C10 51 3 49 3 41C3 16 22 0 50 2z',deg('#ff9a8a','#ee2f42','#8f0f2e'))+fil('M50 6V18M36 7L39 19M64 7L61 19M23 13L29 24M77 13L71 24M13 23L20 32M87 23L80 32','#7d0c28',2.2,.55)
 +v('M50 15C76 15 87 35 86 58C86 76 82 88 71 94C65 97 60 93 60 87C60 78 58 72 50 72S40 78 40 87C40 93 35 97 29 94C18 88 14 76 14 58C13 35 24 15 50 15z',deg(*OR))
 +miroir(plat('M22 51C30 45 42 48 45 57C39 64 26 62 22 51z','#3a1208'))+plat('M46.5 60C47 56 53 56 53.5 60L57 74C55 79 45 79 43 74z','#3a1208')
 +trait('M18 46C26 37 40 38 50 47C60 38 74 37 82 46',deg('#fff9d0','#ffb52b'),6)+v('M47 21C47 17 53 17 53 21V43C53 48 47 48 47 43z',deg('#fff9d0','#ffb52b'),'fin')+fil('M25 36C28 29 33 25 39 23','#fff',3.5,.75),
'IntoTheFire':halo(50,26,26,24,'#ffb52b',.7,7)+g(v(FLAMME,deg('#fff27a','#ff9d1a','#ff4a1f'))+g(plat(FLAMME,deg('#fffbe0','#ffe14d')),22,36,.55),25,-9,.5)
 +v('M4 84C22 77 28 54 36 42C41 36 59 36 64 42C72 54 78 77 96 84C100 88 97 94 90 94H10C3 94 0 88 4 84z',deg('#a06a88','#5d3450','#2c1230'))
 +v('M35 43C41 36 59 36 65 43C70 50 74 57 72 64C70 70 64 67 63 60C61 54 57 56 57 63C57 75 49 77 48 67C47 59 43 57 41 62C39 71 31 69 31 60C31 54 32 48 35 43z',deg('#fff27a','#ff8a1f','#f0321f'),'fin')
 +bulle(20,38,3.2,'#ffc53d','fin')+bulle(82,34,3.8,'#ff9d1a','fin')+bulle(76,16,2.4,'#ffe14d','fin')+bulle(26,17,2.6,'#ff9d1a','fin'),
'FirstFigure':fil('M8 66C0 40 10 16 30 6','#fff',6,.85)+fil('M17 62C12 46 16 32 24 24','#fff',3,.5)+fil('M92 34C100 58 92 80 76 92','#fff',6,.85)+fil('M83 42C88 56 84 68 79 74','#fff',3,.5)
 +miroir(trait('M43 56C33 62 29 74 29 89',deg('#ffe2c2','#f0a870'),9))
 +trait('M53 38C60 29 70 31 77 18',deg(*BLEU),16)+trait('M47 38C42 27 34 23 29 8',deg(*BLEU),16)
 +v('M38 38C38 27 62 27 62 38C62 46 60 52 60 58C60 67 40 67 40 58C40 52 38 46 38 38z',deg(*BLEU))
 +v('M68 20C66 12 72 8 79 8C87 8 91 12 89 17C87 22 70 26 68 20z',deg('#ffffff','#c3cce4'),'fin')+v('M37 11C38 2 31-3 24-3C16-3 13 2 16 7C19 12 35 18 37 11z',deg('#ffffff','#c3cce4'),'fin')
 +bulle(50,74,13,deg('#ffe9cf','#ffc592','#e0905a',rond=True))+plat('M37.500 75C38 91 62 91 62.500 75C58 81 42 81 37.500 75z','#6b3418')+fil('M45 71V73M55 71V73','#3a1c10',3),
'OnFire':flamme(('#ffc04a','#ff7a1f','#e03a12'),('#ffe96b','#ffab1f'),('#ffffff','#fff3a0')),
'AuraFarmer':flamme(('#ffb52b','#ff5a1f','#d01f2a'),('#fff06b','#ffa51f'),('#fff6b0','#ffdf4a'))
 +v('M14 52C14 48 18 47 22 47C32 46 42 47 47 50C49 51 51 51 53 50C58 47 68 46 78 47C82 47 86 48 86 52C86 65 81 73 70 73C60 73 56 67 54 59C53 56 47 56 46 59C44 67 40 73 30 73C19 73 14 65 14 52z',deg('#4a4480','#17122e','#06040f'),'fin')
 +fil('M22 53L31 65M31 52L37 60M61 53L70 65M70 52L76 60','#9fe4ff',3.4,.85)+fil('M43 83C49 87 57 86 61 80','#7a1408',4),
'Combo100':halo(50,50,44,44,'#fff3a0',.75,7)+miroir(v('M30 72C10 74 -4 58 -3 34C-3 29 1 29 4 33C8 39 13 42 18 43C14 37 13 30 15 24C16 20 20 20 22 24C26 34 32 42 40 48z',deg('#ffffff','#f3eaff','#b9a2f0')))
 +g(v(FLAMME,deg('#fff9c8','#ffce3a','#f0881a'))+g(plat(FLAMME,deg('#ffffff','#fff0a0')),21,35,.58),13,19,.74)+trait('M50 3C66 3 77 6.5 77 11S66 19 50 19 23 15.5 23 11 34 3 50 3z',deg('#ffffff','#ffe14d','#ffb01f'),5.5),
'Jackpot':carte(-20,-5,2,('#a5ecff','#3aa8ff','#1c5ad8'))+carte(20,5,2,('#ffb8ec','#f055c0','#9a24b8'))+carte(0,0,-4,OR,etoile(50,48,12,'#fffdf0'))+eclat(88,14,10)+eclat(11,22,7)+eclat(83,84,6),
'Wins10':v('M13 74C9 56 5 42 4 33C4 26 10 26 13 30C18 38 24 43 30 42C38 40 44 26 46 16C47 11 53 11 54 16C56 26 62 40 70 42C76 43 82 38 87 30C90 26 96 26 96 33C95 42 91 56 87 74z',deg(*OR))
 +v('M13 70C34 78 66 78 87 70C91 75 91 83 87 88C66 96 34 96 13 88C9 83 9 75 13 70z',deg('#ffe27a','#ffa51f','#c9640f'))+bulle(50,12,7,deg('#ffffff','#ff8aa0','#e0204a',rond=True),'fin')+bulle(6,28,5.5,deg('#ffffff','#7ad8ff','#1f78e0',rond=True),'fin')+bulle(94,28,5.5,deg('#ffffff','#7ad8ff','#1f78e0',rond=True),'fin')
 +bulle(50,83,5.5,deg('#ffc0cc','#ff3a5a','#b00c34',rond=True),'fin')+bulle(28,80.5,4,deg('#d6f6ff','#4fb8ff','#1b5cd0',rond=True),'fin')+bulle(72,80.5,4,deg('#d6f6ff','#4fb8ff','#1b5cd0',rond=True),'fin')+fil('M17 44C18 52 20 60 22 66','#fff',3.5,.7),
}

# ---- Cadres : anneau de métal poli, plus riche avec la difficulté
METAL={'Bronze':('#ffe0bd','#e39a5c','#a8572a','#e0955a','#7a3a18'),'Silver':('#ffffff','#c9d3e8','#8792b0','#eef3ff','#6a7594'),'Gold':('#fffbd0','#ffd54a','#e8921a','#ffe27a','#b8610f'),'Aura':('#e6fbff','#9fc8ff','#a76bff','#ff8ae0','#6a2fd6')}
ANNEAU={'Bronze':(1,45,0),'Silver':(6,45.5,1.8),'Gold':(1,41.5,0),'Aura':(8,45,1.7)}
def cadre(rang):
    m=deg(*METAL[rang]); o=''
    if rang=='Gold': # laurier
        for s in (-1,1):
            for n in range(6):
                a=math.radians(25+n*24); x,y=50+s*48*math.sin(a),50+48*math.cos(a)
                o+=f'<g transform="translate({x:.1f} {y:.1f}) rotate({s*(90-math.degrees(a)+38):.1f})">{v("M0 11C-8 5-7-5 0-13C7-5 8 5 0 11z",m,"fin")}</g>'
    if rang=='Aura': # ailes de plumes
        o+=miroir(''.join(v(d,deg('#ffffff','#e3d4ff','#9a72f0'),'fin') for d in ('M22 72C4 76-10 68-17 54C-18 50-14 49-11 51C0 58 12 58 24 56z','M20 60C0 60-15 48-20 30C-21 26-17 25-14 28C-4 40 10 44 24 44z','M22 48C4 44-9 30-12 10C-12 5-8 5-6 9C2 24 14 32 30 34z')))
    return o+v(onde(*ANNEAU[rang]),m)+f'<circle cx="50" cy="50" r="{35 if rang=="Gold" else 36.5}" fill="{METAL[rang][4]}" opacity=".75"/>'
def coeur(c,s,r): # verre bombé : plus clair en haut, lumière qui remonte du bas
    return f'<circle cx="50" cy="50" r="{r}" fill="{deg(mix(c,s,.3),mix(s,'#0a0418',.12),fonce(s,.55),rond=True)}"/>'+halo(50,50+r*.78,r*.55,r*.13,c,.6,2)
def verre(r): return plat(f'M{50-r*.84} {50-r*.2}C{50-r*.8} {50-r*.72} {50-r*.4} {50-r*.94} 50 {50-r*.94}S{50+r*.8} {50-r*.72} {50+r*.84} {50-r*.2}C{50+r*.5} {50-r*.46} {50-r*.5} {50-r*.46} {50-r*.84} {50-r*.2}z','#fff',.13)

def badge(i):
    rang=champ(i,'tier'); c,s=couleurs[i]; texte=champ(i,'badge'); aura=rang=='Aura'; graine=sum(map(ord,i))
    lueur='#c08aff' if aura else c
    # fond : nuit colorée, volutes d'aura floues et poussières de lumière
    o=f'<rect width="100" height="100" fill="{deg(s,fonce(s,.6),fonce(s,.88),rond=True)}"/>'+halo(50,50,37,37,lueur,.6,7)
    for n in range(7):
        o+=f'<g transform="rotate({n*360/7+graine%50:.0f} 50 50)">{fil("M46 15C60 13 74 5 78-8",lueur,6,.5,4)}{fil("M46 12C58 10 66 5 70-3",clair(lueur,.4),2.5,.45,2)}</g>'
    for n in range(9):
        a=math.radians(n*40+graine%37); q=42+n*17%5
        o+=f'<circle cx="{50+q*math.cos(a):.1f}" cy="{50+q*math.sin(a):.1f}" r="{.45+n%3*.25}" fill="#fff" opacity=".8"/>'
    t={'Aura':.66,'Gold':.77}.get(rang,.84); r=33 if rang=='Gold' else 34.5 # ailes et lauriers dépassent : rien hors du rond
    d=.5 if i=='Combo100' else .56
    o+=f'<g transform="translate({50-50*t} {50-50*t}) scale({t})">{cadre(rang)}{coeur(c,s,r)}<g transform="translate({50-50*d} {(47 if texte else 50)-50*d}) scale({d})">{DESSINS[i]}</g>{verre(r)}</g>'
    if texte:
        l=12+5.6*len(texte); y=82
        o+=f'<rect x="{50-l/2}" y="{y-7}" width="{l}" height="14" rx="7" fill="{deg(*METAL[rang])}" filter="url(#fin)"/><rect x="{50-l/2+1.5}" y="{y-5.5}" width="{l-3}" height="11" rx="5.5" fill="{deg(fonce(s,.45),fonce(s,.75))}"/>'
        o+=f'<text x="50" y="{y+3.4}" text-anchor="middle" font-family="Arial Rounded MT Bold,Segoe UI Black" font-size="9.5" fill="#fff">{texte}</text>'
    if aura: o+=eclat(25,20,5.5)+eclat(79,72,4)+eclat(76,17,3)
    elif rang=='Gold': o+=eclat(50,9,5)+eclat(60,12.5,2.8)
    return o

if __name__=='__main__':
    L,H=5*COTE,3*COTE
    page=''.join(f'<svg x="{n%5*COTE}" y="{n//5*COTE}" width="{COTE}" height="{COTE}" viewBox="0 0 100 100">{badge(i)}</svg>' for n,i in enumerate(BADGES))
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        html=os.path.join(tmp,'p.html'); png=os.path.join(tmp,'p.png')
        open(html,'w',encoding='utf8').write(f'<meta charset="utf8"><body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="{L}" height="{H}" style="display:block"><defs>{DEFS}{"".join(DEGRADES.values())}</defs>{page}</svg>')
        # dessinée en double puis réduite : bords lisses
        subprocess.run([nav,'--headless=new','--disable-gpu','--hide-scrollbars','--force-device-scale-factor=2',f'--user-data-dir={tmp}/u',f'--window-size={L},{H}',f'--screenshot={png}','file:///'+html.replace('\\','/')],timeout=90,check=True,capture_output=True)
        planche=Image.open(io.BytesIO(open(png,'rb').read())).convert('RGB')
    assert planche.size==(2*L,2*H),planche.size
    os.makedirs(os.path.join(ici,'badges'),exist_ok=True)
    for n,i in enumerate(BADGES):
        x,y=n%5*COTE*2,n//5*COTE*2
        planche.crop((x,y,x+2*COTE,y+2*COTE)).resize((COTE,COTE),Image.LANCZOS).save(os.path.join(ici,'badges',i+'.png'),optimize=True)
