# Médailles des succès (Controllers/Badge) : la forme du cadre dit la difficulté, chaque succès a son dessin.
# python exporter.py -> cadres.png (4 x 3 cases de 256 px), dessins.png (8 x 8 cases de 128 px) et caches.png (8 x 4 cases de
# 128 px : trophées cachés, cadenas, icônes des menus), à publier sur Roblox au nom du groupe. Demande Edge ou Chrome.
# Ordre des cases : CADRES, DESSINS et CACHES ci-dessous, les mêmes que FRAMES et MEDALS dans Badge.
import math, os, subprocess, tempfile
INK='#1b1030' # Cartoon.INK
def k(w=6): return f'stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'
def poly(n,r,r2=None,rot=-90,cx=50,cy=50): # polygone à n côtés, ou étoile à n branches si r2
    m=n*(2 if r2 else 1); P=[]
    for i in range(m):
        a=math.radians(rot+360*i/m); q=r2 if r2 and i%2 else r
        P.append(f'{cx+q*math.cos(a):.1f} {cy+q*math.sin(a):.1f}')
    return 'M'+'L'.join(P)+'z'
def p(d,c,w=6): return f'<path d="{d}" fill="{c}" {k(w)}/>'
def f(d,c): return f'<path d="{d}" fill="{c}"/>'
def l(d,c='#fff',w=5): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def rond(x,y,r,c,w=6): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}" '+(k(w) if w else '')+'/>'
def boite(x,y,a,b,r,c,w=6): return f'<rect x="{x}" y="{y}" width="{a}" height="{b}" rx="{r}" fill="{c}" '+(k(w) if w else '')+'/>'
def g(d,x=0,y=0,s=1,r=0): return f'<g transform="translate({x} {y}) scale({s}) rotate({r} 50 50)">{d}</g>'
def bras(d,c,w=11): return l(d,INK,w+10)+l(d,c,w) # membre ou trait épais avec contour
def eclat(x,y,r,c='#fff',w=0): return p(poly(4,r,r*.3,cx=x,cy=y),c,w) if w else f(poly(4,r,r*.3,cx=x,cy=y),c)

# ---- Cadres
DEFS='''<defs>
<linearGradient id="bronze" x2="1" y2="1"><stop offset="0" stop-color="#ffc08a"/><stop offset=".5" stop-color="#c9713a"/><stop offset="1" stop-color="#8a4420"/></linearGradient>
<linearGradient id="argent" x2="1" y2="1"><stop offset="0" stop-color="#fff"/><stop offset=".45" stop-color="#aeb8cf"/><stop offset=".55" stop-color="#eef2fb"/><stop offset="1" stop-color="#7d88a3"/></linearGradient>
<linearGradient id="or" x2="0" y2="1"><stop offset="0" stop-color="#fff27a"/><stop offset="1" stop-color="#ffa51f"/></linearGradient>
<linearGradient id="cristal" x2="1" y2="1"><stop offset="0" stop-color="#9ff3ff"/><stop offset=".35" stop-color="#b77bff"/><stop offset=".7" stop-color="#ff6fd0"/><stop offset="1" stop-color="#7a3fe0"/></linearGradient>
<linearGradient id="nuit" x2="0" y2="1"><stop offset="0" stop-color="#7a6bb0"/><stop offset="1" stop-color="#2b2055"/></linearGradient>
<linearGradient id="gris" x2="1" y2="1"><stop offset="0" stop-color="#8d86b0"/><stop offset="1" stop-color="#4d466f"/></linearGradient>
<linearGradient id="arc" x2="1"><stop offset="0" stop-color="#ff5a7d"/><stop offset=".25" stop-color="#ffb52b"/><stop offset=".5" stop-color="#7dea5a"/><stop offset=".75" stop-color="#4fc3ff"/><stop offset="1" stop-color="#b77bff"/></linearGradient>
<radialGradient id="fond"><stop offset="0" stop-color="#fff"/><stop offset=".6" stop-color="#f6f6f6"/><stop offset="1" stop-color="#cfcfcf"/></radialGradient>
</defs>'''
def bronze(m,clou,bord): return rond(50,50,44,f'url(#{m})',4)+''.join(f'<circle cx="{50+38*math.cos(i*math.pi/4):.1f}" cy="{50+38*math.sin(i*math.pi/4):.1f}" r="3" fill="{clou}" stroke="{bord}" stroke-width="1.5"/>' for i in range(8))
def argent(m,c): return p(poly(6,50),f'url(#{m})',4)+f'<path d="{poly(6,45)}" fill="none" stroke="{c}" stroke-width="2" opacity=".8"/>'
def laurier(m,c,filet):
    o=''
    for s in (-1,1):
        for i in range(6):
            a=20+i*24; x=50+s*48*math.sin(math.radians(a)); y=50+48*math.cos(math.radians(a))
            o+=f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="5.5" ry="11" transform="rotate({s*(90-a)+s*16} {x:.1f} {y:.1f})" fill="{c}" {k(2.8)}/>'
    return o+rond(50,50,40,f'url(#{m})',4)+f'<circle cx="50" cy="50" r="36" fill="none" stroke="{filet}" stroke-width="2"/>'
