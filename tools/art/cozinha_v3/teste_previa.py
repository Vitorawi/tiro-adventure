import threading,http.server,functools,time
from concurrent.futures import ThreadPoolExecutor
from playwright.sync_api import sync_playwright
R=r"C:\Users\Vitor\Documents\ClaudeGame\tools\art\cozinha_v3\previa"
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(s,*a):pass
class Sv(http.server.ThreadingHTTPServer):request_queue_size=200
sv=Sv(("127.0.0.1",0),functools.partial(H,directory=R));threading.Thread(target=sv.serve_forever,daemon=True).start()
FPS="()=>{window.__d=[];let l=0;const f=t=>{if(l)__d.push(t-l);l=t;requestAnimationFrame(f)};requestAnimationFrame(f)}"
def run(a):
    with sync_playwright() as p:
        b=p.chromium.launch(channel="chrome");pg=b.new_page(viewport={"width":390,"height":760});er=[]
        pg.on("pageerror",lambda e:er.append(str(e)[:120]));pg.on("console",lambda m:m.type=="error" and er.append(m.text[:120]))
        pg.goto(f"http://127.0.0.1:{sv.server_port}/index.html");pg.wait_for_function("window.__cook&&window.__cook.ready",timeout=15000)
        if a=="sim":
            out=pg.evaluate("""()=>{const o=[];for(const q of [0,1,2])for(const l of [1,5,9])for(const d of [0,1,2]){const n=q==2?2:12;let f=0,s=[0,0,0,0];for(let i=0;i<n;i++){const r=__cook.simulate(d,l,q);f+=r.frac;s[r.stars]++}o.push([['lento','medio','perfeito'][q],l,d,+(f/n).toFixed(2),s.slice(1).join('/')])}return o}""")
        else:
            pg.evaluate(FPS);pg.evaluate(f"()=>{{__cook.start({a[0]},{a[1]});__cook.autoplay(1)}}");t=time.time()
            while time.time()-t<55 and pg.evaluate("__cook.state().phase")!="card":pg.wait_for_timeout(400)
            s=pg.evaluate("()=>{const s=__cook.state(),d=__d.sort((a,b)=>a-b);return [s.phase,s.stars,+s.frac.toFixed(2),s.counts,'p50',d[d.length>>1],'p95',d[d.length*.95|0]]}");out=[(a,s,round(time.time()-t))]
        b.close();return out,er
with ThreadPoolExecutor(3) as e:
    for o,er in e.map(run,["sim",(1,5),(2,9)]):
        for l in o:print(l)
        print("erros:",er)
sv.shutdown()
