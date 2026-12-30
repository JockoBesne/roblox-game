# La pièce du jeu (Cartoon.coin, la même partout) et les dessins des offres de la boutique (PACKS dans Controllers/Shop).
# python exporter.py -> piece.png (256 px) et paquets.png (3 x 2 cases de 320 px : 1 000, 5 000, 15 000, pièces x2,
# bienvenue, trio épique),
# à publier sur Roblox au nom du groupe. Demande Edge ou Chrome.
import os, subprocess, tempfile
INK='#1b1030' # Cartoon.INK
def k(w=4): return f'stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'
A='M34 64L50 25L66 64M40 52H60'
PIECE=f'''<circle cx="50" cy="53.5" r="43" fill="#e07a10" {k(5)}/><circle cx="50" cy="46.5" r="43" fill="url(#or)" {k(5)}/>
<circle cx="50" cy="46.5" r="31.5" fill="url(#coeur)" stroke="#d97a0f" stroke-width="4"/>
<g fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="{A}" stroke="#b85c08" stroke-width="13" transform="translate(0 3)"/><path d="{A}" stroke="#fffbd6" stroke-width="10"/>
<path d="M15 35C19 23 27 15 37 11" stroke="#fff" stroke-width="6" opacity=".9"/></g>'''
DEFS=f'''<defs><linearGradient id="or" x2="0" y2="1"><stop offset="0" stop-color="#fff27a"/><stop offset="1" stop-color="#ffa51f"/></linearGradient>
<linearGradient id="coeur" x2="0" y2="1"><stop offset="0" stop-color="#ffb52b"/><stop offset="1" stop-color="#ffcf3f"/></linearGradient>
<symbol id="piece" viewBox="0 0 100 100" overflow="visible">{PIECE}</symbol></defs>'''
def piece(x,y,s,r=0): return f'<use href="#piece" x="{x-s/2}" y="{y-s/2}" width="{s}" height="{s}" transform="rotate({r} {x} {y})"/>'
def pile(x,y,n,w=34): # vue de côté ; y = bas de la pile
    o=''
    for i in range(n):
        h=y-i*8-8; d=(0,1.5,-1.5,1)[i%4]
        o+=f'<path d="M{x-w/2+d} {h}v7a{w/2} 7 0 0 0 {w} 0v-7z" fill="#ffa51f" {k(3)}/><ellipse cx="{x+d}" cy="{h}" rx="{w/2}" ry="7" fill="url(#or)" {k(3)}/>'
    return o+f'<ellipse cx="{x+d}" cy="{h}" rx="{w/2-7}" ry="3.4" fill="#ffc22e" stroke="#d97a0f" stroke-width="1.5"/>'
PILE=pile(66,86,4)+pile(33,91,3)+piece(47,38,44,-10)
SAC=(piece(33,24,26,-20)+piece(66,22,26,18)+piece(50,18,30)
 +f'<path d="M30 34C8 52 8 92 28 92H72C92 92 92 52 70 34z" fill="#8a4dff" {k()}/><path d="M34 40C20 54 17 72 21 82" fill="none" stroke="#c7a0ff" stroke-width="5" stroke-linecap="round"/>'
 +f'<path d="M27 28c8 6 38 6 46 0l-3 12c-10 5-30 5-40 0z" fill="#6a2fd6" {k()}/><path d="M29 40c12 6 30 6 42 0" fill="none" stroke="#ffd22e" stroke-width="5" stroke-linecap="round"/>'
 +piece(50,68,34)+piece(16,86,22,-15)+piece(86,87,20,12))
COFFRE=(f'<rect x="8" y="10" width="66" height="74" rx="9" fill="#5b6b94" {k()}/><rect x="15" y="17" width="52" height="60" rx="5" fill="#171032" {k(3)}/>'
 +''.join(piece(x,y,21,x*7%40-20) for x,y in ((26,38),(42,34),(57,38),(22,52),(36,48),(50,48),(61,53),(28,65),(44,62),(58,66)))
 +f'<path d="M74 10l18 -7v88l-18 -7z" fill="#8b9cc8" {k()}/><path d="M79 18l8-3v64l-8-3z" fill="#aebce0"/><circle cx="83" cy="47" r="6.5" fill="#ffd22e" {k(3)}/>'
 +piece(22,82,24,-14)+piece(40,86,26,8)+piece(60,82,26,-8)+piece(76,88,20,16)+piece(9,89,17,-10)+piece(50,70,24,4))
