"""Шустрик «Молния». Последние шесть секунд при 24 кадрах/с.

python3 title/render.py --proof          # static contact sheets, local
python3 title/render.py --preview        # lightweight moving draft, local
python3 title/render.py                  # out/0864.jpg through out/1007.jpg

hero.jpg is the actual hold frame, pilot.jpg is the cockpit insert.
The proof mode can stand in for both with ungraded game screenshots.
"""
from pathlib import Path
import math
from random import Random
import argparse
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parent
W,H = 1536,648
SZ = W,H
S = 3
AA = Image.Resampling.LANCZOS
# Sign painter alphabet continued from the original Kuzina trailer.
G={
'К':(79, '0,0 26,0 26,39 31,39 50,0 79,0 54,48 79,100 49,100 31,62 26,62 26,100 0,100'),
'У':(76, '0,0 28,0 39,42 49,0 76,0 49,86 34,100 1,100 1,79 22,79 27,72'),
'З':(69, '0,0 57,0 69,12 69,39 59,49 69,59 69,87 56,100 0,100 0,79 41,79 43,77 43,62 41,60 12,60 12,40 41,40 43,38 43,23 41,21 0,21'),
'И':(77, '0,0 24,0 24,47 51,0 77,0 77,100 53,100 53,52 26,100 0,100'),
'Н':(73, '0,0 26,0 26,38 47,38 47,0 73,0 73,100 47,100 47,61 26,61 26,100 0,100'),
'А':(85, '0,100 22,0 63,0 85,100 57,100 54,82 30,82 27,100','34,61 51,61 43,19 42,19'),
'В':(71, '0,0 58,0 71,13 71,39 61,49 71,59 71,87 58,100 0,100','24,20 43,20 46,23 46,38 43,41 24,41','24,59 43,59 46,62 46,77 43,80 24,80'),
'О':(75, '0,14 14,0 61,0 75,14 75,86 61,100 14,100 0,86','25,24 29,20 46,20 50,24 50,76 46,80 29,80 25,76'),
'С':(72, '0,14 14,0 58,0 72,14 72,38 47,38 47,24 43,20 29,20 25,24 25,76 29,80 43,80 47,76 47,62 72,62 72,86 58,100 14,100 0,86'),
'Р':(72, '0,0 59,0 72,13 72,54 59,67 25,67 25,100 0,100','25,20 44,20 47,23 47,44 44,47 25,47'),
'Е':(64, '0,0 64,0 64,20 25,20 25,39 57,39 57,60 25,60 25,80 64,80 64,100 0,100'),
'Ш':(105, '0,0 23,0 23,79 41,79 41,0 64,0 64,79 82,79 82,0 105,0 105,100 0,100'),
'Я':(77, '4,14 18,0 77,0 77,100 52,100 52,65 42,65 26,100 0,100 18,63 4,52','52,20 33,20 29,24 29,41 33,45 52,45')
}
G.update({
'Т':(74,'0,0 74,0 74,22 50,22 50,100 24,100 24,22 0,22'),
'М':(96,'0,0 35,0 48,44 61,0 96,0 96,100 71,100 71,50 56,93 40,93 25,50 25,100 0,100'),
'Л':(84,'0,100 0,79 7,79 20,0 84,0 84,100 59,100 59,21 42,21 31,90 20,100'),
'«':(59,'0,50 15,21 30,21 17,50 30,79 15,79','29,50 44,21 59,21 46,50 59,79 44,79'),
'»':(59,'59,50 44,21 29,21 42,50 29,79 44,79','30,50 15,21 0,21 13,50 0,79 15,79'),
'I':(26,'0,0 26,0 26,100 0,100'),
'N':(77,'0,0 26,0 53,48 53,0 77,0 77,100 51,100 24,53 24,100 0,100'),
'D':(75,'0,0 57,0 75,18 75,82 57,100 0,100','26,21 44,21 49,26 49,74 44,79 26,79'),
'U':(75,'0,0 25,0 25,76 29,80 46,80 50,76 50,0 75,0 75,86 61,100 14,100 0,86'),
'S':(71,'0,14 14,0 60,0 71,11 71,31 47,31 47,23 44,20 28,20 25,23 25,34 28,37 61,44 71,54 71,87 58,100 12,100 0,88 0,69 25,69 25,77 28,80 44,80 47,77 47,66 44,63 11,56 0,45'),
'R':(76,'0,0 59,0 72,13 72,52 59,63 76,100 49,100 35,66 25,66 25,100 0,100','25,20 44,20 47,23 47,42 44,45 25,45'),
'L':(63,'0,0 25,0 25,78 63,78 63,100 0,100'),
'G':(74,'0,14 14,0 61,0 74,13 74,32 49,32 49,24 45,20 29,20 25,24 25,76 29,80 46,80 50,76 50,62 36,62 36,42 74,42 74,87 61,100 14,100 0,86'),
'1':(52,'0,18 25,0 52,0 52,100 26,100 26,28 0,44'),
'7':(70,'0,0 70,0 70,22 39,100 10,100 44,22 0,22'),
'2':(71,'0,14 14,0 58,0 71,13 71,42 31,79 71,79 71,100 0,100 0,78 46,35 46,23 43,20 28,20 25,23 25,34 0,34')
})
for c,d in zip('TAOE','ТАОЕ'): G[c]=G[d]
x,y=np.meshgrid(np.arange(W,dtype='f'),np.arange(H,dtype='f'))
rng=np.random.default_rng(501)
def clamp(v): return np.clip(v,0.,1.)
def noise(n,m=None):
    a=rng.standard_normal((round(H/(m or n)),round(W/n)),dtype='f')
    return np.asarray(Image.fromarray(a).resize(SZ,Image.Resampling.BICUBIC))
