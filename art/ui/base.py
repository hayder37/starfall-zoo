import math
from PIL import Image, ImageDraw
SS=4; W=256*SS
OUT=(28,14,48,255)
def C(h,a=255): return tuple(int(h[i:i+2],16) for i in (1,3,5))+(a,)
def new(): 
    im=Image.new("RGBA",(W,W),(0,0,0,0)); return im, ImageDraw.Draw(im)
def fin(im,name): im.resize((256,256),Image.LANCZOS).save(name)
OW=int(5.5*SS)
def star_pts(cx,cy,r,ri,rot=-90):
    pts=[]
    for k in range(10):
        a=math.radians(rot+k*36); rr=r if k%2==0 else ri
        pts.append((cx+math.cos(a)*rr,cy+math.sin(a)*rr))
    return pts
def sparkle(d,x,y,r,col=(255,255,255,255)):
    d.polygon([(x,y-r),(x+r*0.22,y-r*0.22),(x+r,y),(x+r*0.22,y+r*0.22),(x,y+r),(x-r*0.22,y+r*0.22),(x-r,y),(x-r*0.22,y-r*0.22)],fill=col)

def coin(d,cx,cy,r,squash=0.82,th=0.22):
    ry=r*squash; t=r*th
    # canto
    d.ellipse([cx-r,cy-ry+t,cx+r,cy+ry+t],fill=C("#c7820f"),outline=OUT,width=OW)
    d.rectangle([cx-r+OW/2,cy,cx+r-OW/2,cy+t],fill=C("#c7820f"))
    d.line([(cx-r+OW/4,cy),(cx-r+OW/4,cy+t)],fill=OUT,width=OW)
    d.line([(cx+r-OW/4,cy),(cx+r-OW/4,cy+t)],fill=OUT,width=OW)
    for k in range(1,9):  # muescas del canto
        x=cx-r+2*r*k/9; dy=math.sqrt(max(0,1-((x-cx)/r)**2))*ry
        d.line([(x,cy+dy+t*0.15),(x,cy+dy+t*0.85)],fill=C("#9a5f08"),width=int(2*SS))
    # cara
    d.ellipse([cx-r,cy-ry,cx+r,cy+ry],fill=C("#ffc83a"),outline=OUT,width=OW)
    d.ellipse([cx-r*0.78,cy-ry*0.78,cx+r*0.78,cy+ry*0.78],fill=C("#ffd85e"),outline=C("#d99a1c"),width=int(3*SS))
    # estrella en relieve
    sp=[(x,cy+(y-cy)*squash) for x,y in star_pts(cx,cy,r*0.5,r*0.22)]
    sp2=[(x+r*0.04,y+r*0.05) for x,y in sp]
    d.polygon(sp2,fill=C("#d99a1c"))
    d.polygon(sp,fill=C("#fff0a8"),outline=C("#c7820f"),width=int(2.5*SS))
    # brillo
    d.arc([cx-r*0.88,cy-ry*0.88,cx+r*0.88,cy+ry*0.88],200,250,fill=(255,255,255,230),width=int(6*SS))

def icon_coin1():
    im,d=new(); d.ellipse([W*0.2,W*0.78,W*0.8,W*0.9],fill=(0,0,0,70))
    coin(d,W/2,W*0.46,W*0.36); sparkle(d,W*0.82,W*0.2,W*0.07); fin(im,"i_coin1.png")
def icon_coin3():
    im,d=new(); d.ellipse([W*0.12,W*0.8,W*0.88,W*0.92],fill=(0,0,0,70))
    coin(d,W*0.33,W*0.62,W*0.24); coin(d,W*0.67,W*0.62,W*0.24); coin(d,W*0.5,W*0.36,W*0.27)
    sparkle(d,W*0.85,W*0.18,W*0.06); sparkle(d,W*0.15,W*0.3,W*0.04); fin(im,"i_coin3.png")

def iso(d,cx,cy,s,h,top,left,right,ow=OW,fill_only=False):
    T=[(cx,cy-s*0.55),(cx+s,cy),(cx,cy+s*0.55),(cx-s,cy)]
    L=[(cx-s,cy),(cx,cy+s*0.55),(cx,cy+s*0.55+h),(cx-s,cy+h)]
    R=[(cx+s,cy),(cx,cy+s*0.55),(cx,cy+s*0.55+h),(cx+s,cy+h)]
    for poly,col in ((L,left),(R,right),(T,top)):
        d.polygon(poly,fill=col,outline=None if fill_only else OUT,width=ow)
    return T,L,R