def cristal(m,aile,nerf,facette):
    o=''
    for s in (1,-1):
        o+=f'<g transform="translate({0 if s==1 else 100} 0) scale({s} 1)"><path d="M20 62C2 62-14 46-18 24C-6 34 0 34 6 34C-2 26-6 18-6 8C6 22 20 24 30 30z" fill="{aile}" {k(3.5)}/>{l("M18 54C8 52-4 44-9 35M22 42C14 38 6 30 2 22",nerf,3)}</g>'
    return o+p(poly(8,52,43),f'url(#{m})',4)+''.join(f'<path d="M50 50L{50+47*math.cos(math.radians(a)):.1f} {50+47*math.sin(math.radians(a)):.1f}" stroke="{facette}" stroke-width="1.5" opacity=".55"/>' for a in range(0,360,45))
CADRES=[bronze('bronze','#ffd9b0','#6a3013'),argent('argent','#fff'),laurier('or','#ffd22e','#fffbd6'),cristal('cristal','#efe2ff','#b77bff','#fff'),
 bronze('gris','#a9a2c9','#3a3358'),argent('gris','#a9a2c9'),laurier('gris','#6d6694','#a9a2c9'),cristal('gris','#7a739f','#5a5380','#a9a2c9'),
 p(poly(8,47,rot=-67.5),'url(#nuit)',4),rond(50,50,32,'url(#fond)',4),p(poly(6,37),'url(#fond)',4),p(poly(8,36,rot=-67.5),'url(#fond)',4)]
LARGES={3,7} # ailes : vues d'un peu plus loin (voir AURA_SCALE dans Badge)

# ---- Morceaux réutilisés
def fl(a,b,c,w=6): return p('M52 6c4 18 30 26 30 54 0 20-14 33-32 33S18 80 18 61c0-14 9-20 12-32 7 4 9 9 10 15 9-9 14-22 12-38z',a,w)+f('M51 38c3 12 19 17 19 32 0 11-8 17-19 17s-19-7-19-18c0-8 6-12 8-19 5 2 6 5 7 9 4-5 6-12 4-21z',b)+f('M51 62c2 6 9 9 9 15 0 6-4 9-9 9s-10-3-10-9c0-4 4-7 5-10 2 1 3 2 3 4z',c)
def fl3(a,b,c): return g(fl(a,b,c,8),-13,30,.68)+g(fl(a,b,c,8),45,30,.68)+g(fl(a,b,c),-2,-3,1.04)
def vague(a,b): return p('M4 84C4 40 26 12 58 12C82 12 94 30 90 46C84 34 70 32 62 42C56 52 64 66 96 66V88H4z',a)+l('M18 76C20 48 34 26 56 24M34 78C36 60 40 48 48 42',b,6)+p('M60 12C82 10 96 28 90 46C86 38 80 35 74 35C76 26 70 18 60 12z','#fff',4)
def etoile(c='#ffd22e',h='#fff3a8'): return p('M50 7l13 27 30 4-22 21 6 30-27-15-27 15 6-30L7 38l30-4z',c)+l('M48 18L39 38l-21 3',h,6)
def coeur(c='#ff4a5e',h='#ffb1ba'): return p('M50 88C-6 52 8 12 32 14c11 1 18 12 18 12s7-11 18-12c24-2 38 38-18 74z',c)+f'<ellipse cx="29" cy="32" rx="8" ry="11" transform="rotate(35 29 32)" fill="{h}"/>'
def couronne(): return p('M12 76L5 26L30 46L50 10L70 46L95 26L88 76z','#ffd22e')+p('M12 76h76v14H12z','#ff9d1a')+rond(50,60,8,'#ff4a5e',3)+rond(26,62,5,'#4fc3ff',3)+rond(74,62,5,'#4fc3ff',3)
def carte(c,r=0,x=0,y=0,d=''): return f'<g transform="rotate({r} {50+x} {50+y}) translate({x} {y})">{boite(29,17,42,64,8,c)}{d}</g>'
def balle(x=50,y=50,s=1): return f'<g transform="translate({x} {y}) scale({s})">{rond(0,0,36,"#ff4a4a")}{l("M-20-18C-8-30 8-30 14-26","#ffb0a8",7)}{l("M-34 8C-10 22 16 20 35 2",INK,4)}</g>'
def ailes(c,n): return ''.join(f'<g transform="translate({0 if s==1 else 100} 0) scale({s} 1)">{p("M44 70C20 76 2 58 2 22C10 32 18 34 26 34C24 26 24 20 26 12C34 26 44 32 48 40z",c)}{l("M38 60C24 60 14 50 11 40M40 48C34 46 30 40 29 34",n,5)}</g>' for s in (1,-1))
INFINI='M50 50C38 30 12 30 12 50S38 70 50 50S88 30 88 50S62 70 50 50'
def bouclier(c): return p('M50 6C62 16 76 19 90 18C92 56 78 82 50 95C22 82 8 56 10 18C24 19 38 16 50 6z',c)
def lunettes(y): return p(f'M14 {y}H86L82 {y+18}C80 {y+27} 60 {y+27} 57 {y+16}L53 {y+8}H47L43 {y+16}C40 {y+27} 20 {y+27} 18 {y+18}z',INK,3)+l(f'M25 {y+7}L33 {y+15}M64 {y+7}L72 {y+15}','#8fdcff',5)
def bonhomme(corps,membres,tete,c='#2a7de0'): return ''.join(bras(m,c) for m in membres)+bras(corps,c,15)+rond(*tete,13,'#ffd0a1',5)
def baskets(c,s): return p('M8 66C8 50 12 38 16 28C24 36 34 34 38 26C48 44 62 50 80 54C92 57 95 64 94 74H8z',c)+p('M6 74H95C95 84 90 87 84 87H14C8 87 6 82 6 74z','#fff')+l('M44 42L54 34M54 49L63 41',s,6)+l('M18 62C30 64 40 62 48 58',s,6)
def bombe(): return bras('M62 26C64 12 76 8 84 16','#c98a4e',5)+rond(46,58,34,'#4a4470')+boite(50,18,22,16,4,'#8d86b0',5)+l('M24 52C26 42 32 36 40 34','#b9b2e0',7)+eclat(87,16,15,'#ffd22e',4)