def byte(v):return Image.fromarray(v.clip(0,255).astype('B'))
def norm(m):return np.asarray(m,dtype='f')/255
def screen(a,b):return ImageChops.lighter(a,b)
def rgb(a,c):return a[...,None]*np.array(c,dtype='f')
def mix(a,c,d):return rgb(1-a,c)+rgb(a,d)
def luma(x0,y0,rx,ry):return np.exp(-((x-x0)/rx)**2-((y-y0)/ry)**2)
def blank():return Image.new('RGBA',SZ)
def mask():return Image.new('L',(W*S,H*S))
def done(m):return m.resize(SZ,AA)
def drawpoly(m,points,ink=255):ImageDraw.Draw(m).polygon([(round(p*S),round(q*S)) for p,q in points],ink)
def shift(m,dx,dy):
    u=Image.new(m.mode,m.size)
    u.paste(m,(dx,dy))
    return u
def lay(paint,m):
    a=Image.new('RGB',SZ,paint) if isinstance(paint,(str,tuple)) else paint.copy()
    a.putalpha(m)
    return a
def ink(p,m,c):p.alpha_composite(lay(c,m))
def slant(u,v):return u-(v-363)*.24,v-.078*(u-335)
def flat(u,v):return u,v
def poly(a,tf=slant):
    m=mask()
    drawpoly(m,[tf(*p) for p in a])
    return done(m)
def box(x1,y1,x2,y2,tf=slant):
    return poly([(x1,y1),(x2,y1),(x2,y2),(x1,y2)],tf)
def script(t,x0,y0,w,h,track=7,tf=slant,speedcuts=False):
    m=mask()
    advance=[G[c][0]+track for c in t]
    sx=w/(sum(advance)-track)
    def uv(i,j):return tf(x0+i*sx,y0+j*.01*h)
    for c,step in zip(t,advance):
        for k,line in enumerate(G[c][1:]):
            drawpoly(m,[uv(*map(float,z.split(','))) for z in line.split()],255 if not k or c in '«»' else 0)
        if speedcuts:
            for v,len_ in {'Ш':[(28,15),(35,8)],'У':[(66,30)],'С':[(72,16),(78,9)],
                           'Р':[(25,8)],'К':[(85,15)],'I':[(28,11),(34,6)],'R':[(25,11)]}.get(c,[]):
                drawpoly(m,[uv(-1,v),uv(len_,v),uv(-1,v+2.55)],0)
        x0+=step*sx
    return done(m)
