const {chromium}=require('playwright');const fs=require('fs');
(async()=>{
  const dir='/tmp/p4/quadros';fs.rmSync(dir,{recursive:true,force:true});fs.mkdirSync(dir);
  const b=await chromium.launch();const c=await b.newContext({viewport:{width:390,height:844},deviceScaleFactor:2,hasTouch:true,isMobile:true});
  const p=await c.newPage();const err=[];p.on('pageerror',e=>err.push('PAGE '+e.message));
  await p.addInitScript(()=>{window.__manual=true;});
  await p.goto('http://localhost:8741/index.html');
  await p.waitForFunction(()=>window.__praca&&!document.getElementById('carga'),null,{timeout:30000});
  await p.waitForTimeout(500);
  const z0=await p.evaluate(()=>{for(let i=0;i<150;i++)window.__passo(1/30);return window.__praca.cam.z;});
  // [t, x, y, z]
  const K=[[0,247,300,z0],[3.2,247,300,z0],[5,247,150,1.6],[8,247,150,1.6],[9.4,180,95,1.35],[12,180,95,1.35],[13.6,140,555,1.5],[16.6,140,555,1.5],[18.2,247,330,z0*1.02],[22.5,247,300,z0]];
  const EV=[[1.2,'raj'],[5.6,'toque',247,140],[8.2,'vai','N'],[9.9,'toque',172,-10],[11.2,'raj'],[14.2,'toque',120,560],[15.4,'toque',160,585],[17.4,'noite'],[18.2,'raj']];
  const N=Math.round(22.5*30);
  for(let f=0;f<N;f++){const t=f/30;
    let i=0;while(i<K.length-2&&t>=K[i+1][0])i++;const a=K[i],bb=K[i+1];let u=Math.min(1,Math.max(0,(t-a[0])/(bb[0]-a[0])));u=u*u*(3-2*u);
    const cam=[a[1]+(bb[1]-a[1])*u,a[2]+(bb[2]-a[2])*u,a[3]+(bb[3]-a[3])*u];
    const ev=EV.filter(e=>Math.abs(e[0]-t)<1/60);
    const d=await p.evaluate(([cam,ev])=>{const P=window.__praca;P.cam.x=cam[0];P.cam.y=cam[1];P.cam.z=cam[2];P.limita();
      for(const e of ev){if(e[1]==='raj')P.rajada(1.3);else if(e[1]==='noite')P.noite(1);else if(e[1]==='vai')P.vai(e[2]);else if(e[1]==='toque'){const s=P.tela(e[2],e[3]);P.toque(s[0],s[1]);}}
      window.__passo(1/30);return document.getElementById('c').toDataURL('image/jpeg',0.9);},[cam,ev]);
    fs.writeFileSync(dir+'/q'+String(f).padStart(4,'0')+'.jpg',Buffer.from(d.split(',')[1],'base64'));}
  console.log(JSON.stringify({err,N}));await b.close();
})();