DEUX=piece(43,44,74,-8)+'<path d="M51 63L66 88M66 63L51 88M79 70C78 58 96 58 94 70C93 77 82 81 79 88H95" fill="none" stroke-linecap="round" stroke-linejoin="round" stroke="{0}" stroke-width="{1}"/>'.format(INK,17)+'<path d="M51 63L66 88M66 63L51 88M79 70C78 58 96 58 94 70C93 77 82 81 79 88H95" fill="none" stroke-linecap="round" stroke-linejoin="round" stroke="#fff" stroke-width="8"/>'
def flamme(x,y,s,a,b,c): # une aura
    return f'''<g transform="translate({x-s/2} {y-s/2}) scale({s/100})"><path d="M52 4c4 18 32 26 32 55 0 22-15 35-34 35S16 81 16 60c0-14 10-20 13-33 7 4 9 9 10 15 10-9 15-22 13-38z" fill="{a}" {k(400/s)}/>
<path d="M51 36c3 12 20 18 20 34 0 12-9 18-20 18s-20-7-20-19c0-8 6-13 8-20 5 2 6 5 7 9 4-5 6-12 5-22z" fill="{b}"/><path d="M51 61c2 6 10 9 10 16 0 6-5 9-10 9s-11-3-11-9c0-4 4-8 5-11 2 1 3 2 3 4z" fill="{c}"/></g>'''
CADEAU=(flamme(50,31,58,"#2f8cff","#7fe3ff","#fff")+piece(24,40,25,-18)+piece(77,40,25,18)
 +f'<path d="M14 54h72v34a6 6 0 0 1-6 6H20a6 6 0 0 1-6-6z" fill="#ff5a8a" {k()}/><path d="M16 56h68v8H16z" fill="#c9346a"/><path d="M42 54h16v40H42z" fill="#ffd22e" {k(3)}/>'
 +f'<path d="M7 47h86v13H7z" fill="#ff86ab" {k()}/><path d="M41 47h18v13H41z" fill="#ffe88a" {k(3)}/>'+piece(15,88,23,-12)+piece(86,89,21,12))
TRIO=flamme(25,58,58,"#ff5a1f","#ffc53d","#fff6b0")+flamme(75,58,58,"#ffb01f","#ffe96b","#fff")+flamme(50,46,80,"#8a2bff","#e07bff","#fff")
ORDRE=[PILE,SAC,COFFRE,DEUX,CADEAU,TRIO] # même ordre que PACKS
CASE=320; MARGE=14
nav=next(p for p in (r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',r'C:\Program Files\Google\Chrome\Application\chrome.exe') if os.path.exists(p))
ici=os.path.dirname(os.path.abspath(__file__))
def rendre(nom,cote,haut,dessin):
    tmp=tempfile.mkdtemp(); page=os.path.join(tmp,'p.html')
    open(page,'w',encoding='utf8').write(f'<body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" width="{cote}" height="{haut}" style="display:block">{DEFS}{dessin}</svg>')
    subprocess.run([nav,'--headless=new','--disable-gpu','--hide-scrollbars','--default-background-color=00000000',f'--user-data-dir={tmp}/u',f'--window-size={cote},{haut}',f'--screenshot={ici}/{nom}','file:///'+page.replace('\\','/')],timeout=60,check=True)
def case(i,cote,marge,dessin): return f'<svg x="{i%3*cote+marge}" y="{i//3*cote+marge}" width="{cote-2*marge}" height="{cote-2*marge}" viewBox="0 0 100 100" overflow="visible">{dessin}</svg>'
rendre('piece.png',256,256,case(0,256,4,PIECE))
rendre('paquets.png',3*CASE,2*CASE,''.join(case(i,CASE,MARGE,d) for i,d in enumerate(ORDRE)))