DESSINS={
# Vagues
'Wave5':g(vague('#5fd8ff','#e2faff'),8,10,.84),
'LockedIn':vague('#2f8cff','#a8d4ff'),
'Wave15':g(vague('#0f9c94','#0f9c94'),14,-10,.9)+g(vague('#25d6b0','#c4fff0'),-4,12,.92),
'BuiltDifferent':g(vague('#5a1fb0','#5a1fb0'),14,-10,.9)+g(vague('#a45bff','#ecd6ff'),-4,12,.92),
'FinalBoss':p('M24 40C10 36 4 22 8 6C16 18 26 20 36 20zM76 40C90 36 96 22 92 6C84 18 74 20 64 20z','#ff4a5e')+p('M50 16C76 16 86 34 84 52C83 62 76 66 72 70V88H28V70C24 66 17 62 16 52C14 34 24 16 50 16z','#fff')+p('M26 46L44 54C44 66 28 66 26 58zM74 46L56 54C56 66 72 66 74 58z','#ff3040',4)+l('M42 78V88M58 78V88M50 78V88',INK,5)+f('M50 62l5 9H45z',INK),
# Combo
'OnFire':g(fl('#ff8a2e','#ffc53d','#fff6b0'),13,16,.74),
'Combo10':g(fl('#ff7a2e','#ffd23d','#fff6b0'),4,5,.92),
'Unstoppable':fl('#ff3a2e','#ff9d1a','#ffe14d'),
'AuraFarmer':fl('#ff5a1f','#ffb52b','#fff27a')+g(lunettes(50),11,10,.78),
'Combo35':fl3('#ff8a2e','#ffd23d','#fff6b0'),
'Combo50':fl3('#ff2e3a','#ff9d1a','#fff27a'),
'Combo75':fl('#2a6bff','#4fd8ff','#fff'),
'Combo80':fl3('#12b5e8','#9ff3ff','#fff'),
'Combo100':g(fl('#ffb01f','#ffe96b','#fff'),7,17,.86)+f'<ellipse cx="50" cy="12" rx="27" ry="8" fill="none" stroke="{INK}" stroke-width="13"/><ellipse cx="50" cy="12" rx="27" ry="8" fill="none" stroke="#fff27a" stroke-width="5.500"/>',
'Combo150':p(poly(12,48,27),'#ff5ad0')+p(poly(8,32,18),'#ffb52b',4)+rond(50,50,13,'#fff',0),
'Combo200':l(INFINI,INK,24)+l(INFINI,'url(#arc)',13)+l('M20 42C24 38 31 38 36 42','#fff',4),
'Combo250':p('M60 4L18 56H44L36 96L82 40H54z','#ffe14d')+l('M54 18L34 46','#fff',6),
'Combo300':p('M50 4V24M40 13H60','none',7)+l('M50 6V22M42 13H58','#ffd22e',3)+p('M50 24C70 18 82 34 74 48L66 72H34L26 48C18 34 30 18 50 24z','#a45bff')+p('M30 72H70L76 92H24z','#6a2fd6')+l('M50 34V60M36 38C36 46 40 54 42 62','#ecd6ff',5),
'Combo350':fl3('#8a2bff','#ff6fe0','#fff'),
'Combo400':''.join(p(f'M{50+33*math.cos(a-.2):.1f} {50+33*math.sin(a-.2):.1f}L{50+49*math.cos(a):.1f} {50+49*math.sin(a):.1f}L{50+33*math.cos(a+.2):.1f} {50+33*math.sin(a+.2):.1f}z','#ff9d1a',5) for a in [i*math.pi/5 for i in range(10)])+rond(50,50,29,'#ffe14d')+rond(40,48,4,INK,0)+rond(60,48,4,INK,0)+l('M40 59C45 66 55 66 60 59',INK,5),
'Combo450':ailes('#fff','#b9d6ff')+g(etoile(),20,22,.6),
# Victoires, Coupes
'MainCharacter':l('M24 22H9c0 20 8 28 21 30M76 22h15c0 20-8 28-21 30',INK,14)+l('M24 22H9c0 20 8 28 21 30M76 22h15c0 20-8 28-21 30','#ffa51f',5)+p('M43 58h14v18H43z','#ffa51f')+p('M22 10h56c0 32-8 52-28 52S22 42 22 10z','#ffd22e')+f('M29 14h10c0 18 2 30 7 41C34 50 29 34 29 14z','#fff3a8')+boite(27,75,46,17,5,'#7a3fe0')+f(poly(5,12,5.5,cx=55,cy=32),'#fff'),
'Wins10':couronne(),
'TheGOAT':p('M32 34C16 30 8 16 16 4C22 14 34 16 42 24zM68 34C84 30 92 16 84 4C78 14 66 16 58 24z','#ffb52b')+p('M26 44C14 38 6 42 4 50C12 58 22 56 28 54zM74 44C86 38 94 42 96 50C88 58 78 56 72 54z','#e4e0f5')+p('M50 20C70 20 78 36 74 52C72 66 66 78 50 80C34 78 28 66 26 52C22 36 30 20 50 20z','#fff')+p('M42 78C42 90 46 96 50 98C54 96 58 90 58 78z','#cfc8ea',5)+rond(38,46,4.5,INK,0)+rond(62,46,4.5,INK,0)+l('M44 64C47 68 53 68 56 64M50 60V65',INK,4),
'Dynasty':g(couronne(),2,40,.48)+g(couronne(),50,40,.48)+g(couronne(),20,2,.6),
'NPC':boite(16,14,68,72,16,'#c3c8d6')+f('M20 20h60v12H20z','#e6e9f2')+boite(30,42,10,14,3,INK,0)+boite(60,42,10,14,3,INK,0)+l('M36 70H64',INK,6),
'Veteran':bouclier('#4f7dff')+l('M26 40L50 56L74 40M26 58L50 74L74 58','#ffd22e',9)+g(etoile(),34,8,.32),
# Figures
'FirstFigure':bonhomme('M50 62V44',['M50 62L32 82','M50 62L68 82','M50 44L26 24','M50 44L72 18'],(50,80),'#2a7de0'),
'Mixtape':boite(4,18,92,64,10,'#ff5a8a')+boite(14,28,72,32,6,'#fff',4)+rond(33,44,10,INK,0)+rond(67,44,10,INK,0)+rond(33,44,4,'#ffd22e',0)+rond(67,44,4,'#ffd22e',0)+l('M46 44H54',INK,5)+p('M26 82L32 68H68L74 82z','#c9346a',5),
'FreestyleKing':bonhomme('M50 48V66',['M50 66L24 88','M50 66L78 86','M50 48L20 38','M50 48L82 34'],(50,34),'#a45bff')+g(couronne(),29,-3,.42),
# Sans perdre de vie
'Unbothered':rond(50,50,43,'#ffd22e')+l('M20 34C24 24 32 17 42 15','#fff3a8',7)+lunettes(38)+l('M36 74C46 80 58 78 66 70',INK,6),
'Flawless':p('M24 16H76L95 40L50 92L5 40z','#4fd8ff')+f('M27 20L36 38H12zM73 20L88 38H64z','#c9f6ff')+f('M36 42H64L50 82z','#a4ecff')+l('M8 40H92M36 40L50 88L64 40M36 40L50 18L64 40',INK,3.5),
'OldSchool':boite(4,28,92,46,20,'#c3c8d6')+f('M22 32h56a16 16 0 0 1 12 7H10a16 16 0 0 1 12-7z','#eef0f7')+l('M30 42V62M20 52H40',INK,10)+rond(64,58,8,'#ff4a5e',4)+rond(80,46,8,'#ff4a5e',4),
# Arènes
'IntoTheWoods':p('M42 62h16v32H42z','#a8622d')+p('M50 4L84 44H70L92 72H8L30 44H16z','#3fce4a')+l('M50 16L34 38','#b8ff9a'),
'CityLights':p('M8 92V44H32V92z','#6a2fd6')+p('M68 92V34H94V92z','#2a6bff')+p('M30 92V12H70V92z','#ff5ad0')+l('M42 28V28M58 28V28M42 46V46M58 46V46M42 64V64M58 64V64','#fff27a',10)+l('M20 58V58M20 74V74M81 50V50M81 68V68','#8ff3ff',9),
'Gladiator':p('M24 30C24 4 76 4 92 34C76 26 66 26 56 28z','#ff3a4a')+p('M50 20C74 20 86 38 84 60L78 90H60V62H40V90H22L16 60C14 38 26 20 50 20z','#ffc933')+f('M28 58C28 44 72 44 72 58V66H28z',INK)+boite(46,40,8,34,3,'#ffa51f',4)+l('M28 42C32 34 40 30 48 30','#fff3a8',6),
'IntoTheFire':p('M4 90L34 40H66L96 90z','#6a3a4a')+p('M34 40H66L74 54C66 60 64 74 58 66S48 78 42 66S32 60 26 54z','#ff7a1f',5)+p('M50 4C54 16 66 20 62 34C60 42 40 42 38 34C36 26 42 24 42 16C46 18 48 20 48 22C50 18 52 12 50 4z','#ffd22e',5),
'VampireSlayer':p('M6 26C30 10 70 10 94 26C90 44 80 50 70 50L62 90L50 52L38 90L30 50C20 50 10 44 6 26z','#fff')+f('M62 88l-6-17h11zM38 88l-5-17h11z','#ff3040')+p('M6 26C30 10 70 10 94 26C70 36 30 36 6 26z','#ff4a5e',5),
'GrandSlam':''.join(p(poly(5,s,s*.46,cx=x,cy=y),c,5) for x,y,s,c in ((18,68,20,'#7dea5a'),(82,68,20,'#ff5a7d'),(28,26,20,'#4fc3ff'),(72,26,20,'#b77bff'),(50,60,31,'#ffd22e'))),
# Survie
'Clutch':coeur('#ff4a5e')+l('M54 24L42 42L58 54L46 74',INK,7),
'FullHouse':g(coeur(),0,2,.5)+g(coeur('#ffb52b','#fff3a8'),50,2,.5)+g(coeur('#4fc3ff','#d6f4ff'),0,50,.5)+g(coeur('#7dea5a','#dcffc9'),50,50,.5),
'PlotArmor':ailes('#ff9d1a','#ffe14d')+g(coeur(),20,24,.6),
'Overtime':boite(42,2,16,16,4,'#ffd22e',5)+rond(50,56,38,'#ffd22e')+rond(50,56,28,'#fff',4)+f('M50 56V32A24 24 0 0 1 71 68z','#ff8a6b')+l('M50 56V38M50 56L62 64',INK,6),
# Balles
'JumpRope':balle(50,68,.72)+p('M50 2L76 30H60V40H40V30H24z','#7dea5a',5),
'GhostMode':p('M50 6C76 6 84 26 84 46V90L70 78L60 92L50 78L40 92L30 78L16 90V46C16 26 24 6 50 6z','#e9e2ff')+rond(38,42,6.5,INK,0)+rond(62,42,6.5,INK,0)+f'<ellipse cx="50" cy="60" rx="7" ry="9" fill="{INK}"/>'+l('M26 40C27 28 32 20 40 17','#fff'),
'CloseShave':balle(38,62,.86)+p(poly(8,30,13,cx=74,cy=26),'#ffe14d',5)+rond(74,26,6,'#fff',0),
# Cartes
'MaxedOut':carte('#1fa44a',-20,-18,5)+carte('#7dea5a',18,18,5)+carte('#3fce4a',0,0,0,l('M50 34V62M36 48H64','#fff',9)),
'Jackpot':carte('#4fc3ff',-16,-17,5)+carte('#b77bff',16,17,5)+carte('#ffd22e',0,0,-3,p(poly(5,15,7),'#fff',3.5)),
'Royalty':boite(18,4,64,92,12,'#ff5a7d')+boite(26,12,48,76,7,'#fff',0)+g(couronne(),24,24,.52),
# Niveaux
'Level50':etoile('#4fc3ff','#d6f4ff'),
'TripleDigits':g(etoile('#ff9d1a','#ffe14d'),-6,38,.56)+g(etoile('#ff9d1a','#ffe14d'),50,38,.56)+g(etoile(),13,-3,.76),
'BigLeagues':ailes('#ecd6ff','#b77bff')+g(etoile('#a45bff','#ecd6ff'),16,16,.68),
'InfiniteAura':etoile('url(#arc)','#fff')+g(l(INFINI,INK,26)+l(INFINI,'#fff',12),27,30,.46),
# Fidélité
'Day7':p('M50 30C30 32 22 12 34 8C46 6 50 30 50 30C50 30 54 6 66 8C78 12 70 32 50 30z','#ffd22e')+boite(14,46,72,46,6,'#ff5a8a')+boite(7,30,86,20,6,'#ff86ab')+boite(41,30,18,62,2,'#ffd22e',5),
'ChallengeAccepted':boite(16,12,68,80,9,'#ff9d4d')+boite(25,24,50,60,4,'#fff',4)+boite(36,5,28,16,5,'#8d86b0',5)+l('M32 40l4 4 7-9M32 56l4 4 7-9M32 72l4 4 7-9','#22a52b',5)+l('M52 40H67M52 56H67M52 72H67','#b9b2e0',6),
'FirstDrip':p('M34 12C40 24 60 24 66 12L96 30L84 52L74 46V90H26V46L16 52L4 30z','#4fc3ff')+f(poly(5,15,6.5,cx=50,cy=56),'#fff'),
'Collector':p('M33 36V26a17 17 0 0 1 34 0V36','none',13)+l('M33 36V26a17 17 0 0 1 34 0V36','#fff',5)+p('M17 34h66l7 50a8 8 0 0 1-8 8H18a8 8 0 0 1-8-8z','#ff6fae')+f('M20 37h60l1 8H19z','#ffb3d5')+f(poly(5,19,8.5,cx=50,cy=67),'#ffe14d'),
# Tribune et amis
'CalledIt':p('M20 10h60a12 12 0 0 1 12 12v34a12 12 0 0 1-12 12H52L32 90V68H20A12 12 0 0 1 8 56V22a12 12 0 0 1 12-12z','#fff')+l('M30 40L44 54L70 26','#22a52b',12),
'Oracle':p('M22 92L30 74H70L78 92z','#ffb52b')+rond(50,44,37,'#a45bff')+f('M26 56C36 42 52 66 74 48C74 66 62 76 50 76C38 76 29 68 26 56z','#6a2fd6')+l('M24 36C28 26 34 20 42 18','#fff',6)+eclat(56,38,15,'#fff27a'),
'SquadUp':rond(70,32,15,'#ffd0a1')+p('M46 88C46 60 94 60 94 88z','#ff9d1a')+rond(33,36,18,'#ffd0a1')+p('M4 92C4 58 62 58 62 92z','#2a7de0'),
'CrowdPleaser':p('M10 40H34L72 14V84L34 60H10z','#ff5a5a')+p('M20 60H36L42 86H28z','#c9346a')+boite(68,8,12,82,6,'#fff')+l('M88 34L96 28M89 50H98M88 66L96 72','#ffe14d',6),
'Incoming':rond(50,58,36,'#ff4a4a')+l('M22 52C24 40 32 33 42 31','#ffb0a8',7)+p('M50 28L30 34L38 20L26 10L44 12L52 2L58 14L76 12L64 22L70 34z','#3fce4a',5),
'Sharpshooter':rond(46,54,40,'#fff')+rond(46,54,27,'#ff4a5e',0)+rond(46,54,15,'#fff',0)+rond(46,54,6,'#ff4a5e',0)+bras('M46 54L82 18','#ffd22e',5)+p('M78 22L80 8L92 2V12L98 14L92 22z','#4fc3ff',4),
'ChaosAgent':bombe()+l('M28 48L40 55M64 48L52 55','#ff4a5e',6)+l('M30 68C38 80 54 80 62 68','#ff4a5e',6),
}
CACHES={
'Combo500':f'<ellipse cx="50" cy="50" rx="47" ry="19" transform="rotate(-20 50 50)" fill="#ff8a2e" {k()}/><ellipse cx="50" cy="50" rx="38" ry="12" transform="rotate(-20 50 50)" fill="#ffe14d"/>'+rond(50,50,24,'#0d0720')+l('M28 58C36 72 60 70 72 50','#ff8a2e',6)+eclat(18,20,9)+eclat(84,80,8),
'HighlightReel':boite(10,40,80,50,7,'#4a4470')+p('M8 30L84 8L90 24L14 46z','#fff')+f('M22 26L34 40L46 37L34 23zM48 19L60 33L72 29L60 15z',INK)+p('M42 52L64 65L42 78z','#ffd22e',4),
'CleanSheet':rond(50,50,42,'#fff')+f(poly(5,16),INK)+l('M50 34V12M65 45L87 38M59 63L73 82M41 63L27 82M35 45L13 38',INK,5)+eclat(82,18,16,'#ffe14d',4),
'HatTrick':p('M26 72L22 18C40 10 60 10 78 18L74 72z','#4a4470')+p('M25 56L26 72H74L75 56C60 64 40 64 25 56z','#ff4a5e',5)+p('M4 72C24 62 76 62 96 72C84 92 16 92 4 72z','#6a5fa0')+l('M34 26L36 46','#b9b2e0',6),
'LightAsALeaf':p('M90 8C94 56 70 88 26 80C10 44 40 12 90 8z','#7dea5a')+bras('M10 94L66 34','#1f8a3a',4)+l('M44 58L38 38M56 46L74 46','#1f8a3a',5),
'ForestFlow':p('M36 50H64L70 90H30z','#fff3dc')+p('M4 56C4 8 96 8 96 56C80 64 20 64 4 56z','#ff4a5e')+rond(34,36,8,'#fff',0)+rond(62,28,9,'#fff',0)+rond(78,47,6,'#fff',0)+rond(48,50,5,'#fff',0),
'PowerSurge':bras('M50 74V96','#8d86b0',7)+l('M36 24V6M64 24V6',INK,17)+l('M36 24V6M64 24V6','#e4e0f5',7)+p('M20 24H80V44C80 64 68 76 50 76S20 64 20 44z','#4fc3ff')+p('M54 30L36 52H48L44 70L64 46H52z','#fff27a',4),
'Glitch':boite(6,12,88,60,8,'#4a4470')+boite(15,21,70,42,3,'#12e0c0',4)+f('M15 30H52V38H15zM40 48H85V55H40z','#ff5ad0')+f('M60 21H78V30H60zM20 52H34V63H20z','#fff27a')+p('M36 72H64L70 90H30z','#8d86b0'),
'ThumbsUp':p('M34 46L48 8C60 6 64 16 60 34H84C94 34 94 46 88 50C94 56 90 64 85 66C88 72 84 80 78 80C78 88 72 90 66 90H34z','#ffd0a1')+boite(6,42,28,50,6,'#2a7de0')+l('M66 50H80M66 66H76',INK,4),
'LastGladiator':p('M50 2L62 16V62H38V16z','#e4eaf7')+l('M50 14V56','#9aa3b8',4)+boite(20,60,60,13,6,'#ffc933')+boite(43,72,14,18,3,'#a8622d')+rond(50,92,7,'#ff4a5e',5),
'Fireproof':bouclier('#ff7a2e')+g(fl('#fff27a','#ff9d1a','#fff',5),20,18,.6),
'Bloodless':p('M50 34C56 20 78 14 98 26C88 34 88 46 88 56C78 50 72 56 68 66C62 60 56 64 50 76C44 64 38 60 32 66C28 56 22 50 12 56C12 46 12 34 2 26C22 14 44 20 50 34z','#6a2fd6')+p('M38 44V22L46 32H54L62 22V44C62 58 38 58 38 44z','#8a4dff',5)+rond(45,42,3.5,'#ff4a5e',0)+rond(55,42,3.5,'#ff4a5e',0),
'Marathon':baskets('#2f8cff','#fff'),
'FastStart':p('M30 58L10 74L18 82L36 72zM42 70L28 92L40 94L54 76z','#ff4a5e')+p('M88 10C92 46 74 70 48 78L24 54C32 28 54 8 88 10z','#fff')+rond(62,38,10,'#4fc3ff',5)+p('M30 66C16 68 8 82 8 94C20 94 34 86 36 72z','#ffb52b',5),
'CloseCall':rond(50,50,44,'#8fe3ff')+rond(50,50,36,'#c9f4ff',0)+g(coeur(),25,27,.5)+l('M18 42C21 30 28 22 38 18','#fff',7),
'TripleJump':''.join(p(f'M50 {y}L86 {y+26}V{y+42}L50 {y+18}L14 {y+42}V{y+26}z',c,5) for y,c in ((50,'#2a6bff'),(27,'#4fc3ff'),(4,'#c9f6ff'))),
'Lock':p('M30 48V32a20 20 0 0 1 40 0V48','none',18)+l('M30 48V32a20 20 0 0 1 40 0V48','#e4e0f5',7)+boite(16,44,68,48,10,'#ffc933')+f('M22 50H78V58H22z','#fff0a0')+rond(50,66,7,INK,0)+l('M50 68V78',INK,7),
# Menus (pas des succès)
'Graph':boite(6,8,88,84,13,'#2a7de0')+boite(18,54,16,26,4,'#5ee35a',4)+boite(42,40,16,40,4,'#ffd22e',4)+boite(66,24,16,56,4,'#ff5a7d',4)+l('M16 42L38 28L52 32L76 13','#fff',6),
'Globe':rond(50,50,44,'#4fc3ff')+f('M18 26C30 20 44 22 46 30C48 40 34 40 34 50C34 60 22 60 14 52C10 42 12 32 18 26zM58 14C74 16 86 28 90 42C82 48 72 42 66 34C58 32 54 22 58 14zM56 54C68 50 80 58 78 68C72 80 62 88 56 86C50 78 60 72 54 66C50 62 50 56 56 54z','#5ee35a')+l('M20 34C24 24 30 19 38 16','#fff',6),
'Frame':boite(16,4,68,92,12,'#ffc933')+boite(26,15,48,70,6,'#6a2fd6',4)+rond(50,42,12,'#ffd0a1',4)+p('M31 80C31 58 69 58 69 80z','#4fc3ff',4)+l('M23 26V14H34','#fffbd6',5)+eclat(82,14,16,'#fff',4),
'Bar':boite(3,40,94,32,16,'#30265c')+boite(9,46,58,20,10,'#ffd22e',0)+l('M18 52H50','#fff6b0',5)+g(etoile('#4fc3ff','#d6f4ff'),44,16,.56),
'Portrait':rond(50,50,45,'#ffc933')+rond(50,50,34,'#4f9dff',4)+f('M50 16A34 34 0 0 1 84 50A34 34 0 0 1 76 71C72 58 28 58 24 71A34 34 0 0 1 50 16z','#8fd0ff')+rond(50,43,14,'#ffd0a1',4)+p('M24 72C28 56 72 56 76 72C70 80 60 84 50 84S30 80 24 72z','#ff5a7d',4)+l('M14 38C18 26 26 18 36 14','#fffbd6',5),
'Phoenix':p('M50 60C36 76 34 88 42 96C46 88 50 90 50 96C50 90 54 88 58 96C66 88 64 76 50 60z','#ffd22e',5)+''.join(f'<g transform="translate({0 if s==1 else 100} 0) scale({s} 1)">{p("M46 66C20 74 2 54 4 14C12 26 20 28 26 30C24 20 26 12 30 6C34 24 46 34 48 46z","#ff5a1f")}{l("M38 56C24 56 14 44 13 32M42 46C36 40 33 32 33 24","#ffd22e",5)}</g>' for s in (1,-1))+p('M50 22C62 22 64 34 60 44C64 58 58 72 50 76C42 72 36 58 40 44C36 34 38 22 50 22z','#ff8a2e')+p('M44 24C42 12 50 8 50 2C56 10 58 14 56 24z','#ffd22e',4)+p('M45 38H55L50 48z','#ffe14d',3)+rond(44,33,2.6,INK,0)+rond(56,33,2.6,INK,0),
'Impact':p(poly(9,48,26,rot=-80),'#ff4a3a')+p(poly(9,32,17,rot=-60),'#ffd22e',4)+rond(50,50,11,'#fff',0),
'Ribbon':p('M4 40H26V82H4L14 61z','#c9346a')+p('M96 40H74V82H96L86 61z','#c9346a')+boite(14,26,72,42,7,'#ff5a8a')+l('M22 34H78','#ffc0d4',5)+f(poly(5,16,7,cx=50,cy=50),'#fff'),
'Medal':p('M24 4H44L56 40H40z','#4fc3ff')+p('M76 4H56L44 40H60z','#ff5a7d')+rond(50,64,31,'#ffc933')+rond(50,64,21,'#ffa51f',0)+f(poly(5,17,7.5,cx=50,cy=65),'#fff6b0')+l('M27 54C30 46 36 41 42 39','#fff6b0',5),
'Chest':p('M10 46C10 20 24 12 34 12H66C76 12 90 20 90 46z','#c9783a')+boite(8,44,84,46,7,'#a8572a')+f('M14 50H86V56H14z','#d98a4a')+p('M24 14H36V90H24zM64 14H76V90H64z','#ffc933',4)+boite(40,38,20,26,5,'#ffe14d',5)+rond(50,49,4,INK,0)+l('M50 50V56',INK,4)+l('M18 34C20 26 24 22 28 20','#ffc08a',4),
'Comet':p('M96 4C80 40 62 70 44 84L16 56C30 38 60 20 96 4z','#4fc3ff')+f('M90 10C74 34 58 56 42 70L30 58C44 42 66 24 90 10z','#c9f6ff')+g(etoile(),-2,42,.58),
'EmptyBox':p('M10 42L50 58V96L10 78z','#c98a4e')+p('M90 42L50 58V96L90 78z','#a8622d')+p('M10 42L50 28L90 42L50 58z','#5a3418',5)+p('M10 42L50 58L36 72L-2 54z','#e0a868',5)+p('M90 42L50 58L64 72L102 54z','#d0925a',5)+l('M42 16C40 6 56 4 57 13C58 20 50 20 50 27',INK,13)+l('M42 16C40 6 56 4 57 13C58 20 50 20 50 27','#ffe14d',6),
'Pie':rond(47,53,40,'#4fc3ff')+f('M47 53L14 76A40 40 0 0 0 82 73z','#2a7de0')+p('M55 45V5A40 40 0 0 1 95 45z','#ffd22e')+l('M66 18C74 21 80 27 83 35','#fff6b0',5),
'Screen':boite(5,12,90,60,9,'#4a4470')+boite(14,21,72,42,4,'#4fc3ff',4)+f('M14 63L38 36L54 52L64 44L86 63z','#5ee35a')+rond(70,33,6,'#ffe14d',0)+p('M38 72H62L68 90H32z','#8d86b0'),
'Speaker':p('M6 36H26L52 12V88L26 64H6z','#4fc3ff')+l('M14 44H27L42 30','#d6f4ff',5)+l('M64 36C71 44 71 56 64 64M76 24C91 38 91 62 76 76',INK,17)+l('M64 36C71 44 71 56 64 64M76 24C91 38 91 62 76 76','#ffd22e',7),
}

