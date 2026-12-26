const {chromium}=require('playwright');
(async()=>{
  const b=await chromium.launch();const c=await b.newContext({viewport:{width:390,height:844},deviceScaleFactor:2,hasTouch:true,isMobile:true});
  const p=await c.newPage();const err=[];p.on('pageerror',e=>err.push('PAGE '+e.message));p.on('console',m=>{if(m.type()==='error')err.push(m.text());});
  await p.goto('http://localhost:8741/index.html');
  await p.waitForFunction(()=>window.__praca&&!document.getElementById('carga'),null,{timeout:30000});
  await p.waitForTimeout(1500);
  const pos=async(wx,wy)=>p.evaluate(([x,y])=>window.__praca.tela(x,y),[wx,wy]);
  for(const w of [[247,140],[172,-10],[120,560],[370,570],[117.6,125],[404,200],[100,300],[247,400],[73,190]]){const s=await pos(w[0],w[1]);if(s[1]>60&&s[1]<780){await p.touchscreen.tap(s[0],s[1]);await p.waitForTimeout(500);}}
  await p.mouse.move(200,500);await p.mouse.down();await p.mouse.move(200,300,{steps:6});await p.mouse.up();await p.waitForTimeout(600);
  await p.tap('#b-noi');await p.waitForTimeout(1500);await p.tap('#b-vento');await p.waitForTimeout(1200);
  const st=await p.evaluate(()=>({cam:window.__praca.cam,tiro:[window.__praca.tiro.x,window.__praca.tiro.y,window.__praca.tiro.clip],dica:document.getElementById('dica').className}));
  await p.screenshot({path:'/tmp/p4/out/vivo.jpg',type:'jpeg',quality:85});
  console.log(JSON.stringify({err,st}));await b.close();
})();
