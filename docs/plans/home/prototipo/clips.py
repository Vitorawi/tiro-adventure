# Reduz as folhas do Tiro para o prototipo: cada quadro vai para a mesma tela virtual (1016x857) do jogo.
import re,sys,os,json
from PIL import Image
OUT=sys.argv[1]
SRC="game/assets/sprites/characters/tiro_pet_puppy_animaref/"
t=open("game/scripts/ui/animaref_clips.gd",encoding="utf8").read()
p=open("game/scripts/ui/animaref_pack.gd",encoding="utf8").read()
num=r"-?[\d.]+"
def rects(txt): return [tuple(float(v) for v in m) for m in re.findall(r"Rect2\((%s), (%s), (%s), (%s)\)"%((num,)*4),txt)]
def const(name):
    i=t.index("const %s"%name); j=t.find("\nconst ",i+5); k=t.find("\nstatic func",i+5)
    e=min([v for v in (j,k) if v>0]); return t[i:e]
layouts={}
for m in re.finditer(r'&"(\w+)": \[Vector2\((%s), (%s)\), Rect2\((%s), (%s), (%s), (%s)\)\]'%((num,)*6),const("LAYOUTS")):
    layouts[m[1]]=((float(m[2]),float(m[3])),tuple(float(m[i]) for i in range(4,8)))
clips={m[1]:[float(v) for v in m[2].split(",")] for m in re.finditer(r'&"(\w+)": \[([\d., ]+)\]',const("CLIPS"))}
pack={}
for m in re.finditer(r'&"(\w+)": \{"crop": Rect2\((%s), (%s), (%s), (%s)\), "cell": Vector2\((%s), (%s)\), "scale": Vector2\((%s), (%s)\)\}'%((num,)*8),p):
    pack[m[1]]=dict(crop=tuple(float(m[i]) for i in range(2,6)),cell=(float(m[6]),float(m[7])),scale=float(m[8]))
def group(name):
    out={}
    seg=const(name)
    for m in re.finditer(r'&"(\w+)": \[(.*?)\]',seg,re.S): out[m[1]]=rects(m[2])
    return out
margins={"eat_exit":rects(const("EXIT_MARGINS")),"bath":rects(const("BATH_MARGINS")),"play_ball":rects(const("BALL_MARGINS"))}
for g in ("SLEEP_MARGINS","REACTION_MARGINS","BELLY_MARGINS"): margins.update(group(g))
# box na tela 360x780: 512x432.76 centralizado em x=180, pes em 0.81 -> escala da tela virtual
want={"idle_breathe":1,"eat_enter":2,"eat_loop":2,"eat_exit":2,"bath":2,"play_ball":2,"sleep_enter":2,"sleep_loop":2,"sleep_exit":2,"pet_head":2}
BASE=1.5
info={}
for clip,step in want.items():
    RES=1.25 if clip=='play_ball' else BASE
    if len(sys.argv)>2 and clip not in sys.argv[2].split(','): continue
    size,base=layouts[clip]; pk=pack.get(clip); cell=pk["cell"] if pk else size
    paged=clip in("bath","play_ball"); cols=3 if clip=="play_ball" else 6
    sheets=[Image.open(SRC+clip+("_0" if paged else "")+".png").convert("RGBA")]
    if paged: sheets.append(Image.open(SRC+clip+"_1.png").convert("RGBA"))
    n=len(clips[clip]); idx=list(range(0,n,step)); placed=[]
    for i in idx:
        s=sheets[1] if paged and i>=18 else sheets[0]; li=i%18 if paged else i
        x=(li%cols)*cell[0]; y=(li//cols)*cell[1]
        im=s.crop((round(x),round(y),round(x+cell[0]),round(y+cell[1])))
        m=margins[clip][i] if clip in margins else base
        canvas=(size[0]+m[2],size[1]+m[3])
        cx,cy=(pk["crop"][0],pk["crop"][1]) if pk else (0,0)
        sc=pk["scale"] if pk else 1.0
        k=min(512/canvas[0],432.76/canvas[1])            # tela virtual -> px do jogo
        ox=(512-canvas[0]*k)/2; oy=(432.76-canvas[1]*k)/2
        rx=ox+(m[0]+cx)*k; ry=oy+(m[1]+cy)*k; w=im.width/sc*k; h=im.height/sc*k
        placed.append((im,rx,ry,w,h))
    # recorte comum
    boxes=[]
    for im,rx,ry,w,h in placed:
        b=im.getchannel("A").point(lambda v:255 if v>6 else 0).getbbox()
        fx=w/im.width; fy=h/im.height
        boxes.append((rx+b[0]*fx,ry+b[1]*fy,rx+b[2]*fx,ry+b[3]*fy))
    L=min(b[0] for b in boxes)-1; T=min(b[1] for b in boxes)-1; R=max(b[2] for b in boxes)+1; B=max(b[3] for b in boxes)+1
    cw=int((R-L)*RES+.999); ch=int((B-T)*RES+.999); c=3 if clip=='play_ball' else 6
    rows=(len(idx)+c-1)//c
    sheet=Image.new("RGBA",(cw*c,ch*rows),(0,0,0,0))
    for q,(im,rx,ry,w,h) in enumerate(placed):
        tw=max(1,round(w*RES)); th=max(1,round(h*RES))
        a=im.convert("RGBa").resize((tw,th),Image.LANCZOS).convert("RGBA")
        cellim=Image.new("RGBA",(cw,ch),(0,0,0,0)); cellim.paste(a,(round((rx-L)*RES),round((ry-T)*RES)))
        sheet.paste(cellim,((q%c)*cw,(q//c)*ch))
    f=os.path.join(OUT,"t_"+clip+".webp"); sheet.save(f,quality=82,method=5,alpha_quality=90)
    info[clip]=dict(x=round(L,2),y=round(T,2),w=cw/RES,h=ch/RES,cols=c,n=len(idx),ms=round(clips[clip][0]*1000*step),src="t_"+clip+".webp")
    print(clip,sheet.size,os.path.getsize(f)//1024,"KB",info[clip])
old=json.load(open(os.path.join(OUT,"clips.json"))) if os.path.exists(os.path.join(OUT,"clips.json")) else {}
old.update(info); old.pop("head_tilt",None)
json.dump(old,open(os.path.join(OUT,"clips.json"),"w")); print(json.dumps(old))