def small(t,x0,y0,w,h,spacing=4,tf=slant):
    font=ImageFont.truetype('/usr/share/fonts/truetype/open-sans/OpenSans-ExtraBold.ttf',S*58)
    src=Image.new('L',(round(sum(font.getlength(c)+spacing*S for c in t))+S*22,S*100))
    d=ImageDraw.Draw(src)
    u=S*8
    for c in t:
        d.text((u,S*72),c,font=font,fill=255,anchor='ls')
        u+=font.getlength(c)+spacing*S
    src=src.crop(src.getbbox())
    # Inverse of the lettering plate's local coordinate frame.
    a,b=tf(x0,y0); c,d=tf(x0+w,y0); e,f=tf(x0,y0+h)
    u,v=(c-a)/src.width,(d-b)/src.width
    r,s=(e-a)/src.height,(f-b)/src.height
    det=u*s-v*r
    return src.transform(SZ,Image.Transform.AFFINE,
            (s/det,-r/det,(r*b-s*a)/det,-v/det,u/det,(v*a-u*b)/det),Image.Resampling.BICUBIC)

# Stock textures are fixed to the printed plate, including during its impact.
fine=noise(1)
coarse=noise(4)*.48+noise(24)*.39+noise(102)*.20+noise(48,1)*.25
dots=np.sin(.7854*(x+y))+np.cos(.7854*(x-y))
damage=Image.new('L',SZ)
d=ImageDraw.Draw(damage)
rd=Random(5501)
for _ in range(1200):
    a,b=rd.uniform(0,W+80),rd.uniform(0,H+32)
    dx,dy=rd.choice([(-1,.08),(-.74,.65),(-.28,1.),(-.97,-.21)])
    for _ in range(rd.choice((1,1,1,2,3))):
        l=rd.expovariate(.071)
        d.line((a,b,a+l*dx,b+l*dy),rd.randint(42,200))
        a+=rd.gauss(0,7); b+=rd.gauss(0,3)
for _ in range(42):
    a,b=rd.uniform(0,W),rd.uniform(0,H)
    l=rd.uniform(12,330)
    d.polygon([(a,b),(a+l,b-.078*l),(a,b+rd.uniform(.9,3.8))],rd.randint(64,230))
wear=clamp((coarse*.89+fine*.64+noise(2)*.48-1.64)*1.8)*.72+norm(damage)*.88
def printed(m,start,end=None,y0=224,dy=210,chip=.94,raised=False):
    z=norm(m)
    low=clamp((y+.078*(x-335)-y0)/dy)
    face=mix(low,start,end or start)
    edge=clamp(z-norm(m.filter(ImageFilter.MinFilter(3))))
    grit=coarse*.05+fine*.021-.14*clamp((dots+low*.7-2.02)*3)
    face*=clamp(1.02+grit-chip*(wear*.95+edge*.38*clamp(coarse+fine*.45)))[...,None]
    if raised:
        face+=rgb(z-np.roll(z,2,axis=0),(84,91,100))
        face-=rgb(z-np.roll(z,-2,axis=0),(71,66,34))
    return lay(byte(face),m)
