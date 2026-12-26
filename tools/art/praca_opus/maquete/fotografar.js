// npm i three@0.170 nesta pasta (não enviar node_modules), depois: node fotografar.js && python3 juntar.py
const {chromium}=require('playwright');const fs=require('fs');const http=require('http');
(async()=>{const sv=http.createServer((q,a)=>{const p=__dirname+q.url.split('?')[0];if(!fs.existsSync(p)){a.writeHead(404);return a.end()}a.writeHead(200,{'content-type':p.endsWith('js')?'text/javascript':p.endsWith('html')?'text/html':'image/png'});a.end(fs.readFileSync(p))}).listen(8123);
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});const p=await b.newPage();p.on('console',m=>console.log(m.text().slice(0,300)));p.on('pageerror',e=>console.log('E',e.message));
await p.goto('http://localhost:8123/maquete.html');await p.waitForFunction(()=>window.ok,null,{timeout:60000});
for(const [n,...a] of [['hoje','hoje'],['casa','casa',0,0,.88],['longe','casa',0,-10,.36]]){const u=await p.evaluate(a=>foto(...a),a);fs.writeFileSync(__dirname+'/'+n+'.png',Buffer.from(u.split(',')[1],'base64'))}
await b.close();sv.close()})()
