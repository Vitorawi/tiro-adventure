"""Mexer com dedo imperfeito: estabilidade do ponteiro (antigo x novo), embalo ao soltar, troca de lado; partida real. (Equilíbrio: teste_montar.py.)"""
import threading,http.server,functools,time
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from playwright.sync_api import sync_playwright
B=Path(__file__).resolve().parent;R=str(B/"previa");OUT=B.parents[2]/"build/screenshots/cozinha_v3_previa3"
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(s,*a):pass
class Sv(http.server.ThreadingHTTPServer):request_queue_size=200
sv=Sv(("127.0.0.1",0),functools.partial(H,directory=R));threading.Thread(target=sv.serve_forever,daemon=True).start()
FINGER="""(o)=>{ // o: ox,oy = centro do círculo do dedo fora do centro da panela; sx,sy = raios; sp = rad/s; noise; lift = [de, até]
 seen.stir=1; sim=true; startMatch(0,o.lvl); bot=null; enterStage(1); G.trans=0; const S=G.s,q=S.geo(); let a=0,old=0,la=null,rows=[],dir=1;
 const j=judge; let t=0,i=0,fx1=0,fy1=0;
 while(G.stage===1&&t<40){ t+=1/120; i++;
  if(i%2===0){ if(S.dir)dir=S.dir; const up=o.lift&&S.t>o.lift[0]&&S.t<o.lift[1];
   if(up){if(finger.down)pUp();}
   else{ a+=dir*o.sp/60*(1+.25*Math.sin(t*2.1)); o.k=1; const n=()=> (Math.random()-.5)*o.noise;
    fx1=q.cx+o.ox+Math.cos(a)*o.sx*o.k+n(); fy1=q.cy+o.oy+Math.sin(a)*o.sy*o.k+n();
    if(!finger.down)pDown(fx1,fy1);else pMove(fx1,fy1);} }
  let inst=0; if(finger.down){const dx=finger.x-q.cx,dy=(finger.y-q.cy)*(q.rx/q.ry),A=Math.atan2(dy,dx);if(la!==null){let d=A-la;while(d>Math.PI)d-=2*Math.PI;while(d<-Math.PI)d+=2*Math.PI;inst=d*120}la=A}else la=null;
  old+=(Math.max(-30,Math.min(30,inst))-old)*(1-Math.exp(-(1/120)/.25));
  tick(1/120); if(S.t>1.2&&S.t<5.2&&S.nwin<8)rows.push([Math.abs(old),S.n,S.t]);
 }
 const [lo,hi]=S.green(),st=k=>{const v=rows.map(r=>r[k]),m=v.reduce((x,y)=>x+y,0)/v.length,sd=Math.sqrt(v.reduce((x,y)=>x+(y-m)**2,0)/v.length);return {media:+m.toFixed(1),desvio:+sd.toFixed(2),min:+Math.min(...v).toFixed(1),max:+Math.max(...v).toFixed(1)}};
 const novoVerde=rows.filter(r=>r[1]>=lo&&r[1]<=hi).length/rows.length, velho=rows.filter(r=>r[0]>=3&&r[0]<=9).length/rows.length;
 const r={antigo:st(0),novo:st(1),verdeAntigo:+velho.toFixed(2),verdeNovo:+novoVerde.toFixed(2),contagem:G.counts.slice(),etapaMexer:+(G.by[1]/G.max.by[1]).toFixed(2),t:+t.toFixed(1)}; sim=false; toMenu(); return r;}"""
CASES={"centrado":dict(ox=0,oy=0,sx=70,sy=70,sp=6,noise=2),"fora do centro":dict(ox=40,oy=35,sx=62,sy=50,sp=6,noise=4),"embaixo, círculo pequeno":dict(ox=10,oy=95,sx=45,sy=38,sp=6.5,noise=4),
 "oval deitado":dict(ox=-20,oy=20,sx=90,sy=40,sp=5.5,noise=4),"solta 0,6 s":dict(ox=10,oy=10,sx=65,sy=55,sp=6,noise=3,lift=[2.5,3.1]),"solta 1,2 s":dict(ox=10,oy=10,sx=65,sy=55,sp=6,noise=3,lift=[2.5,3.7]),
"parado":dict(ox=0,oy=0,sx=1,sy=1,sp=6,noise=2),"rápido demais":dict(ox=0,oy=0,sx=60,sy=50,sp=16,noise=3)}
def page(p,h=760):
    b=p.chromium.launch(channel="chrome");pg=b.new_page(viewport={"width":390,"height":h});er=[]
    pg.on("pageerror",lambda e:er.append(str(e)[:150]));pg.on("console",lambda m:m.type=="error" and er.append(m.text[:150]))
    pg.goto(f"http://127.0.0.1:{sv.server_port}/index.html");pg.wait_for_function("window.__cook&&window.__cook.ready",timeout=15000);return b,pg,er
def job(k):
    with sync_playwright() as p:
        b,pg,er=page(p);o=[]
        if k=="dedo":
            for l in(1,9):
                for n,c in CASES.items():o.append((l,n,pg.evaluate(FINGER,dict(c,lvl=l))))
        else:
            pg.evaluate("()=>{seen.stir=1;startMatch(0,1);enterStage(1);G.trans=0;__cook.autoplay(1)}");got=set();t=time.time()
            while time.time()-t<30 and pg.evaluate("G.stage")==1:
                s=pg.evaluate("()=>({w:G.s.turn?1:0})")
                n="troca" if s["w"]>0.5 else "giro"
                if n not in got:got.add(n);pg.screenshot(path=str(OUT/f"mexer_{n}.png"))
                pg.wait_for_timeout(120)
            o=[("telas",got)]
        b.close();return o,er
if __name__=="__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(3) as e:
        for o,er in e.map(job,["dedo","real"]):
            for l in o:print(l)
            print("erros:",er[:3])
    sv.shutdown()