def icon_potion(liq,liq2,name,kind):
    im,d=new(); cx=W/2
    d.ellipse([W*0.18,W*0.84,W*0.82,W*0.95],fill=(0,0,0,70))
    s=W*0.3; cy=W*0.42; h=W*0.34
    # vidrio
    T,L,R=iso(d,cx,cy,s,h,C("#dff4ff"),C("#bfe6ff"),C("#9fd2f2"))
    # líquido (parte de abajo)
    lv=h*0.42; cyl=cy+lv
    iso(d,cx,cyl,s*0.86,h-lv-s*0.08,C(liq2),C(liq),tuple(int(v*0.8) for v in C(liq)[:3])+(255,),ow=0,fill_only=True)
    # superficie del líquido
    d.polygon([(cx,cyl-s*0.47),(cx+s*0.86,cyl),(cx,cyl+s*0.47),(cx-s*0.86,cyl)],fill=C(liq2))
    # re-borde del vidrio
    for poly in (L,R,T): d.polygon(poly,outline=OUT,width=OW)
    # burbujas
    for bx,by,br in ((-0.35,0.75,0.05),(-0.2,0.6,0.035),(0.3,0.8,0.04)):
        d.ellipse([cx+bx*s-br*W,cyl+by*h*0.5-br*W,cx+bx*s+br*W,cyl+by*h*0.5+br*W],fill=(255,255,255,200))
    # brillo del vidrio
    d.polygon([(cx-s*0.8,cy+s*0.15),(cx-s*0.62,cy+s*0.25),(cx-s*0.62,cy+s*0.25+h*0.6),(cx-s*0.8,cy+s*0.15+h*0.6)],fill=(255,255,255,170))
    # cuello y corcho
    ns=s*0.36; ny=cy-s*0.55-W*0.02
    iso(d,cx,ny-W*0.02,ns,W*0.07,C("#dff4ff"),C("#bfe6ff"),C("#9fd2f2"))
    iso(d,cx,ny-W*0.1,ns*1.12,W*0.065,C("#c98d55"),C("#a86b38"),C("#8a5428"))
    # etiqueta en la cara derecha
    lx,ly=cx+s*0.5,cy+s*0.275+h*0.45
    lw=s*0.36
    d.ellipse([lx-W*0.085,ly-W*0.06,lx+W*0.085,ly+W*0.1],fill=C('#fff6dc'),outline=OUT,width=int(3.5*SS))
    sx,sy=lx,ly+W*0.02
    if kind=="money":
        coin(d,sx,sy,W*0.06,0.8,0.2)
    else:
        for a in range(4):
            ang=a*math.pi/2+math.pi/4; px,py=sx+math.cos(ang)*W*0.028,sy+math.sin(ang)*W*0.028
            d.ellipse([px-W*0.028,py-W*0.028,px+W*0.028,py+W*0.028],fill=C("#3fbf55"),outline=OUT,width=int(2*SS))
    sparkle(d,W*0.84,W*0.22,W*0.06); sparkle(d,W*0.16,W*0.32,W*0.04)
    fin(im,name)

def egg_shape(cx,cy,rx,ry,n=120):
    pts=[]
    for k in range(n):
        t=2*math.pi*k/n; x=math.cos(t); y=math.sin(t)
        # más ancho abajo
        w=rx*(1+0.13*y)
        pts.append((cx+x*w,cy+y*ry))
    return pts
