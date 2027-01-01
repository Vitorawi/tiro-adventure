# Recorta as peças do Scenario (arte/fonte) para arte/nova. Limiar de alfa + componentes ligados.
import numpy as np, sys
from PIL import Image
from scipy import ndimage as nd
F="arte/fonte/"; O="arte/nova/"
import os; os.makedirs(O,exist_ok=True)
def clean(im,t=40):
    a=np.array(im.convert("RGBA")); al=a[...,3].astype(float); al=np.clip((al-t)*255/(255-t-15),0,255); a[...,3]=al.astype(np.uint8); return a
def parts(a,minpx,grow=6):
    m=nd.binary_dilation(a[...,3]>60,iterations=grow); l,n=nd.label(m); r=[]
    for k,s in enumerate(nd.find_objects(l),1):
        c=a[s].copy(); c[...,3]=np.where(l[s]==k,c[...,3],0)
        if (c[...,3]>60).sum()<minpx: continue
        ys,xs=np.where(c[...,3]>20); r.append((s[1].start+xs.min(),s[0].start+ys.min(),c[ys.min():ys.max()+1,xs.min():xs.max()+1]))
    return r
NAMES={0:"medalha",1:"barra",2:"bandeja",3:"placa",4:"cartao",5:"cartao_verde",6:"verde",7:"laranja",10:"lampada",11:"seta"}
def save(c,n,side=None):
    im=Image.fromarray(c) if not isinstance(c,Image.Image) else c
    if side and max(im.size)>side: k=side/max(im.size); im=im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS)
    im.save(O+n+".png")
def trim(c):
    ys,xs=np.where(c[...,3]>20); return c[ys.min():ys.max()+1,xs.min():xs.max()+1]
def small(c): return np.array(Image.fromarray(c).convert("RGBA").resize((135,135))).astype(float)
def main():
    P=parts(clean(Image.open(F+"pecas.png")),2000)
    for k,n in NAMES.items(): save(P[k][2],n)
    for k,cuts in {8:[("presente_aberto",0,231),("cesta",233,472)],9:[("disco",0,211),("disco_on",214,449),("presente",453,653)]}.items():
        for n,a,b in cuts: save(trim(P[k][2][:,a:b]),n)
    # Poses: mesma escala, pés na mesma linha; o piscar encaixa em cima do parado.
    M=parts(clean(Image.open(F+"poses.png")),8000,3); ref=None
    for n,k in dict(parado=1,pisca=0,aponta=2,pensa=3,festa=4,cochicha=5).items():
        x,y,c=M[k]; h,w=c.shape[:2]; lo=c[int(h*.8):,:,3]>60; xs=np.where(lo)[1]; cx=int((xs.min()+xs.max())/2)
        q=np.zeros((560,640,4),np.uint8); ox=320-cx; oy=555-h
        if n=="pisca":
            best=None
            for dx in range(-8,9):
                for dy in range(-6,7):
                    t=np.zeros_like(q); t[oy+dy:oy+dy+h,ox+dx:ox+dx+w]=c[:max(0,560-oy-dy)] if oy+dy+h>560 else c
                    d=np.abs(t[300:540:3,100:540:3].astype(int)-ref[300:540:3,100:540:3]).sum()
                    if best is None or d<best[0]: best=(d,dx,dy,t)
            q=best[3]; print("pisca",best[1:3])
        else: q[oy:oy+h,max(0,ox):ox+w]=c[:,max(0,-ox):][:, :640-max(0,ox)]
        if n=="parado": ref=q.astype(int)
        save(q,"m_"+n)
    # Caixas: o mesmo recorte para as quatro e para a tampa.
    X0,Y0,X1,Y1=0,60,1536,760
    for k in range(4): save(clean(Image.open(F+("caixa.png" if not k else f"caixa{k}.png")))[Y0:Y1,X0:X1],f"caixa{k}",1120)
    f=clean(Image.open(F+"fechada.png")); save(f[Y0:Y1,X0:X1],"fechada",1120)
main()
