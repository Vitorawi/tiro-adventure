"""Dicas e sinais: telas de cada gesto (primeira vez e depois) e troca de lado com ponteiro real."""
import math
from teste_mexer import *
O=OUT.parent/"cozinha_v3_previa4"
def job(k):
    with sync_playwright() as p:
        b,pg,er=page(p,640 if k=="baixa" else 760);o=[]
        shot=lambda n:pg.screenshot(path=str(O/f"{k}_{n}.png"))
        st=lambda e:pg.evaluate("()=>{const S=G.s;return "+e+"}")
        if k in("primeira","depois","baixa"):
            keys=["slice","egg","pull","pumpkin","seeds","corn","oat","stir","turn"]
            pg.evaluate("(a)=>{const [ks,on]=a;ks.forEach(x=>{if(on)seen[x]=1;else delete seen[x]});startMatch(0,1);G.trans=0;G.word=0;G.s.i=1;G.s.inn=0}",[keys,k!="primeira"])
            cy=st("S.by()")*390/360
            tap=lambda x=195:(pg.mouse.move(x,cy),pg.mouse.down(),pg.mouse.up())
            pg.wait_for_timeout(200);shot("1ovo_espera")
            for h in range(2):
                if k!="primeira":pg.wait_for_function("G.s.ready()",timeout=4000)
                if h==0:shot("2ovo_agora")
                tap();pg.wait_for_timeout(350)
            o.append(("pull congelado/visto",st("[S.hit,S.frozen()]")));shot("3puxe")
            pg.mouse.move(195,cy);pg.mouse.down();pg.mouse.move(222,cy,steps=4);pg.wait_for_timeout(60);shot("4puxando")
            pg.mouse.move(262,cy,steps=4);pg.mouse.up();pg.wait_for_timeout(250);shot("5aberto");o.append(("contagem",pg.evaluate("G.counts")))
            pg.evaluate("()=>{startMatch(1,1);G.trans=0;G.word=0;G.s.i=0;G.s.inn=0;G.s.hit=1;G.s.t=0}");pg.wait_for_timeout(250);shot("6sementes")
            pg.evaluate("()=>{G.s.i=1;G.s.hit=0;G.s.t=0}");pg.wait_for_timeout(250);shot("7milho")
        else:   # troca de lado: círculo real, ignora o pedido por 1,5 s e depois vira
            pg.evaluate("()=>{seen.stir=1;delete seen.turn;startMatch(0,1);enterStage(1);G.trans=0;G.word=0}")
            q=st("S.geo()");f=390/360;cx,cyy=q["cx"]*f,q["cy"]*f;a=0;d=1;got=set();T=None;seq=[];t0=time.time()
            pg.mouse.move(cx+70,cyy);pg.mouse.down();last=time.time()
            while time.time()-t0<32 and pg.evaluate("G.stage")==1:
                now=time.time();a+=d*6.2*(now-last);last=now
                pg.mouse.move(cx+math.cos(a)*70,cyy+math.sin(a)*50)
                s=st("S.kind!=='stir'?null:({turn:S.turn,dir:S.dir,t:S.t,soon:S.switches.length>0&&S.switches[0]-S.t<.5,n:S.n,c:G.counts.slice()})")
                if s is None:break
                if s["turn"]:
                    if T is None:T=now;seq.append(("pediu em",round(s["t"],1)))
                    if now-T>.5 and "pede" not in got:got.add("pede");shot("pede")
                    if now-T>1.5:d=s["dir"]
                    if s["turn"]["p"]>.45 and "virando" not in got:got.add("virando");shot("virando")
                elif T:seq.append(("virou após s",round(now-T,2),"relógio",round(s["t"],1),"ponteiro",round(s["n"],1),s["c"]));T=None
                elif s["soon"] and "aviso" not in got:got.add("aviso");shot("aviso")
                elif s["t"]>1 and "giro" not in got:got.add("giro");shot("giro")
            pg.mouse.up();o=seq+[("fim",pg.evaluate("[G.stage,G.counts]"))]
        b.close();return k,o,er
if __name__=="__main__":
    O.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(4) as e:
        for r in e.map(job,__import__("sys").argv[1:]or["primeira","depois","baixa","troca"]):print(*r,sep="\n  ")
    sv.shutdown()
