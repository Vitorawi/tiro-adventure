"""Montar ("empratamento de chef"): equilíbrio pelo robô, dedo torto no creme, ponteiro real (arrasto relativo) e capturas.
Uso: py teste_montar.py [sim torto real fotos]  (3 processos; cada um abaixo de ~1 minuto)."""
import sys,threading,http.server,functools,time
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from playwright.sync_api import sync_playwright
B=Path(__file__).resolve().parent;R=str(B/"previa");OUT=B.parents[2]/"build/screenshots/cozinha_v3_previa3"
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(s,*a):pass
class Sv(http.server.ThreadingHTTPServer):request_queue_size=200
sv=Sv(("127.0.0.1",0),functools.partial(H,directory=R));threading.Thread(target=sv.serve_forever,daemon=True).start()
def page(p,w=390,h=760):
    b=p.chromium.launch(channel="chrome");pg=b.new_page(viewport={"width":w,"height":h});er=[]
    pg.on("pageerror",lambda e:er.append(str(e)[:200]));pg.on("console",lambda m:m.type=="error" and er.append(m.text[:200]))
    pg.goto(f"http://127.0.0.1:{sv.server_port}/index.html");pg.wait_for_function("window.__cook&&window.__cook.ready",timeout=20000);return b,pg,er

SIM="""(n)=>{const o=[];for(const q of [0,1,2])for(const l of [1,5,9]){const st=[0,0,0,0],dev=[];let f=0,m=0,t=0,fr=[],tmax=0,m2=[0,0,0],tt=0,c=[0,0,0],nd=0;
 for(const d of [0,1,2])for(let i=0;i<(q==2?2:n);i++){const r=__cook.simulate(d,l,q);st[r.stars]++;f+=r.frac;fr.push(r.frac);m+=r.parts[2];t+=r.time;tt++;m2[d]+=r.stages[2];tmax=Math.max(tmax,r.stages[2]);dev.push(...r.cream);if(!r.done)nd++}
 fr.sort((a,b)=>a-b);const k=tt/3;o.push(`${['lento  ','medio  ','perfeito'][q]} nivel ${l}: estrelas 1/2/3 = ${st.slice(1).join('/')} (3★ ${Math.round(100*st[3]/tt)}%)  barra ${(f/tt).toFixed(3)} (p25 ${fr[Math.floor(tt*.25)].toFixed(3)} p45 ${fr[Math.floor(tt*.45)].toFixed(3)} p65 ${fr[Math.floor(tt*.65)].toFixed(3)})  montar ${(m/tt).toFixed(2)}  etapa Montar(s) ${m2.map(v=>(v/k).toFixed(1)).join('/')} max ${tmax.toFixed(1)}  partida ${(t/tt).toFixed(1)}s  desvio creme ${(dev.reduce((a,b)=>a+b,0)/dev.length).toFixed(1)}${nd?' INCOMPLETAS '+nd:''}`)}return o}"""

# dedo torto: segue o caminho com deslocamento/tremor; o dedo anda no referencial próprio (arrasto relativo), começando na madeira
TORTO="""(o)=>{seen.cream=1;sim=true;const out=[];
 for(const d of [0,1,2]){startMatch(d,o.lvl);bot=null;enterStage(2);G.trans=0;const S=G.s;S.level=CONFIG.plate.pourTarget;S.step='cream';
  const g=S.geo(),path=S.path,N=path.length,gain=CONFIG.plate.cream.gain;let s=0,t=0,i=0,ph=1.3;
  while(S.step==='cream'&&t<30){t+=1/120;i++;
   if(!finger.down){pDown(180,V.H-30);continue}
   s=Math.min(N-1,s+(o.speed||120)/240,S.p+14);const j=Math.floor(s),a=path[Math.max(0,j-1)],b=path[Math.min(N-1,j+1)],L=Math.hypot(b[0]-a[0],b[1]-a[1])||1;
   let off=(o.off||0)+(o.wave||0)*Math.sin(j*0.11+ph);
   let tx=path[j][0]-(b[1]-a[1])/L*off,ty=path[j][1]+(b[0]-a[0])/L*off;
   if(o.shake&&i%4===0){o._x=(Math.random()-.5)*2*o.shake;o._y=(Math.random()-.5)*2*o.shake}
   tx+=(o._x||0)+(o.dx||0);ty+=(o._y||0)+(o.dy||0);
   if(o.scribble){tx=Math.cos(t*5)*60;ty=Math.sin(t*7)*35}
   if(i%2===0)pMove(finger.x+(tx-S.noz.x)*g.k/gain,finger.y+(ty-S.noz.y)*g.k/gain);
   tick(1/120);}
  out.push({fim:S.step!=='cream',prog:+S.progress().toFixed(2),dev:S.avg||[],t:+t.toFixed(1),notas:S.halves?G.counts.slice():null});pUp();}
 sim=false;toMenu();return out}"""
CASOS={"exato":{},"tremor 3u":dict(shake=3),"tremor 8u":dict(shake=8),"tremor 16u":dict(shake=16),"deslocado 8u (x)":dict(dx=8),"deslocado 14u":dict(dx=10,dy=10),
 "ondulado 8u":dict(wave=8),"ondulado 14u":dict(wave=14),"ondulado 22u":dict(wave=22),"rapido 300u/s":dict(speed=300),"rabisco":dict(scribble=1)}