nav=next(x for x in (r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',r'C:\Program Files\Google\Chrome\Application\chrome.exe') if os.path.exists(x))
ici=os.path.dirname(os.path.abspath(__file__))
def rendre(nom,colonnes,lignes,case,marge,dessins):
    L,H=colonnes*case,lignes*case; o=''
    for i,d in enumerate(dessins):
        vb='-20 -20 140 140' if nom=='cadres.png' and i in LARGES else '-6 -6 112 112' if nom=='cadres.png' else '0 0 100 100'
        o+=f'<svg x="{i%colonnes*case+marge}" y="{i//colonnes*case+marge}" width="{case-2*marge}" height="{case-2*marge}" viewBox="{vb}" overflow="visible">{d}</svg>'
    tmp=tempfile.mkdtemp(); page=os.path.join(tmp,'p.html')
    open(page,'w',encoding='utf8').write(f'<body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" width="{L}" height="{H}" style="display:block">{DEFS}{o}</svg>')
    subprocess.run([nav,'--headless=new','--disable-gpu','--hide-scrollbars','--default-background-color=00000000',f'--user-data-dir={tmp}/u',f'--window-size={L},{H}',f'--screenshot={ici}/{nom}','file:///'+page.replace('\\','/')],timeout=60,check=True)
if __name__=='__main__':
    assert len(DESSINS)==64 and len(CADRES)==12 and len(CACHES)==32,(len(DESSINS),len(CADRES),len(CACHES))
    rendre('cadres.png',4,3,256,4,CADRES)
    rendre('dessins.png',8,8,128,7,DESSINS.values())
    rendre('caches.png',8,4,128,7,CACHES.values())
