"""Builds the Roblox page pictures (icons, thumbnails, logo) from the game's own sprites.

Run from anywhere: python3 assets/store/build_store.py [name]   (needs Pillow)
"""
import math
import re
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

R = str(Path(__file__).resolve().parents[2]) + "/"
O = R + "assets/store/"
DK, WH = (28, 16, 44, 255), (255, 255, 255, 255)

def dragon(n):
    i=Image.open(R+f'assets/sprites/dragons/dragon_{n}.png').convert('RGBA');return i.crop(i.getbbox())
def egg(col,row):
    i=Image.open(R+'assets/sprites/eggs/eggs.png').convert('RGBA').crop((col*64,row*64,col*64+64,row*64+64));return i.crop(i.getbbox())
def up(i,s): return i.resize((i.width*s,i.height*s),0)
def mask(i): return i.getchannel('A').point(lambda a:255 if a>90 else 0)
def outline(i,layers):
    """layers: [(px,color)] inner to outer, in the sprite's own pixels"""
    p=sum(l[0] for l in layers)
    base=Image.new('RGBA',(i.width+2*p,i.height+2*p));base.paste(i,(p,p),i)
    m=Image.new('L',base.size);m.paste(mask(i),(p,p));out=[]
    for n,c in layers:
        for k in range(n):
            q=m
            for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)): q=ImageChops.lighter(q,ImageChops.offset(m,dx,dy))
            m=q
        out.append((m.copy(),c))
    r=Image.new('RGBA',base.size)
    for mm,c in reversed(out): r.paste(Image.new('RGBA',base.size,c),(0,0),mm)
    r.alpha_composite(base);return r
def rays(w,h,cx,cy,n,a,b,c,rot=0):
    """sunburst: a/b alternate, c is the hot middle; ordered dither towards it"""
    im=Image.new('RGB',(w,h));p=im.load();B=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
    R_=math.hypot(w,h)/2
    for y in range(h):
        for x in range(w):
            d=math.hypot(x-cx,y-cy)/R_;t=(math.atan2(y-cy,x-cx)/(2*math.pi)*n+rot)%1
            col=a if t<.5 else b
            v=max(0,1-d/0.75);lv=int(v*4+(B[y%4][x%4]+.5)/16)/4
            p[x,y]=tuple(int(col[k]+(c[k]-col[k])*min(1,lv)) for k in range(3))
    return im