def real(p):
    b,pg,er=page(p);o=[]
    pg.evaluate("()=>{startMatch(0,1);enterStage(2);G.trans=0;G.word=0}")
    box=pg.evaluate("()=>{const r=cv.getBoundingClientRect();return [r.left,r.top,r.width/360]}");K=box[2]
    st=lambda:pg.evaluate("__cook.state().plate")
    def mv(x,y):pg.mouse.move(box[0]+x*K,box[1]+y*K)
    H_=pg.evaluate("V.H")
    mv(40,H_-30);pg.mouse.down();pg.wait_for_function("G.s.level>=CONFIG.plate.pourTarget-0.01",polling="raf");pg.mouse.up()
    pg.wait_for_function("G.s.step==='cream'");pg.wait_for_timeout(200);pg.screenshot(path=str(OUT/"real_creme_inicio.png"))
    n0=st()["nozzle"];fx,fy=40,H_-50;mv(fx,fy);pg.mouse.down();n1=st()["nozzle"]
    o.append(("encostar longe não move",abs(n1["x"]-n0["x"])+abs(n1["y"]-n0["y"])<0.01))
    mv(fx+20,fy);fx+=20;n2=st()["nozzle"];o.append(("dedo anda 20 u, bico anda",round(n2["x"]-n1["x"],2),"esperado 20"))
    mv(fx-20,fy);fx-=20
    def follow(until):
        nonlocal fx,fy
        for it in range(500):
            s=st()
            if s["step"]!="cream" or s["progress"]>=until:return
            t=pg.evaluate("G.s.pathAt(G.s.p+6)");n=s["nozzle"]
            nx,ny=fx+(t["x"]-n["x"]),fy+(t["y"]-n["y"])
            if not(12<nx<348 and pg.evaluate("V.counter")+10<ny<H_-6):
                pg.mouse.up();fx,fy=180,H_-50;mv(fx,fy);pg.mouse.down();continue
            fx,fy=nx,ny;mv(fx,fy);pg.wait_for_timeout(8)
    follow(0.4);pg.screenshot(path=str(OUT/"real_creme_meio.png"));pg.mouse.up()
    a=st();pg.wait_for_timeout(300);fx,fy=300,H_-40;mv(fx,fy);pg.mouse.down();c=st()
    o.append(("soltar, encostar em outro lugar: bico parado",a["nozzle"]==c["nozzle"],"progresso",round(c["progress"],2),"traços",c["strokes"]))
    follow(1.0);pg.mouse.up();s=st();o.append(("creme fim",s["step"],"desvio",s["dev"]))
    taps=0;t0=time.time()
    while time.time()-t0<30 and pg.evaluate("G.s.step")in("pause","drop"):
        if pg.evaluate("G.s.aligned()"):mv(180,H_-30);pg.mouse.down();pg.mouse.up();taps+=1;pg.wait_for_timeout(330)
        else:pg.wait_for_timeout(4)
    pg.wait_for_function("G.s.step==='present'",timeout=8000);pg.wait_for_timeout(150);mv(180,300);pg.mouse.down();pg.mouse.up()
    pg.wait_for_function("__cook.state().phase==='card'",timeout=3000)
    o.append(("peças soltas por toque",taps,"toque pulou a apresentação: cartão aberto","contagem fraco/boa/perfeito",pg.evaluate("G.counts")))
    b.close();return o,er

STEP="""(c)=>{let n=0;const f=new Function('S','return '+c);while(n++<120*60){if(phase==='play'&&G.trans<=0&&G.stage===2&&f(G.s))return true;if(phase!=='play')return phase==='card';tick(CONFIG.step)}return false}"""
def fotos(p,w,h):
    b,pg,er=page(p,w,h);o=[]
    for d in(0,1,2):
        nome=f"{w}x{h}_p{d}_"
        lvl=5 if d==2 else 1 if w==360 else 9
        pg.evaluate(f"()=>{{speed=0;for(const k in seen)delete seen[k];__cook.start({d},{lvl});enterStage(2);G.trans=0;G.word=0;__cook.autoplay(1)}}")
        def shot(n,cond):
            ok=pg.evaluate(STEP,cond)
            if not ok:o.append(("não chegou",nome+n))
            pg.wait_for_timeout(120);pg.screenshot(path=str(OUT/(nome+n+".png")))
        shot("1dica","S.step==='cream'")
        shot("2creme","S.step==='cream'&&S.progress()>0.62")
        shot("3pecas","S.step==='drop'&&S.i===2&&S.ready()&&S.rotT>=1")
        shot("4dourada","S.gold()&&S.ready()&&S.rotT>=1&&S.dim>0.9")
        shot("5cloche","S.step==='present'&&S.pres>0.6")
        shot("5erguida","S.step==='present'&&S.pres>0.98")
        pg.evaluate(STEP,"false");pg.evaluate("speed=1");pg.wait_for_timeout(1900);pg.screenshot(path=str(OUT/(nome+"6cartao.png")))
    pg.evaluate("()=>{__cook.start(0,1);skipMatch()}");pg.wait_for_timeout(1000);pg.screenshot(path=str(OUT/f"{w}x{h}_pulou.png"))
    b.close();return o,er

def job(k):
    with sync_playwright() as p:
        t=time.time()
        if k=="sim":
            b,pg,er=page(p);o=pg.evaluate(SIM,30);b.close()
        elif k=="torto":
            b,pg,er=page(p);o=[]
            for l in(1,9):
                for n,c in CASOS.items():o.append((f"nivel {l}",n,[(r["fim"],r["prog"],r["dev"]) for r in pg.evaluate(TORTO,dict(c,lvl=l))]))
            b.close()
        elif k=="real":o,er=real(p)
        else:
            w,h=map(int,k.split("x"));o,er=fotos(p,w,h)
        return k,o,er,round(time.time()-t)
if __name__=="__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    args=sys.argv[1:]or["sim","torto","real","390x760","360x640","1280x800"]
    with ThreadPoolExecutor(3) as e:
        for k,o,er,s in e.map(job,args):
            print(f"== {k} ({s}s)")
            for l in o:print(l)
            print("erros:",er[:3])
    sv.shutdown()
