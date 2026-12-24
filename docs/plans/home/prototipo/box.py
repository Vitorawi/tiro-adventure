"""Caixinha da chegada em camadas: caixa aberta, tampa com laço, Tiro subindo (recortado na borda), Tiro com as patas na
borda e o pulo. Tudo na mesma tela de 600x1010, base da caixa em y=990.
Uso: py -X utf8 box.py <pasta de saída> [prancha.png]"""
import sys
from PIL import Image,ImageDraw,ImageFilter,ImageChops
out=sys.argv[1]; src=Image.open("tools/art/entrada/fonte/caixa.png").convert("RGBA"); W,H=src.size; cell=W//6
BOX=[(72,499),(58,491),(61,488),(51,477),(41,464)]   # caixa em cada quadro (medida na fonte)
KEEP=[(30,30),(12,12),(12,44),(16,30),(60,110)]      # folga além da caixa: corta riscos do quadro vizinho
BW,BH,BASE,SRC_BASE=600,1010,990,916
def frame(i):
    l,r=BOX[i]; k=427/(r-l); a,b=KEEP[i]
    c=src.crop((i*cell,0,(i+1)*cell,H)); m=Image.new("L",c.size,0); m.paste(255,(max(3,l-a),0,min(cell-3,r+b),H)); c.putalpha(ImageChops.multiply(c.getchannel("A"),m))
    c=c.convert("RGBa").resize((round(cell*k),round(H*k)),Image.LANCZOS).convert("RGBA")
    f=Image.new("RGBA",(BW,BH)); f.alpha_composite(c,(max(0,round(BW/2-(l+r)/2*k)),round(BASE-SRC_BASE*k))); return f
def cut(im,box): 
    o=Image.new("RGBA",im.size); o.paste(im.crop(box),box[:2]); return o
closed,peek,jump=frame(0),frame(3),frame(4)
opened=cut(jump,(0,668,BW,BH))
LID=784; lid=cut(closed,(0,0,BW,LID))
RIM=738; pup=cut(peek,(0,0,BW,RIM)); m=Image.new("L",(BW,BH),0); d=ImageDraw.Draw(m); d.rectangle((0,0,BW,676),fill=255); d.rectangle((176,660,440,RIM),fill=255); m=m.filter(ImageFilter.GaussianBlur(3)); pup.putalpha(ImageChops.multiply(pup.getchannel("A"),m)); pup=cut(pup,(0,0,BW,RIM))
air=cut(jump,(0,0,BW,667)); ab=air.getchannel("A").point(lambda v:255 if v>30 else 0).getbbox(); print("pulo",ab)
L={"box_open":opened,"box_lid":lid,"box_pup":pup,"box_peek":peek,"box_closed":closed}
for n,f in L.items():
    f.crop((0,400,BW,BH)).save(f"{out}/{n}.webp",quality=90,method=6)
air.crop(ab).save(out+"/box_jump.webp",quality=90,method=6)
if len(sys.argv)>2:
    demo=[closed]
    a=Image.new("RGBA",(BW,BH)); a.alpha_composite(opened); a.alpha_composite(lid); demo.append(a)
    for dy in (150,95,40):
        a=Image.new("RGBA",(BW,BH)); a.alpha_composite(opened); p=Image.new("RGBA",(BW,BH)); p.alpha_composite(pup.crop((0,0,BW,BH-dy)),(0,dy)); a.alpha_composite(cut(p,(0,0,BW,RIM))); demo.append(a)
    demo+= [peek]
    sh=Image.new("RGB",(len(demo)*300,340),(196,150,110))
    for i,f in enumerate(demo):
        t=f.crop((0,330,BW,BH)).resize((300,340),Image.LANCZOS); sh.paste(t,(i*300,0),t)
    sh.save(sys.argv[2])