def extrude(p,m,d=8,edge='#080a19',side='#ae4c15'):
    foot=m.filter(ImageFilter.MaxFilter(5))
    sh=screen(foot,shift(foot,-d//3,d))
    ink(p,sh.filter(ImageFilter.GaussianBlur(5)),(0,3,11))
    ink(p,sh,edge)
    tail=shift(m,-d//3,d)
    for i in range(1,d):tail=screen(tail,shift(m,-i//3,i))
    ink(p,tail,side)
    ink(p,shift(m,-1,2),'#ffbd42')
def rag(t,a,b):return min(1.,max(0.,(t-a)/(b-a)))
def ease(t,a,b):return 1-(1-rag(t,a,b))**3
def paste(p,layer,u=0,v=0):p.alpha_composite(layer,(int(round(u)),int(round(v))))
def load(proof):
    h,p=ROOT/'hero.jpg',ROOT/'pilot.jpg'
    if proof and not h.exists():
        p=ROOT.parent.parent/'shu/frames2/02-pilot.png'
        h=ROOT.parent.parent/'shu/frames2/05-buggy.png'
    h0=Image.open(h).convert('RGB')
    if h.suffix=='.png':
        h0=ImageOps.fit(h0,(2016,1134),AA).crop((77,359,77+W,359+H))
    hero=ImageOps.fit(h0,SZ,AA)
    return hero,Image.open(p).convert('RGB')
def screenprint(im,cx=.501,cy=.516,distance=.216):
    # Centre between pupils and interpupillary distance, in fractions of the source.
    scale=343/(distance*im.width)
    pilot=im.transform(SZ,Image.Transform.AFFINE,(1/scale,0,cx*im.width-360/scale,0,1/scale,cy*im.height-122/scale),Image.Resampling.BICUBIC)
    m=norm(ImageOps.grayscale(pilot))
    shadow=clamp(.03+.9*clamp((m-.13)/.72)+.28*dots)
    depth=clamp((m-.06)/.83)
    c=mix(depth,(6,10,26),(47,221,255))+rgb(shadow-depth,(51,121,119))
    c+=rgb(clamp((shadow-.81)*6),(69,32,12))
    warm=clamp((luma(188,119,70,78)+luma(532,119,70,78)-.36)*3.1)
    c+=rgb(warm*depth,(184,52,-168))
    c*=clamp(1+fine*.037+coarse*.09-.2*wear-y*.00053)[...,None]
    return byte(c)

def facecard(im):
    face=screenprint(im.rotate(14,resample=Image.Resampling.BICUBIC))
    strip=[(890,-12),(772,148),(844,132),(602,474),(677,439),(500,670)]
    shade=mix(clamp(luma(80,344,555,313)),(4,7,18),(14,27,45))+rgb(coarse+fine*.4,(3,4,5))
    shade+=rgb(clamp((dots+y/480-1.92)*3),(7,10,14))
    plate=byte(shade)
    plate.paste(face,(0,0),byte(255*clamp((430-y-.11*x)/180)))
    p=blank()
    for dx,tint in [(18,'#030915'),(9,'#20d7ff'),(4,'#e4fffa'),(-2,'#0a0d21'),(-9,'#24daff'),(-24,plate)]:
        path=[(-8,-9)]+[(u+dx,v) for u,v in strip]+[(-8,H+9)]
        ink(p,poly(path,flat),tint)
    for v,u,length in [(134,749,296),(145,715,485),(150,554,273),(159,709,267),(168,482,235),(176,644,505),(630,187,426),(606,299,244),(620,206,348)]:
        ox=32 if v<190 else 0
        q=u+ox
        ink(p,poly([(q-length,v+length*.08),(q,v),(q,v+2.6)],flat),'#4bf0ff' if v%2 else '#061222')
    return p
def main_plate():
    p=blank()
    ink(p,box(-40,274,756,466),'#060716')
    cyan=poly([(-48,266),(779,266),(767,398),(716,457),(-48,480)])
    p.alpha_composite(printed(cyan,(0,192,238),(31,239,254)))
    ink(p,poly([(-36,271),(751,271),(751,440),(733,461),(-36,469)]),'#070719')
    fineprint=byte(clamp((dots-1.44)*2)*42*luma(658,358,308,210))
    ink(p,ImageChops.multiply(fineprint,box(-32,275,747,456)),'#415270')
    for i in range(3):
        ink(p,box(742+14*i,295,749+14*i,335-5*i),'#060916')
    m=script('ШУСТРИК',71,298,637,137,6,speedcuts=True)
    extrude(p,m,d=7)
    p.alpha_composite(printed(m,(255,254,233),(239,219,179),298,137,.93,True))
    return p
def top_plate():
    p=blank()
    ink(p,box(-58,199,509,272),'#080919')
    tab=box(-51,204,503,267)
    for i in range(5):tab=screen(tab,box(514+20*i,204,526+20*i,267))
    p.alpha_composite(printed(tab,(255,200,40),(250,136,9),204,68))
    ink(p,small('ЛЕГЕНДАРНЫЙ БОСС',39,217,431,36,3.8),'#06091a')
    ink(p,box(615,199,748,266),'#0a0b1c')
    p.alpha_composite(printed(small('№ 03',630,214,99,35,2),(255,186,22)))
    return p
def bot_plate():
    p=blank()
    ink(p,box(-32,467,675,558),'#050718')
    strip=box(-34,472,669,552)
    p.alpha_composite(printed(strip,(93,245,255),(3,184,250),469,86,.74))
    ink(p,script('«МОЛНИЯ»',176,485,439,53,24),'#08081c')
    bolt=[(98,478),(128,478),(106,504),(128,504),(74,545),(87,516),(65,516)]
    ink(p,poly([(a+16,b) for a,b in bolt]),'#04081c')
    for i in range(3):
        ink(p,box(644-13*i,487,649-13*i,530),'#061322')
    return p

def wordmark():
    p=blank()
    def rake(u,v):return u-(v-292)*.163,v
    for name,x0,width,paint,metal in [
        ('INDUSTRIAL',151,764,((255,254,231),(235,215,181)),'#945227'),
        ('ROGUE',927,452,((255,202,52),(255,134,9)),'#9b3610')
    ]:
        m=script(name,x0,213,width,156,8.75,rake,True)
        extrude(p,m,7,side=metal)
        p.alpha_composite(printed(m,*paint,213,155,1.18,True))
    return p
def endwall():
    steel=mix(luma(786,225,695,386),(4,6,16),(23,33,57))
    steel+=rgb(luma(1160,198,446,215),(10,4,3))
    steel+=rgb(noise(68)*.47+fine*.35+coarse*.58,(3,4,5))
    steel+=rgb(clamp((dots-1.25)*1.6)*clamp((abs(y-310)-130)/130),(8,12,16))
    steel-=rgb(wear,(6,6,6))
    steel+=rgb(clamp((14-np.abs((x+y*1.04)%52-25)))*clamp(21-np.abs(abs(y-324)-296))*.5,(11,18,26))
    steel+=rgb(clamp(2-abs(abs(y-324)-270))*.4,(10,14,21))
    steel+=rgb(clamp(270-(y*.17+x)%1418)*luma(-55,264,670,426)*.23,(4,2,2))
    return byte(steel).convert('RGBA')
def plant():
    p=blank()
    m=small('ЗЕНИТ',485,112,185,31,18,flat)
    m=screen(m,small('ПОЛИГОН 09',796,112,266,31,11,flat))
    p.alpha_composite(printed(m,(161,214,228),chip=.64))
    ink(p,poly([(734,99),(763,99),(743,123),(766,123),(712,159),(726,133),(707,133)],flat),'#2cd4ff')
    for sign in (-1,1):
        for i in range(3):
            u0=768+sign*349
            u1=768+sign*(490-i*27)
            v=113+i*12
            ink(p,poly([(u0,v),(u1,v),(u0,v+4)],flat),'#51ccf4')
    return p
def stamp():
    p=blank()
    def skew(u,v):return u+.078*(v-484),v-.078*(u-768)
    m=mask()
    for h,w,ink_ in [(58,259,255),(51,252,0),(46,247,255),(44,245,0)]:
        drawpoly(m,[skew(768+w*u,484+h*v) for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]],ink_)
    pad=ImageDraw.Draw(m)
    for u,v,r1,r2 in [(576,497,21,12),(566,495,12,11),(586,495,12,11),(576,487,13,12),
                      (550,476,7,9),(566,464,7,10),(584,463,7,10),(602,474,7,9)]:
        a,b=skew(u,v)
        pad.ellipse(((a-r1)*S,(b-r2)*S,(a+r1)*S,(b+r2)*S),255)
    m=screen(done(m),script('172',633,452,168,64,11,skew))
    m=screen(m,small('км/ч',820,456,160,63,5,skew))
    cracked=clamp(1.05-.97*wear-.53*clamp((noise(7)+.33*fine-.48)*.8)-.4*clamp(dots-1.7))
    ink(p,ImageChops.multiply(m,byte(255*cracked)),'#29deff')
    return p
# Physical print plates are animated separately with quick hits and short rebounds.
def kick(p,layer,t,dx,dy=0):
    if t<0:return
    if t>=7:
        paste(p,layer)
        return
    q=(.77,.435,.198,.046,-.016,-.009,.003)[t]
    paste(p,layer,q*dx,q*dy)

def burst(p,t,cx,cy,seed,side=1,cyan=True):
    if t<0 or t>15:return
    r=Random(seed)
    d=ImageDraw.Draw(p)
    for i in range(22):
        a=r.uniform(-1.6,1.6)
        sp=r.uniform(5.2,38)
        ttl=r.randrange(6,16)
        u=math.cos(a)*sp*side
        v=math.sin(a)*sp
        lead=r.uniform(0,1.6)
        j=lead+t*.9
        k=max(0,j-r.uniform(.36,2.1)*(1-t/ttl))
        if t>=ttl:continue
        color=r.choice(['#48e2ff','#ffffff','#00bcf3'] if cyan else ['#ffe19b','#ff801b','#ffe65f'])
        pen=r.choice([1,1,1,2,2,3])
        def path(s):return cx+u*s,cy+v*s*.58+.35*s*s
        d.line((*path(k),*path(j)),color,pen)
def strike(p,t,curve,seed):
    if t<0 or t>7:return
    rng=Random(seed+t//2)
    strength=(.26,.70,1,.75,.29,.12,.17,.04)[t]
    layer=Image.new('L',SZ)
    d=ImageDraw.Draw(layer)
    def branch(a,b,amp,steps):
        if not steps:return [a,b]
        v=((a[0]+b[0])*.5+rng.uniform(-amp,amp),(a[1]+b[1])*.5+rng.uniform(-amp,amp))
        return branch(a,v,.53*amp,steps-1)[:-1]+branch(v,b,.53*amp,steps-1)
    for a,b in zip(curve,curve[1:]):
        z=branch(a,b,16,4)
        d.line(z,210,3)
        idx=rng.randint(4,12)
        u,v=z[idx]
        d.line(branch((u,v),(u+rng.uniform(-44,44),v+rng.uniform(-47,47)),12,3),170,1)
    blur=layer.filter(ImageFilter.GaussianBlur(6))
    halo=ImageChops.add(layer,blur.point(lambda k:k*3))
    ink(p,halo.point(lambda v:v*strength),'#12cfff')
    ink(p,layer.point(lambda v:v*1.35*strength),'#ebffff')
def sheen(p,t,stencil,x0,x1,n=14):
    if t<0 or t>=n:return
    pos=x0+(x1-x0)*t/n
    w=Image.new('L',SZ)
    d=ImageDraw.Draw(w)
    for dx,opacity in [(0,48),(36,68),(109,54)]:
        length=60 if dx==0 else 13
        d.polygon([(pos+dx,0),(pos+dx+length,0),(pos+dx+length-310,H),(pos+dx-310,H)],opacity)
    ink(p,ImageChops.multiply(w,stencil),'#ffffff')
def trace(p,t,dark=False):
    if not 0<=t<=5:return
    d=ImageDraw.Draw(p)
    z=t/5
    rng=Random(1700)
    for i in range(48):
        u=(z*(W+920)-350)+rng.uniform(-620,620)
        v=rng.uniform(-80,H+230)
        ln=rng.uniform(62,672)
        width=rng.uniform(1,6 if i else 24)
        color=rng.choice(['#10243a','#04102a','#0d93ae','#ece9d8'] if dark else ['#47defb','#edfff6','#42d1fa','#0a0c1d'])
        d.polygon([(u,v),(u-ln,v+.08*ln+width),(u-ln*.45,v+.08*ln*.45-width)],color)

class Epilogue:
    def __init__(self,proof):
        hero,pilot=load(proof)
        self.hero=hero.convert('RGBA')
        self.portrait=facecard(pilot)
        self.name=main_plate()
        self.tab=top_plate()
        self.nick=bot_plate()
        self.iris=ImageChops.multiply(self.name.convert('L').point(lambda k:255 if k>162 else 0),self.name.getchannel('A'))
        self.bg=endwall()
        self.brand=wordmark()
        self.sign=plant()
        self.mark=stamp()
        self.gilt=self.brand.convert('L').point(lambda k:255 if k>105 else 0)
    def card(self,t):
        p=self.hero.copy()
        q=(.93,.55,.18,-.009,-.004,0)[min(t,5)]
        paste(p,self.portrait,-q*980)
        strike(p,t-2,[(900,-8),(772,139),(840,137),(695,340),(610,465),(685,433),(509,671)],50)
        kick(p,self.nick,t-7,-990,79)
        kick(p,self.name,t-2,-980,78)
        kick(p,self.tab,t-5,-1240,98)
        trace(p,t-1)
        burst(p,t-6,762,293,902)
        burst(p,t-10,629,489,640,-1,False)
        sheen(p,t-17,self.iris,-138,1200,16)
        strike(p,t-38,[(862,24),(780,135),(838,130),(795,207)],920)
        strike(p,t-41,[(664,466),(616,526),(560,606)],921)
        burst(p,t-43,662,470,701,1,True)
        strike(p,t-77,[(900,-8),(783,137),(840,131),(688,374),(600,472),(672,449),(524,646)],921)
        trace(p,t-81)
        return p
    def end(self,t):
        p=self.bg.copy()
        kick(p,self.brand,t+2,-885)
        kick(p,self.sign,t,0,-203)
        trace(p,t+3,True)
        sheen(p,t-4,self.gilt,-200,1980,14)
        burst(p,t-2,1316,370,104)
        if t>=21:
            if t<=25:
                mag=(1.59,1.31,1.11,.965,1.018)[t-21]
                ox,oy=768,484
                tile=self.mark.crop((480,382,1056,586)).resize((round(576*mag),round(204*mag)),AA)
                if t<24:tile.putalpha(tile.getchannel('A').point(lambda v:v*(.18+.28*(t-21))))
                paste(p,tile,ox-tile.width/2,oy-tile.height/2)
            else:paste(p,self.mark)
        burst(p,t-24,1016,472,107)
        burst(p,t-24,522,500,108,-1)
        if t in (24,25,26):
            p=shift(p,0,(5,-3,1)[t-24])
        if t>53:p=p.point(lambda a:a*(1-rag(t,53,59))**1.25)
        return p
    def frame(self,t):
        p=self.card(t) if t<84 else self.end(t-84)
        return p.convert('RGB')
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--proof',action='store_true')
    parser.add_argument('--preview',action='store_true')
    args=parser.parse_args()
    ep=Epilogue(args.proof or args.preview)
    if args.proof:
        ep.frame(35).save(ROOT/'card.jpg',quality=96,subsampling=0)
        ep.frame(128).save(ROOT/'end.jpg',quality=96,subsampling=0)
        reel=Image.new('RGB',(480*3,202*6))
        for i,t in enumerate((0,2,5,7,12,25,42,80,82,83,84,86,90,105,107,108,119,138)):
            reel.paste(ep.frame(t).resize((480,202),AA),(480*(i%3),202*(i//3)))
        reel.save(ROOT/'proof.jpg',quality=94)
        return
    dst=ROOT/'draft' if args.preview else ROOT.parent/'out'
    dst.mkdir(exist_ok=True)
    for i in range(144):
        im=ep.frame(i)
        if args.preview:im=im.resize((768,324),Image.Resampling.BILINEAR)
        im.save(dst/f'{864+i:04}.jpg',quality=96,subsampling=0)
if __name__=='__main__':main()