def icon_egg(name,base,dark,light,pattern,pcol):
    im,d=new(); cx=W/2; cy=W*0.5; rx=W*0.3; ry=W*0.38
    d.ellipse([W*0.2,W*0.84,W*0.8,W*0.94],fill=(0,0,0,70))
    pts=egg_shape(cx,cy,rx,ry)
    d.polygon(pts,fill=C(base))
    # sombra a la derecha (capa con máscara)
    mask=Image.new("L",im.size,0); md=ImageDraw.Draw(mask); md.polygon(pts,fill=255)
    sh=Image.new("RGBA",im.size,(0,0,0,0)); sd=ImageDraw.Draw(sh)
    sd.polygon(egg_shape(cx+rx*0.35,cy+ry*0.12,rx*0.95,ry*0.98),fill=C(dark))
    sd.polygon(egg_shape(cx-rx*0.05,cy,rx*0.92,ry*0.97),fill=(0,0,0,0))
    pat=Image.new("RGBA",im.size,(0,0,0,0)); pd=ImageDraw.Draw(pat)
    if pattern=="stars":
        for (x,y,r) in ((-0.35,-0.35,0.12),(0.3,-0.05,0.15),(-0.2,0.35,0.13),(0.35,0.5,0.09),(0.05,-0.7,0.08)):
            pd.polygon(star_pts(cx+x*rx,cy+y*ry,r*W*0.5,r*W*0.22),fill=C(pcol),outline=OUT,width=int(3*SS))
    elif pattern=="spots":
        for (x,y,r) in ((-0.3,-0.4,0.1),(0.35,-0.1,0.13),(-0.25,0.3,0.12),(0.3,0.55,0.08),(0.0,-0.75,0.06)):
            pd.ellipse([cx+x*rx-r*W*0.5,cy+y*ry-r*W*0.45,cx+x*rx+r*W*0.5,cy+y*ry+r*W*0.45],fill=C(pcol))
    elif pattern=="zig":
        for yy in (-0.25,0.3):
            zz=[]
            for k in range(9):
                x=-1.1+k*0.275; y=yy+(0.12 if k%2 else -0.12)
                zz.append((cx+x*rx,cy+y*ry))
            pd.line(zz,fill=C(pcol),width=int(14*SS),joint="curve")
    elif pattern=="camo":
        for (x,y,r) in ((-0.3,-0.35,0.16),(0.3,-0.1,0.18),(-0.2,0.35,0.17),(0.4,0.5,0.12),(0.05,-0.75,0.1),(-0.55,0.05,0.12)):
            pd.rectangle([cx+x*rx-r*W*0.45,cy+y*ry-r*W*0.32,cx+x*rx+r*W*0.45,cy+y*ry+r*W*0.32],fill=C(pcol))
    sh2=Image.new("RGBA",im.size,(0,0,0,0)); s2=ImageDraw.Draw(sh2)
    s2.polygon(egg_shape(cx,cy,rx,ry),fill=C(dark))
    s2.polygon(egg_shape(cx-rx*0.16,cy-ry*0.04,rx*0.9,ry*0.96),fill=(0,0,0,0))
    layer=Image.alpha_composite(pat,Image.new("RGBA",im.size,(0,0,0,0)))
    im.alpha_composite(Image.composite(layer,Image.new("RGBA",im.size,(0,0,0,0)),mask))
    im.alpha_composite(Image.composite(sh2,Image.new("RGBA",im.size,(0,0,0,0)),mask))
    d=ImageDraw.Draw(im)
    # brillo
    d.ellipse([cx-rx*0.62,cy-ry*0.72,cx-rx*0.22,cy-ry*0.28],fill=C(light,235))
    d.ellipse([cx-rx*0.5,cy-ry*0.22,cx-rx*0.38,cy-ry*0.1],fill=C(light,225))
    d.polygon(pts,outline=OUT,width=OW)
    sparkle(d,W*0.82,W*0.2,W*0.06); fin(im,name)

def icon_gem():
    im,d=new(); cx=W/2; cy=W*0.42
    d.ellipse([W*0.2,W*0.84,W*0.8,W*0.94],fill=(0,0,0,70))
    w=W*0.36; top=cy-W*0.18; mid=cy; bot=cy+W*0.38
    crown=[(cx-w*0.55,top),(cx+w*0.55,top),(cx+w,mid),(cx-w,mid)]
    d.polygon(crown,fill=C("#8ff0ff"))
    d.polygon([(cx-w*0.55,top),(cx-w*0.2,top),(cx-w*0.45,mid),(cx-w,mid)],fill=C("#c9fbff"))
    d.polygon([(cx+w*0.2,top),(cx+w*0.55,top),(cx+w,mid),(cx+w*0.45,mid)],fill=C("#4fd0f0"))
    d.polygon([(cx-w,mid),(cx+w,mid),(cx,bot)],fill=C("#3cc0ea"))
    d.polygon([(cx-w,mid),(cx-w*0.45,mid),(cx,bot)],fill=C("#7fe4ff"))
    d.polygon([(cx+w*0.45,mid),(cx+w,mid),(cx,bot)],fill=C("#2196c8"))
    for a,b in (((cx-w*0.2,top),(cx-w*0.45,mid)),((cx+w*0.2,top),(cx+w*0.45,mid)),((cx-w*0.45,mid),(cx,bot)),((cx+w*0.45,mid),(cx,bot)),((cx-w,mid),(cx+w,mid))):
        d.line([a,b],fill=C("#1b6f99"),width=int(3*SS))
    d.polygon([(cx-w*0.55,top),(cx+w*0.55,top),(cx+w,mid),(cx,bot),(cx-w,mid)],outline=OUT,width=OW)
    sparkle(d,cx-w*0.35,top+W*0.05,W*0.05); sparkle(d,W*0.84,W*0.18,W*0.07); sparkle(d,W*0.16,W*0.3,W*0.045)
    fin(im,"i_gem.png")