def text(s,size,grad,layers,spacing=0):
    f=ImageFont.truetype(O+'fonts/Jersey25-Regular.ttf',size)
    x=0;W=int(f.getlength(s)+spacing*len(s))+8
    m=Image.new('1',(W,size*2));d=ImageDraw.Draw(m);d.fontmode='1'
    for ch in s: d.text((x+2,4),ch,1,font=f);x+=int(round(f.getlength(ch)))+spacing
    m=m.convert('L');bb=m.getbbox();m=m.crop(bb)
    g=Image.new('RGBA',m.size);p=g.load();h=m.height
    for y in range(h):
        c=grad[min(len(grad)-1,y*len(grad)//h)]
        for xx in range(m.width):
            if m.getpixel((xx,y)): p[xx,y]=c+(255,)
    return outline(g,layers)

NAMES=('Dragon Hatchers',)
NAME=sys.argv[1] if len(sys.argv)>1 else NAMES[0]

def fin(name,bg,sprite,s,pos,front=None):
    im=up(bg,512//bg.width).convert('RGBA')
    sp=up(sprite,s);sh=Image.new('RGBA',sp.size,(20,8,40,110));im.paste(sh,(pos[0]+10,pos[1]+12),Image.eval(sp.getchannel('A'),lambda a:a*110//255));im.alpha_composite(sp,(max(0,pos[0]),max(0,pos[1])),(max(0,-pos[0]),max(0,-pos[1])))
    if front: front(im)
    im.convert('RGB').save(O+name+'.png');return im
SH={m[0]:(m[1],int(m[2]),int(m[3])) for m in re.findall(r'boss_(\w+) = \{ image = "rbxassetid://(\d+)".*?offset = Vector2.new\((\d+), (\d+)\)',open(R+'src/shared/EnemySheets.luau').read())}
ids=[];[ids.append(v[0]) for v in SH.values() if v[0] not in ids]
def boss(n):
    i,x,y=SH[n];im=Image.open(R+f'assets/sprites/sheets/bosses_{ids.index(i)+1}.png').convert('RGBA').crop((x,y,x+256,y+256));return im.crop(im.getbbox())
def scene(n): return Image.open(R+f'assets/backgrounds/source/world{n}_scene.png').convert('RGBA')
def put(im,sp,cx,foot,shadow=True):
    x,y=int(cx-sp.width/2),int(foot-sp.height)
    if shadow:
        s=Image.new('RGBA',im.size);w=sp.width*.36;ImageDraw.Draw(s).ellipse((cx-w,foot-6,cx+w,foot+5),fill=(10,5,25,100));im.alpha_composite(s)
    im.alpha_composite(sp,(max(0,x),max(0,y)),(max(0,-x),max(0,-y)))
o=lambda i:outline(i,[(1,WH)])
G=[(255,250,190),(255,236,120),(255,214,60),(255,184,30),(245,140,20),(220,96,20)]
def title(s,size=38,grad=G): return text(s,size,grad,[(1,(110,30,20,255)),(2,(40,14,40,255))])
def logo(name):
    """An egg stands in for the O of DRAGON; other names get the egg on top."""
    e=egg(2,1);k=42/e.height
    e=e.convert('RGBa').resize((round(e.width*k),42),Image.LANCZOS).convert('RGBA')
    e.putalpha(e.getchannel('A').point(lambda v:255 if v>110 else 0))
    e=outline(e,[(1,(20,24,70,255)),(2,(40,14,40,255))])
    if name=='Dragon Hatchers':
        a,b,h=title('DRAG'),title('N'),title('HATCHERS')
        w=a.width+e.width+b.width-8;L=Image.new('RGBA',(max(w,h.width)+4,a.height+h.height+24));x=(L.width-w)//2
        L.alpha_composite(h,((L.width-h.width)//2,17+a.height))
        L.alpha_composite(a,(x,20));L.alpha_composite(b,(x+a.width+e.width-8,20));L.alpha_composite(e,(x+a.width-4,22+a.height-e.height))
    else:
        h=title(name.upper(),50);L=Image.new('RGBA',(h.width+4,h.height+e.height))
        L.alpha_composite(e,((L.width-e.width)//2,0));L.alpha_composite(h,(2,e.height-13))
    return L.crop(L.getbbox())
def save(im,n): up(im,4).convert('RGB').save(O+n+'.png',optimize=False)

if __name__=='__main__':
    # A baby close-up
    f=outline(dragon('frostnip'),[(1,WH)])
    A=fin('icon_a_baby',rays(128,128,68,60,14,(240,84,40),(255,116,50),(255,214,130)),f,8,(-206,42))
    # B hatching egg
    e=outline(egg(3,2),[(1,DK),(1,WH)])
    B=fin('icon_b_egg',rays(128,128,64,60,14,(250,190,20),(255,212,50),(255,250,190)),e,8,(256-e.width*4,256-e.height*4))
    # C roaring legend
    c=dragon('blazehorn');
    c=outline(c,[(1,WH)])
    C=fin('icon_c_roar',rays(128,128,80,54,14,(20,110,200),(30,136,226),(170,240,255)),c,6,(-650,10))

    for n in NAMES: up(logo(n),6).save(O+'logo_'+n.lower().replace(' ','_')+'.png')
    # 1 squad vs world boss
    t=scene(1);L=logo(NAME);put(t,o(boss('grumblemill')),385,252)
    for n,x,f in (('pyrecrest',98,232),('blazehorn',190,246),('frostnip',52,258),('sproutwing',262,262)): put(t,o(dragon(n)),x,f)
    t.alpha_composite(L,(min(240-L.width//2,326-L.width),1)) # last, so no horn covers the name
    save(t,'thumb_1_squad')
    # 2 hatching
    t=rays(480,270,240,150,18,(98,40,190),(126,60,220),(255,190,255)).convert('RGBA')
    for c,x,f in ((0,46,96),(1,112,76),(2,178,64),(3,302,64),(5,368,76),(6,434,96)): put(t,o(egg(c,2)),x,f+4,False)
    B=lambda n,k=2:up(o(dragon(n)),k)
    put(t,B('ember'),98,264);put(t,B('sproutwing'),392,264)
    e=up(outline(egg(4,2),[(1,DK),(1,WH)]),2);put(t,e,240,262)
    save(t,'thumb_2_hatch')
    # 3 worlds
    t=Image.new('RGBA',(480,270))
    for i in range(8):
        s=scene(i+1);m=Image.new('L',(480,270));d=ImageDraw.Draw(m);x=i*61-4;k=14
        l=-99 if i==0 else x;r=600 if i==7 else x+61;pts=[(l+k,0),(r+k,0),(r-k,270),(l-k,270)]
        d.polygon(pts,fill=255);cx=x+30
        sh=Image.new('RGBA',(480,270));q=s.crop((max(0,min(480-130,60)),0,480,270));sh.paste(q,(int(cx-65-0),0));t.paste(sh,(0,0),m)
    for i in range(1,8):
        x=i*61-4;ImageDraw.Draw(t).line([(x+14,0),(x-14,270)],fill=WH,width=3)
    for n,x,f in (('blazehorn',110,262),('tempestfang',376,250),('frostnip',222,264),('sproutwing',292,264)): put(t,o(dragon(n)),x,f)
    q=title('8 WORLDS',50);t.alpha_composite(q,(240-q.width//2,8))
    save(t,'thumb_3_worlds')
    # 4 secret boss
    t=scene(8);put(t,o(boss('oblivyx')),345,235)
    for n,x,f in (('goldenroot',112,226),('ember',46,262),('frostnip',134,266),('sproutwing',216,262)): put(t,o(dragon(n)),x,f)
    q=title('SECRET BOSSES',42,[(255,240,255),(250,200,255),(236,150,255),(210,100,250),(170,70,235),(130,50,200)]);t.alpha_composite(q,(14,8))
    save(t,'thumb_4_secret')
