"""Telas do "segure e solte" (aveia e tigela), do "Comece aqui", desenho direto na linha e desenhos prontos."""
from teste_mexer import *
O=OUT.parent/"cozinha_v3_previa5"
def job(k):
    h={"a":760,"b":640,"c":760}[k];f=390/360
    with sync_playwright() as p:
        b,pg,er=page(p,h);o=[]
        shot=lambda n:pg.screenshot(path=str(O/f"{k}_{n}.png"))
        ev=pg.evaluate
        def hold(n,expr):
            pg.wait_for_timeout(350);shot(n+"1");y=h-45
            pg.mouse.move(195,y);pg.mouse.down();pg.wait_for_timeout(500);shot(n+"2");pg.mouse.up();pg.wait_for_timeout(150);shot(n+"3falta")
            pg.mouse.down();pg.wait_for_function(expr,timeout=5000);shot(n+"4verde");pg.mouse.up();pg.wait_for_timeout(300);o.append((n,ev("G.counts.slice()")))
        if k in "ab":
            ev("()=>{delete seen.oat;startMatch(2,1);G.trans=0;G.word=0;G.s.inn=0}");hold("aveia","G.s.level>=.62")
            ev("()=>{delete seen.pour;delete seen.cream;startMatch(1,1);enterStage(2);G.trans=0;G.word=0}");hold("tigela","G.s.level>=.68")
            pg.wait_for_function("G.s.step==='cream'");pg.wait_for_timeout(900);shot("comece")
            # desenha com o dedo EM CIMA da linha, do ponto verde até o fim
            pts=ev("()=>{const r=[];for(let i=0;i<G.s.path.length;i+=4)r.push(G.s.pathAt(i));return r}")
            pg.mouse.move(pts[0]["x"]*f,pts[0]["y"]*f);pg.mouse.down()
            for i,q in enumerate(pts):
                pg.mouse.move(q["x"]*f,q["y"]*f)
                if i==len(pts)//2:pg.wait_for_timeout(40);shot("meio")
                if ev("G.s.step")!="cream":break
            pg.mouse.up();o.append(("direto na linha: desvio",ev("G.s.avg"),ev("G.s.step")))
            ev("()=>{startMatch(1,1);enterStage(2);G.trans=0;G.word=0}")
            pg.mouse.move(195,h-45);pg.mouse.down();pg.wait_for_timeout(2700);pg.mouse.up();shot("passou");pg.wait_for_timeout(420);o.append(("depois de passar, altura",ev("G.s.level")))
        else:
            for d in(0,1,2):
                for l in(1,9):
                    ev(f"()=>{{seen.pour=seen.cream=seen.drop=1;startMatch({d},{l});enterStage(2);G.trans=0;G.word=0;G.s.level=.72;G.s.step='end';G.s.wait=9;Object.assign(G.s.art,perfectArt({d},{l}))}}")
                    pg.wait_for_timeout(120);shot(f"p{d}n{l}")
        b.close();return k,o,er
if __name__=="__main__":
    O.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(3) as e:
        for r in e.map(job,"abc"):print(*r,sep="\n  ")
    sv.shutdown()
