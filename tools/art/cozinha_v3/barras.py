"""Medidores, balão e base do Tiro do Cozinhar junto no padrão das pílulas dos minigames (ui/leash/hud).
Uso: py -X utf8 tools/art/cozinha_v3/barras.py   (depois --import no Godot e tools/web_lossy_imports.py)
O perfil da borda (contorno, creme, brilho, sombra) é lido do próprio `track.png`, então as barras novas são da mesma família.
O Tiro parte sempre dos quadros de recorte.py --jogo tiro_chef2.png (rode antes para refazer)."""
from pathlib import Path
import math,sys
import numpy as np
from PIL import Image
R=Path(__file__).resolve().parents[3];U=R/"game/assets/sprites/ui";V=U/"cook_together/v3";H=U/"leash/hud"
def load(p):return np.asarray(Image.open(p).convert("RGBA")).astype(float)
def save(a,n):Image.fromarray(np.clip(a,0,255).round().astype("uint8"),"RGBA").save(V/(n+".png"),optimize=True);print(n,a.shape[1],a.shape[0])
S=3.0                                     # pixels por unidade do jogo
OUT,HOLE=16.0,8.5                         # meia largura da moldura e do furo, em unidades
track=load(H/"track.png");col=track[:,track.shape[1]//2]      # coluna do meio: contorno, creme, sombra, calha
mid=len(col)/2
inner=next(i for i in range(8,int(mid)) if col[i,:3].sum()<col[i-1,:3].sum()-40 and i>8)   # onde o creme acaba
def frame(d,ny):
    """d = distância ao eixo (u); ny = quanto aquele ponto olha para baixo (-1 topo .. 1 base)."""
    t=(OUT-d)/(OUT-HOLE)*inner                                   # linha do track.png
    def pick(rows):
        i=np.clip(t,0,len(rows)-1.001);k=i.astype(int);f=(i-k)[...,None];return rows[k]*(1-f)+rows[k+1]*f
    top,bot=pick(col[:int(mid)]),pick(col[::-1][:int(mid)]);w=((ny+1)/2)[...,None];c=top*(1-w)+bot*w
    c[...,3]*=np.clip((OUT-d)*S+.5,0,1)
    hole=np.clip((HOLE-d)*S+.5,0,1);shade=np.clip(1-(HOLE-d)/3.2,0,1)*105*np.clip((1-ny)/2+.25,0,1)
    a=c[...,3]*(1-hole)+hole*shade
    dark=np.array([70,34,8.]);c[...,:3]=c[...,:3]*(1-hole[...,None])+dark*hole[...,None];c[...,3]=a;return c
def grid(w,h):y,x=np.mgrid[0:int(h*S),0:int(w*S)];return (x+.5)/S,(y+.5)/S
def arc(RAD=213.28,A=.66):
    """Centro do arco em (w/2, RAD+OUT): a tela põe a imagem com o topo em centro.y - RAD - OUT."""
    w=2*RAD*math.sin(A)+2*OUT;h=RAD*(1-math.cos(A))+2*OUT;x,y=grid(w,h);dx=x-w/2;dy=y-(RAD+OUT)
    ang=np.clip(np.arctan2(dx,-dy),-A,A);px,py=RAD*np.sin(ang),-RAD*np.cos(ang);vx,vy=dx-px,dy-py;d=np.hypot(vx,vy)
    save(frame(d,vy/np.maximum(d,1e-6)),"gauge_arc");print("arco",w,h)
def column(L=70):
    x,y=grid(2*OUT,2*OUT+L);vx=x-OUT;vy=y-np.clip(y,OUT,OUT+L);d=np.hypot(vx,vy);n=np.maximum(d,1e-6)
    save(frame(d,(vy+vx*.0)/n),"gauge_col")
def zones():
    f=load(H/"fill.png");c=f[:,f.shape[1]//2];c=c[c[:,3]>200][3:-3]   # brilho do amarelo oficial, trocado de cor
    lum=(c[:,:3]@[.3,.59,.11]);lum/=np.median(lum)
    for n,rgb in {"zone_blue":(112,168,214),"zone_green":(84,196,52),"zone_red":(240,92,66)}.items():
        k=np.clip(lum,.55,1.35)[:,None];base=np.array(rgb,float);q=np.where(k<1,base*k,base+(255-base)*(k-1)*1.5)
        a=np.concatenate([q,np.full((len(q),1),255.)],1);save(np.repeat(a[:,None],8,1),n)
def recolor(a,rgb,ref,keep=None):
    """Tinge o miolo claro, preserva o contorno escuro e o relevo."""
    l=a[...,:3]@[.3,.59,.11];m=np.clip((l-120)/70,0,1)[...,None];k=(l/ref)[...,None];b=np.array(rgb,float)
    q=np.where(k<1,b*np.power(k,1.6),b+(255-b)*(k-1)*2.2);o=a.copy();o[...,:3]=a[...,:3]*(1-m)+q*m;return o
def bubbles():
    b=load(V/"bubble.png")[::-1];save(b,"bubble_down");save(recolor(b,(92,186,44),232),"bubble_down_go")
def stove():
    s=Image.open(Path(__file__).parent/"fonte/fogao.png").convert("RGBA");W,h=s.size
    a=s.crop((0,0,W,int(h*.70)));a=a.crop(a.getchannel("A").point(lambda v:255 if v>20 else 0).getbbox());a.thumbnail((1000,1000),Image.LANCZOS);save(np.asarray(a).astype(float),"stove")
    b=s.crop((0,int(h*.70),W,h));k=np.asarray(b.getchannel("A"))>20;cols=np.nonzero(k.any(0))[0];cuts=np.split(cols,np.nonzero(np.diff(cols)>6)[0]+1)
    for i,g in enumerate([g for g in cuts if len(g)>30]):
        c=b.crop((int(g[0]),0,int(g[-1])+1,b.height));c=c.crop(c.getchannel("A").point(lambda v:255 if v>20 else 0).getbbox());c.thumbnail((110,110),Image.LANCZOS);save(np.asarray(c).astype(float),"potato_cube_%d"%(i+1))
def small():
    m=load(U/"lake/marker.png");r=m[...,0]/255*(1);hi=np.clip((m[...,0]-m[...,1])/200,0,1)[...,None]
    l=(m[...,:3].max(-1)/235)[...,None];g=m.copy();g[...,:3]=m[...,:3]*(1-hi)+np.clip(np.array([255,201,48.])*l,0,255)*hi
    dark=(m[...,0]<150)[...,None];g[...,:3]=np.where(dark,np.array([110,56,10.]),g[...,:3]);save(g,"pointer")
    s=load(U/"yard/ball/star.png");save(s,"star_on")                 # a estrelinha sorridente da Bolinha
    l=(s[...,:3]@[.3,.59,.11])[...,None];o=s.copy();o[...,:3]=np.where(l>70,np.array([232,216,192.])*np.clip(.55+l/430,0,1.08),np.array([150,122,96.]))
    edge=(s[...,3]>60)[...,None]&(l<=110);o[...,:3]=np.where(edge,np.array([150,112,74.]),o[...,:3]);save(o,"star_off")
    p=load(H/"pill.png");h=p.shape[0];save(np.concatenate([p[:,:h//2],p[:,-(h//2):]],1),"circle")
def base(LINE=440):
    """As patas passam por cima da beirada da mesa; o tronco (cortado reto na folha) acaba na linha da mesa."""
    for f in sorted(V.glob("chef_*.png")):
        a=load(f);al=a[...,3]>110;h,w=al.shape
        low=np.array([np.nonzero(al[:,x])[0].max() if al[:,x].any() else 0 for x in range(w)])
        paw=(low>=453).astype(float) if "party" not in f.stem else np.zeros(w)
        paw=np.convolve(np.pad(paw,4,mode="edge"),np.ones(9)/9,"valid");y=np.arange(h)[:,None]
        end=LINE+paw[None]*(h-LINE);a[...,3]*=np.clip(end-y+.5,0,1);Image.fromarray(a.round().astype("uint8"),"RGBA").save(f,optimize=True)
        print(f.stem,int((paw>.5).sum()))
arc();column();zones();bubbles();small();stove()
if "--tiro" in sys.argv:base()
