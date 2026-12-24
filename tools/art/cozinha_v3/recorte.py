"""Recorta as folhas do Cozinhar junto v3. Uso: py -X utf8 tools/art/cozinha_v3/recorte.py [--jogo] [folha.png ...]
Sem --jogo grava os webp da prévia; com --jogo grava os PNG em game/assets/sprites/ui/cook_together/v3/."""
from pathlib import Path
import sys
from PIL import Image, ImageChops, ImageFilter
R=Path(__file__).resolve().parent;F=R/"fonte";O=R/"previa"/"img";O.mkdir(parents=True,exist_ok=True)
G=R.parents[2]/"game/assets/sprites/ui/cook_together"
JOGO="--jogo" in sys.argv;V=G/"v3"
def save(im,n,mx,q=88):
    im=im.copy();im.thumbnail((mx,mx),Image.LANCZOS)
    if JOGO:V.mkdir(exist_ok=True);im.save(V/(n+".png"),optimize=True);print(n,im.size);return
    im.save(O/(n+".webp"),quality=q,method=6);print(n,im.size,(O/(n+".webp")).stat().st_size)
def cells(file,cols,rows,names,mx):
    """Cada peça solta da folha vai inteira para a célula do centro dela (as peças passam um pouco da célula)."""
    s=Image.open(F/file).convert("RGBA");k=6;w,h=s.width//k,s.height//k
    lab=s.getchannel("A").resize((w,h),Image.BOX).point(lambda v:255 if v>16 else 0)
    px=lab.load();groups={}
    for y in range(h):
        for x in range(w):
            if px[x,y]!=255:continue
            stack=[(x,y)];px[x,y]=1;pts=[]
            while stack:
                cx,cy=stack.pop();pts.append((cx,cy))
                for nx,ny in((cx+1,cy),(cx-1,cy),(cx,cy+1),(cx,cy-1)):
                    if 0<=nx<w and 0<=ny<h and px[nx,ny]==255:px[nx,ny]=1;stack.append((nx,ny))
            if len(pts)<8:continue
            mx_=sum(q[0] for q in pts)/len(pts);my=sum(q[1] for q in pts)/len(pts)
            groups.setdefault(int(my*rows/h)*cols+int(mx_*cols/w),[]).extend(pts)
    for i,name in enumerate(names):
        if name=="_":continue
        m=Image.new("L",(w,h),0);mp=m.load()
        for q in groups[i]:mp[q]=255
        m=m.filter(ImageFilter.MaxFilter(3)).resize(s.size,Image.NEAREST)
        im=s.copy();im.putalpha(ImageChops.multiply(s.getchannel("A"),m));save(im.crop(im.getchannel("A").getbbox()),name,mx[i] if isinstance(mx,list) else mx)
SHEETS={
 "tiro_chef.png":(2,2,["tiro_happy","tiro_sniff","tiro_wow","tiro_oops"],560),
 "ingredientes.png":(3,3,["pumpkin","pumpkin_open","egg","egg_crack","egg_open","corn","corn_bare","banana","oat"],480),
 "utensilios.png":(2,2,["pot","bowl","spoon","cup"],[760,760,560,460]),
 "guarnicoes.png":(4,3,["g_ear","g_eyes","g_egg","g_flower","g_petal","g_corn","g_parsley","g_leaf","g_banana","g_cookie","g_tongue","g_flakes"],240),
 "ossinho.png":(2,1,["g_bone","g_paw"],300),
 "legumes.png":(2,3,["potato","potato_slice","zucchini","zucchini_slice","sweet_potato","sweet_potato_slice"],[800,200,800,200,800,200]),
 "interface.png":(2,5,["btn_green","btn_green_down","btn_red","btn_red_down","bubble","plate_green","arrow_turn","arrow","_","_"],[480]*6+[300]*4),
 "empratar.png":(2,2,["tongs","bottle","cloche","tray"],[480,420,640,760]),
}
only=[a for a in sys.argv[1:] if a!="--jogo"]          # ex.: py recorte.py guarnicoes.png empratar.png
for f,a in SHEETS.items():
    if not only or f in only:cells(f,*a)
def tiro():
    """16 quadros do Tiro cozinheiro no mesmo recorte: linha do balcão e meio do corpo sempre no mesmo ponto."""
    s=Image.open(F/"tiro_chef2.png").convert("RGBA");c=s.width//4
    names=["idle","blink_1","blink_2","tilt","happy","laugh","party_1","party_2","sniff_1","sniff_2","lick_1","lick_2","oops","shy","point","wave"]
    W,H=500,500                                            # recorte (px da folha), com a linha do balcão em H-10
    for i,n in enumerate(names):
        cell=s.crop((i%4*c,i//4*c-32,i%4*c+c,i//4*c+c));px=cell.getchannel("A").point(lambda v:255 if v>40 else 0)
        # limpa sobras da célula vizinha: fica só a maior mancha
        k=8;m=px.resize((c//k,cell.height//k),Image.BOX).point(lambda v:255 if v>40 else 0);q=m.load();best=[]
        for y in range(m.height):
            for x in range(m.width):
                if q[x,y]!=255:continue
                st=[(x,y)];q[x,y]=1;pts=[]
                while st:
                    a,b=st.pop();pts.append((a,b))
                    for d,e in((a+1,b),(a-1,b),(a,b+1),(a,b-1)):
                        if 0<=d<m.width and 0<=e<m.height and q[d,e]==255:q[d,e]=1;st.append((d,e))
                if len(pts)>len(best):best=pts
        mask=Image.new("L",m.size,0);mp=mask.load()
        for z in best:mp[z]=255
        cell.putalpha(ImageChops.multiply(cell.getchannel("A"),mask.filter(ImageFilter.MaxFilter(3)).resize(cell.size,Image.NEAREST)))
        x0,y0,x1,y1=cell.getchannel("A").point(lambda v:255 if v>40 else 0).getbbox()
        if n not in("party_1","party_2"):y1-=9              # patinhas passam um pouco da linha
        foot=cell.getchannel("A").crop((0,y1-40,c,y1-8)).point(lambda v:255 if v>128 else 0).getbbox()
        cx=(foot[0]+foot[2])//2
        out=Image.new("RGBA",(W,H));out.paste(cell,(W//2-cx,H-10-y1));save(out,"chef_"+n,460)
if not only or "tiro_chef2.png" in only:tiro()
if JOGO and "fundo.png" in only:save(Image.open(F/"fundo.png").convert("RGB"),"kitchen",1755)
if not only:
    save(Image.open(F/"fundo.png").convert("RGB"),"bg",1755,84)
    for n in["board","carrot","slice_1","slice_2","slice_3","cube_1","cube_2","cube_3","hand","steam","drop","sparkle","puree","parsley"]:
        save(Image.open(G/(n+".png")).convert("RGBA"),n,800)
