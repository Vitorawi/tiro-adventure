{
const W=360,$=s=>document.querySelector(s),phone=$('#phone'),stage=$('#stage');
const SUN='<svg viewBox="0 0 24 24" fill="#f3a51f" stroke="#f3a51f" stroke-width="2.4" stroke-linecap="round"><circle cx="12" cy="12" r="4.6"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.4 1.4M17.6 17.6L19 19M5 19l1.4-1.4M17.6 6.4L19 5"/></svg>';
const MOON='<svg viewBox="0 0 24 24" fill="#6f86c9"><path d="M20 14.6A8.6 8.6 0 0 1 9.4 4a8.6 8.6 0 1 0 10.6 10.6z"/></svg>';
const RING=[321,39];
let H=780,k=1,paws=598,head=324,S={v:{},shown:[],foods:[]},run=0;

/* ---------- Tiro: quadros reais do jogo ---------- */
const CLIPS=__CLIPS__;
const cv=$('#dog'),ctx=cv.getContext('2d'),imgs={},ready={};
const load=c=>ready[c]??=new Promise(r=>{const i=new Image;i.onload=()=>{imgs[c]=i;r()};i.onerror=r;i.src='img/t_'+c+'.webp'});
const dog={clip:'idle_breathe',i:0,t:0,speed:1,loops:0,queue:[],prev:null,fade:1,done:null};
function play(list,done){dog.queue=list.slice();dog.done=done||null;nextClip()}
function nextClip(){
  const s=dog.queue.shift();dog.prev={clip:dog.clip,i:dog.i};dog.fade=0;
  if(!s){dog.clip='idle_breathe';dog.i=0;dog.t=0;dog.speed=1;dog.loops=0;dog.at=null;const d=dog.done;dog.done=null;d&&d();return}
  dog.clip=s[0];dog.speed=s[1]||1;dog.loops=s[2]||1;dog.at=s[3]||null;dog.i=0;dog.t=0;
}
function drawClip(name,i,a){
  const c=CLIPS[name],m=imgs[name];if(!m)return;const cw=m.width/c.cols,ch=m.height/Math.ceil(c.n/c.cols),z=cv.width/560;
  ctx.globalAlpha=a;ctx.drawImage(m,(i%c.cols)*cw,(i/c.cols|0)*ch,cw,ch,(c.x+24)*z,c.y*z,c.w*z,c.h*z);
}
let last=0;
function tick(ts){
  const dt=Math.min(60,ts-last);last=ts;const c=CLIPS[dog.clip],old=dog.i,oc=dog.clip;
  if(imgs[dog.clip]){dog.t+=dt*dog.speed;
    while(dog.t>c.ms&&dog.clip===oc){dog.t-=c.ms;dog.i++;dog.at?.[dog.i]?.();
      if(dog.i>=c.n){dog.i=0;if(dog.clip!=='idle_breathe'&&--dog.loops<=0){dog.i=c.n-1;nextClip()}}}}
  const f=dog.fade;if(dog.fade<1)dog.fade=Math.min(1,dog.fade+dt/130);
  if(old!==dog.i||oc!==dog.clip||f<1||dog.dirty){dog.dirty=0;ctx.globalAlpha=1;ctx.clearRect(0,0,cv.width,cv.height);
    if(dog.fade<1&&dog.prev)drawClip(dog.prev.clip,dog.prev.i,1);drawClip(dog.clip,dog.i,dog.fade<1&&dog.prev?dog.fade:1)}
  spinTick(dt);boxTick(dt);requestAnimationFrame(tick);
}

/* ---------- tamanho ---------- */
function fit(){
  const b=stage.getBoundingClientRect(),wide=innerWidth>=900,pad=wide?28:0;
  H=wide?780:Math.max(780,Math.min(860,Math.round(b.height/b.width*W)));
  k=Math.min((b.width-pad)/W,(b.height-pad*2)/H);if(wide)k=Math.min(k,1.12);
  phone.style.height=H+'px';phone.style.transform=`translate(${(b.width-W*k)/2}px,${(b.height-H*k)/2}px) scale(${k})`;
  paws=H-182;head=paws-274;
  const f=Math.max(W/900,H/1613),ox=(W-900*f)/2,oy=(H-1613*f)/2;
  Object.assign($('#room').style,{width:900*f+'px',left:ox+'px',top:oy+'px'});
  $('#photo').style.left=ox+704*f-37+'px';$('#photo').style.top=oy+434*f-42+'px';
  $('#book').style.left=W-60+'px';$('#book').style.top=oy+905*f-52+'px';
  Object.assign(cv.style,{left:180-256-24+'px',top:paws-19-350.5+'px',width:'560px',height:'433px'});
  const q=Math.min(2.4,k*(devicePixelRatio||1));cv.width=560*q;cv.height=433*q;ctx.imageSmoothingQuality='high';dog.dirty=1;
  $('#shadow').style.left='84px';$('#shadow').style.top=paws-19+'px';
  $('#zz').style.cssText=`left:236px;top:${paws-190}px`;
  $('#cloud').style.left='8px';$('#cloud').style.top=head-76+'px';
  $('#tabs').style.top=H-104+'px';$('#wake').style.top=H-172+'px';
  document.querySelectorAll('.care').forEach(e=>e.style.top=H-178+'px');
  const base=paws-10;$('#box').style.top=base-317.4+'px';$('#boxsh').style.top=base-19+'px';$('#pup').style.top=paws-263+'px';$('#rays').style.top=base-510+'px';
  $('#dim').style.background=`radial-gradient(circle at 180px ${base-90+120}px,rgba(52,18,36,0) 90px,rgba(52,18,36,.7) 350px)`;
  const z=Math.max(W/941,H/1672),art=$('#open .art');Object.assign(art.style,{width:941*z+'px',left:(W-941*z)/2+'px',top:(H-1672*z)/2+'px'});art.z=z;$('#open .bar').style.top=H-78+'px';
  $('#zones').innerHTML=[['O jogo fala',0,156],['O Tiro fala',156,paws-156+4],['Você cuida',paws+4,H-paws]].map((z,i)=>`<div style="top:${z[1]}px;height:${z[2]}px;background:${['rgba(255,185,46,.42)','rgba(255,120,90,.26)','rgba(99,181,44,.42)'][i]}"><span>${z[0]}</span></div>`).join('');
  if(S.wheel)seat();
}
const at=e=>{const r=phone.getBoundingClientRect();return[(e.clientX-r.left)/k,(e.clientY-r.top)/k]};
const mid=el=>{const r=el.getBoundingClientRect(),p=phone.getBoundingClientRect();return[(r.left+r.width/2-p.left)/k,(r.top+r.height/2-p.top)/k]};
const mouth=()=>[180,head+138-(S.wheel?S.lift||0:0)];

/* ---------- tempo e eventos ---------- */
const nap=ms=>new Promise(o=>setTimeout(o,ms));
const wait=ms=>{const r=run;return new Promise(o=>setTimeout(()=>r===run&&o(),ms))};
let subs=[];
const any=(...n)=>{const r=run;return new Promise(o=>subs.push({n,r,o}))};
const emit=n=>{const s=subs;subs=[];s.forEach(x=>x.r!==run?0:x.n.includes(n)?x.o(n):subs.push(x))};
const pop=(e,kf,ms,delay=0,easing='ease-out')=>e.animate(kf,{duration:ms,delay,easing,fill:'backwards'});

/* ---------- efeitos ---------- */
function fx(cls,x,y,w,html,src){const e=document.createElement(src?'img':'span');e.className='fx '+cls;if(src)e.src='img/'+src+'.webp';else e.innerHTML=html||'';Object.assign(e.style,{left:x-w/2+'px',top:y-w/2+'px',width:w+'px',height:w+'px',objectFit:'contain'});phone.append(e);return e}
const gone=(e,kf,o)=>e.animate(kf,{fill:'both',...o}).finished.then(()=>e.remove(),()=>e.remove());
function hearts(n=5,x=180,y=head+70){for(let i=0;i<n;i++){const e=fx('',x+(Math.random()-.5)*120,y+(Math.random()-.5)*50,18+Math.random()*16,'','ic_heart');gone(e,[{transform:'translateY(16px) scale(0)',opacity:0},{transform:'translateY(0) scale(1.15)',opacity:1,offset:.25},{transform:`translate(${(Math.random()-.5)*40}px,-84px) scale(.8)`,opacity:0}],{duration:1300+Math.random()*500,delay:i*90,easing:'ease-out'})}}
function sparks(x,y,n=6,far=54){for(let i=0;i<n;i++){const a=i/n*6.28,e=fx('',x,y,far>60?20:14,'','spark');gone(e,[{transform:'scale(.2)',opacity:1},{transform:`translate(${Math.cos(a)*far*.78}px,${Math.sin(a)*far*.78}px) scale(1)`,opacity:1,offset:.6},{transform:`translate(${Math.cos(a)*far}px,${Math.sin(a)*far}px) scale(0)`,opacity:0}],{duration:far>60?950:650,easing:'ease-out'})}}
function foam(x,y){const s=14+Math.random()*24,e=fx('foam',x+(Math.random()-.5)*44,y+(Math.random()-.5)*40,s);gone(e,[{transform:'scale(0)',opacity:.95},{transform:'scale(1)',opacity:.95,offset:.2},{transform:'scale(1)',opacity:.9,offset:.75},{transform:'translateY(-22px) scale(.5)',opacity:0}],{duration:2200})}
function fly(src,from,to,size=34,ms=620){const e=fx('',from[0],from[1],size,'',src),dx=to[0]-from[0],dy=to[1]-from[1];return gone(e,[{transform:'scale(.4)'},{transform:`translate(${dx*.4}px,${Math.min(dy*.4,0)-46}px) scale(1.25)`,offset:.45},{transform:`translate(${dx}px,${dy}px) scale(.55)`}],{duration:ms,easing:'cubic-bezier(.45,.05,.55,.95)'})}
function bark(x,y,t='Au!',r=-7){const e=fx('au',x,y,0,t);gone(e,[{transform:`rotate(${r}deg) scale(0)`,opacity:0},{transform:`rotate(${r}deg) scale(1.15)`,opacity:1,offset:.2},{transform:`rotate(${r}deg) scale(1)`,opacity:1,offset:.75},{transform:`translateY(-12px) rotate(${r}deg) scale(.9)`,opacity:0}],{duration:1100})}

/* ---------- faixa: quem fala sai do balão ---------- */
const strip=$('#strip'),sp={bal:$('#strip .bal'),who:$('#strip .who'),img:$('#strip .who img'),nm:$('#strip .nm'),p:$('#strip p'),go:$('#strip .go')};
const WHO={lais:['Laís','#ffe3d0','#ffbf9c'],bloblo:['Vovó','#eaf3ca','#b5d381'],nina:['Nina','#ffe7c4','#ffc37c'],merchant:['Feirante','#dfedf7','#a9cbe6']};
let line=null,flips=Promise.resolve(),spk=null;
function person(o){const c=WHO[o.who]||['','#fff3cd','#ffd57c'];spk=o.icon||o.who;sp.who.className='who'+(o.icon?' item':'');sp.img.src=`img/${o.icon||'b_'+o.who}.webp`;strip.style.setProperty('--t1',c[1]);strip.style.setProperty('--t2',c[2]);sp.nm.textContent=c[0];sp.nm.style.display=o.icon?'none':''}
function words(o){sp.p.textContent=o.text;sp.p.style.right=o.btn?'86px':'12px';if(o.pips){const s=document.createElement('span');s.className='pips';s.innerHTML=Array.from({length:o.pips[2]},(_,i)=>`<img src="img/${o.pips[0]}.webp" alt="" class="${i<o.pips[1]?'':'no'}">`).join('');sp.p.append(s)}
  sp.go.style.display=o.btn?'':'none';sp.go.textContent=o.btn||'';sp.go.onclick=()=>o.act?.()}
const rise=d=>{pop(sp.img,[{transform:'translateY(105%)'},{transform:'translateY(-6%) rotate(-3deg)',offset:.6},{transform:'translateY(1%) rotate(2deg)',offset:.82},{transform:'rotate(-.9deg)'}],440,d);pop(sp.nm,[{transform:'scale(0)'},{transform:'scale(1.15)',offset:.7},{transform:'none'}],240,d+240)};
const talk=d=>{pop(sp.p,[{transform:'translateY(9px)',opacity:0},{transform:'none',opacity:1}],200,d);sp.p.querySelectorAll('.pips img').forEach((e,i)=>pop(e,[{transform:'scale(0)'},{transform:'scale(1.25)',offset:.7},{transform:'none'}],240,d+140+i*55));if(sp.go.style.display!=='none')pop(sp.go,[{transform:'scale(0)'},{transform:'scale(1.12)',offset:.7},{transform:'none'}],280,d+200)};
function flip(o){return flips=flips.then(async()=>{const r=run;
  if(!strip.classList.contains('on')){person(o);words(o);strip.classList.add('on');pop(strip,[{transform:'translateY(-10px) scale(.6)',opacity:0},{transform:'scale(1.04)',opacity:1,offset:.7},{transform:'none',opacity:1}],320);rise(170);talk(250);await nap(620);return}
  const swap=(o.icon||o.who)!==spk,out=[sp.p,sp.go].map(e=>e.animate([{opacity:1,transform:'none'},{opacity:0,transform:'translateY(-8px)'}],{duration:110,easing:'ease-in',fill:'forwards'}));
  if(swap)out.push(sp.img.animate([{transform:'none'},{transform:'translateY(105%)'}],{duration:150,easing:'ease-in',fill:'forwards'}));
  await nap(swap?150:110);out.forEach(a=>a.cancel());if(r!==run)return;if(swap)person(o);words(o);
  if(swap)rise(0);else pop(sp.img,[{transform:'none'},{transform:'translateY(-5px) scale(1.02,1.03)',offset:.4},{transform:'scale(1.02,.98)',offset:.75},{transform:'none'}],300);
  talk(swap?110:0);pop(sp.bal,[{transform:'none'},{transform:'scale(1.025,1.05)'},{transform:'none'}],220);await nap(280)}).catch(()=>{})}
const say=o=>{line=o;return flip(o)};
async function note(o,ms=1700){const back=line,r=run;await flip(o);await nap(ms);if(r===run&&line===back&&back)flip(back)}
function mute(){line=spk=null;strip.classList.remove('on');[strip,...Object.values(sp)].forEach(e=>e.getAnimations().forEach(a=>a instanceof CSSAnimation||a.cancel()));flips=Promise.resolve()}

/* ---------- crescimento ---------- */
function ring(have,need,pops){
  S.have=have;S.need=need;const r=27,c=2*Math.PI*r,g=need>8?2.2:4.5,s=c/need-g,lit=need===have;
  $('#face svg').innerHTML=`<circle cx="31" cy="31" r="30.4" fill="#5a2c12"/><circle cx="31" cy="31" r="23.6" fill="#fff3dc"/>`+Array.from({length:need},(_,i)=>`<circle cx="31" cy="31" r="${r}" fill="none" stroke="${i<have?(lit?'#8fdc3f':'#ffb92e'):'#8a5a38'}" stroke-width="4.6" stroke-linecap="${need>8?'butt':'round'}" stroke-dasharray="${s} ${c-s}" stroke-dashoffset="${-(i*(s+g)+g/2)+c/4}"/>`).join('');
  $('#count').textContent=have+'/'+need;
  if(pops){$('#face').animate([{transform:'scale(1)'},{transform:'scale(1.28)'},{transform:'scale(.95)'},{transform:'scale(1)'}],{duration:520,easing:'ease-out'});sparks(...RING,7)}
}
async function step(from=[180,head+60]){await fly('star',from,RING,40,720);ring(S.have+1,S.need,1)}

/* ---------- cuidados ---------- */
const CARE={food:{c:'#ffc23d',ic:'ic_food',n:'Comida'},bath:{c:'#7fd0cf',ic:'ic_bath',n:'Banho'},play:{c:'#ff9a55',ic:'ic_play',n:'Brincar'},sleep:{c:'#8aa5e6',ic:'ic_sleep',n:'Dormir'},brush:{c:'#f5a3b6',ic:'brush',n:'Escovar'}};
const card=id=>$('#care').querySelector(`[data-id=${id}]`);
function show(id,quiet){
  if(card(id))return;const c=CARE[id],b=document.createElement('button');b.className='care';b.dataset.id=id;b.setAttribute('aria-label',c.n);b.style.cssText=`--c:${c.c};--v:${S.v[id]};top:${H-178}px`;
  b.innerHTML=`<span class="in"><span class="halo"></span><span class="tank"><span class="fill"><svg viewBox="0 0 120 12" preserveAspectRatio="none"><path d="M0 6Q15-2 30 6T60 6T90 6T120 6V13H0Z"/></svg></span></span><img class="fr" src="img/card_frame.webp" alt=""><img class="ic" src="img/${c.ic}.webp" alt="">${id==='food'&&S.tag?`<span class="tag">${S.night?MOON:SUN}</span>`:''}</span>`;
  S.shown.push(id);$('#care').append(b);row();bind(b,id);
  if(!quiet)b.querySelector('.in').animate([{transform:'translateY(90px) scale(.2)'},{transform:'translateY(-14px) scale(1.15)',offset:.6},{transform:'none'}],{duration:560,easing:'ease-out'});
}
function row(){const n=S.shown.length,g=n>4?6:n>3?18:26,t=n*64+(n-1)*g;S.shown.forEach((id,i)=>{card(id).style.transform=`translateX(${(W-t)/2+i*(64+g)}px)`})}
function level(id,v){S.v[id]=v;card(id)?.style.setProperty('--v',v)}
function hot(id){document.querySelectorAll('.care').forEach(b=>b.classList.toggle('hot',b.dataset.id===id))}
function eaten(){card('food')?.querySelector('.tag')?.classList.add('done');S.ate=1}

/* ---------- mãozinha ---------- */
const hand=$('#hand');let ha=null,hs=null,ht=0;
const tip=p=>[p[0]-27,p[1]-3];
function guide(o){clearTimeout(ht);hs=o;ha?.cancel();ha=null;if(o)ht=setTimeout(drawHand,o.now?0:o.late||650)}
function drawHand(){
  if(!hs)return;const o=hs,a=tip(typeof o.a==='function'?o.a():o.a),T=(p,s=1,r=0)=>`translate(${p[0]}px,${p[1]}px) scale(${s}) rotate(${r}deg)`;ha?.cancel();
  if(o.t==='tap')ha=hand.animate([{transform:T([a[0]+10,a[1]+22]),opacity:0},{transform:T([a[0]+8,a[1]+16]),opacity:1,offset:.2},{transform:T(a,.88),opacity:1,offset:.42},{transform:T([a[0]+8,a[1]+16]),opacity:1,offset:.62},{transform:T([a[0]+8,a[1]+16]),opacity:1,offset:.9},{transform:T([a[0]+10,a[1]+22]),opacity:0}],{duration:1500,iterations:1/0,easing:'ease-in-out'});
  else if(o.t==='pat'){const d=o.w||52;ha=hand.animate([{transform:T([a[0]-d,a[1]]),opacity:0},{transform:T([a[0]-d,a[1]],.92),opacity:1,offset:.12},{transform:T([a[0]+d,a[1]+5],.92),opacity:1,offset:.34},{transform:T([a[0]-d,a[1]+2],.92),opacity:1,offset:.56},{transform:T([a[0]+d,a[1]+5],.92),opacity:1,offset:.8},{transform:T([a[0]+d,a[1]+8]),opacity:0}],{duration:2300,iterations:1/0,easing:'ease-in-out'})}
  else{const b=tip(o.b()),kf=[{transform:T(a,1),opacity:0},{transform:T(a,.9),opacity:1,offset:.14}];
    if(o.t==='rub'){[[-46,-30],[46,-12],[-46,14],[46,34]].forEach((d,i)=>kf.push({transform:T([b[0]+d[0],b[1]+d[1]],.9),opacity:1,offset:.36+i*.14}));kf.push({transform:T([b[0],b[1]+40],1),opacity:0})}
    else kf.push({transform:T(b,.9),opacity:1,offset:.66},{transform:T(b,1.05),opacity:1,offset:.8},{transform:T(b,1.05),opacity:0});
    ha=hand.animate(kf,{duration:o.t==='rub'?3000:2100,iterations:1/0,easing:'ease-in-out'})}
}
phone.addEventListener('pointerdown',()=>{if(hs){clearTimeout(ht);ha?.cancel();ha=null}},true);
addEventListener('pointerup',()=>{if(hs){clearTimeout(ht);ht=setTimeout(drawHand,2400)}});

/* ---------- ações ---------- */
const busy=()=>dog.clip!=='idle_breathe'&&dog.clip!=='pet_head';
async function need(list){await Promise.race([Promise.all(list.map(load)),new Promise(r=>setTimeout(r,4000))])}
async function eat(f,from){
  if(S.sleeping||S.eating)return;S.eating=1;const r=run,near=from[1]<head+230-(S.lift||0);closeTray(1);await Promise.all([need(['eat_enter','eat_loop','eat_exit']),fly(f.img,from,mouth(),near?70:92,near?200:560)]);if(r!==run)return;
  if(--f.q<1&&S.foods.length>1){S.foods.splice(S.foods.indexOf(f),1);S.best=0}else f.q=Math.max(1,f.q);if(f.m==='new')f.m='';
  play([['eat_enter',2.6],['eat_loop',1.5,1,{2:()=>{level('food',100);hearts(f.m==='fav'?8:3)}}],['eat_exit',2.4]],()=>{});
  await wait(1700);S.eating=0;if(MEAL.includes(f.t))eaten();sparks(...mid(card('food')),7);emit('fed');cared('food');
}
async function bathe(auto){
  const r=run;await need(['bath']);if(r!==run)return;
  if(auto){const g=$('#ghost');g.className='';g.src='img/sponge.webp';Object.assign(g.style,{left:0,top:0,width:'76px',height:'76px'});const p=mid(card('bath')),q=(x,y)=>`translate(${x-38}px,${y-38}px)`;for(let i=0;i<14;i++)setTimeout(()=>r===run&&foam(180+(i%2?48:-48),head+90+i*9),260+i*45);
    await g.animate([{transform:q(...p),opacity:1},{transform:q(130,head+90),opacity:1,offset:.3},{transform:q(232,head+120),opacity:1,offset:.5},{transform:q(130,head+160),opacity:1,offset:.7},{transform:q(232,head+200),opacity:1,offset:.9},{transform:q(232,head+190),opacity:0}],{duration:1000}).finished}
  if(r!==run)return;play([['bath',2.1,1,{5:()=>level('bath',100)}]]);for(let i=0;i<8;i++)setTimeout(()=>r===run&&foam(120+Math.random()*120,head+70+Math.random()*130),i*160);
  await wait(1500);sparks(...mid(card('bath')),7);emit('bathed');cared('bath');
}
async function toss(from){
  const r=run;await Promise.all([need(['play_ball']),fly('ball',from||mid(card('play')),[300,head+30],38,520)]);if(r!==run)return;
  play([['play_ball',1.7,1,{8:()=>{level('play',100);hearts(3)}}]]);await wait(1900);sparks(...mid(card('play')),7);emit('played');cared('play');
}
async function sleep(){
  const r=run;S.sleeping=1;ask();hot();await need(['sleep_enter','sleep_loop']);if(r!==run)return;phone.classList.add('on-night');
  $('#care').querySelectorAll('.care').forEach((b,i)=>b.querySelector('.in').animate([{transform:'none',opacity:1},{transform:'translateY(110px)',opacity:0}],{duration:300,delay:i*40,fill:'forwards',easing:'ease-in'}));
  $('#care').style.visibility='visible';$('#care').classList.add('off');play([['sleep_enter',1.5],['sleep_loop',1,1e9]]);await wait(1500);phone.classList.add('on-sleep');level('sleep',100);$('#wake').classList.add('up');emit('slept');
}
async function wake(){
  if(!S.sleeping)return;const r=run;$('#wake').classList.remove('up');phone.classList.remove('on-sleep','on-night');await need(['sleep_exit']);if(r!==run)return;S.sleeping=0;S.night=0;play([['sleep_exit',1.6]]);await wait(700);$('#care').classList.remove('off');
  $('#care').querySelectorAll('.care').forEach((b,i)=>{b.querySelector('.in').getAnimations().forEach(a=>a instanceof CSSAnimation||a.cancel());b.querySelector('.in').animate([{transform:'translateY(110px)',opacity:0},{transform:'translateY(-8px)',opacity:1,offset:.7},{transform:'none',opacity:1}],{duration:420,delay:i*70,fill:'backwards',easing:'ease-out'})});
  const t=card('food')?.querySelector('.tag');if(t&&S.morning){t.innerHTML=SUN;t.classList.remove('done');S.ate=0;level('food',16)}
  await wait(900);emit('woke');ask();
}
function petted(){hearts(4);if(!busy()&&imgs.pet_head)play([['pet_head',1.5]]);emit('petted');if(S.wish==='pet'&&now?.id==='pet'){S.wish=null;ask();step().then(()=>note({icon:'ic_heart',text:'Desejo atendido!'})).then(()=>emit('calm'))}}
function cared(id){if(now?.id===id)setTimeout((r=>()=>r===run&&ask())(run),500);else ask()}

/* ---------- o Tiro pede: um por vez ---------- */
const cloud=$('#cloud');let now=null;
const ASK={food:{ic:'ic_food'},bath:{ic:'ic_bath'},play:{ic:'ic_play'},pet:{ic:'pet'},gift:{ic:'ring',go:'Dar'},grow:{ic:'sprout',go:'Crescer'}};
function wants(){
  if(S.quiet||S.sleeping)return null;if(S.have>=S.need)return'grow';if(S.gift)return'gift';
  const low=['food','bath','play'].filter(i=>S.shown.includes(i)&&S.v[i]<40).sort((a,b)=>S.v[a]-S.v[b])[0];return low||S.wish||null}
function ask(){
  const id=wants();if((now?.id||null)===id)return;const had=!!now;now=id?{id}:null;hot(id&&CARE[id]?id:null);
  if(had)cloud.animate([{transform:'scale(1)',opacity:1},{transform:'scale(0)',opacity:0}],{duration:180,easing:'ease-in',fill:'forwards'});
  if(!id)return;const r=run;setTimeout(()=>{if(r!==run||now?.id!==id)return;const a=ASK[id];cloud.querySelector('.what').src='img/'+a.ic+'.webp';const d=cloud.querySelector('.do');d.textContent=a.go||'';d.style.display=a.go?'':'none';cloud.querySelector('.what').style.top=a.go?'11px':'18px';
    cloud.animate([{transform:'scale(0)',opacity:0},{transform:'scale(1.12)',opacity:1,offset:.6},{transform:'scale(1)',opacity:1}],{duration:420,easing:'ease-out',fill:'forwards'})},had?420:120);
}
cloud.onclick=()=>{const id=now?.id;if(!id||S.sleeping)return;
  if(id==='food')openTray();else if(id==='bath')bathe(1);else if(id==='play')toss();else if(id==='pet'){hearts(6);petted()}
  else if(id==='gift')give();else grow()};
async function give(){S.gift=null;ask();await fly('ring',mid(cloud),mouth(),58,640);hearts(8);play([['pet_head',1.4]]);sparks(...mouth(),9);await wait(500);await step(mouth());await wait(250);say({icon:'sprout',text:'Pronto! O Tiro já pode crescer.'});ask()}
async function grow(){S.quiet=1;ask();guide(null);const f=$('#flash');sparks(...mouth(),12);await f.animate([{opacity:0},{opacity:1}],{duration:700,fill:'forwards'}).finished;say({who:'lais',text:'Aqui começa a festa!',btn:'De novo',act:()=>go(S.id)});hearts(12);f.animate([{opacity:1},{opacity:0}],{duration:900,fill:'forwards'})}

/* ---------- roda de comidas ---------- */
const TY={papinha:'Papinha',sopinha:'Sopinha',mingau:'Mingau',petisco:'Petisco',biscoito:'Biscoito',racao:'Ração'},MEAL=['papinha','sopinha','mingau','racao'];
const wheel=$('#wheel'),veil=$('#veil'),spin=$('#spin'),w={pos:0,v:0,to:0,n:0,front:-1,cy:560,top:640,nodes:[],hold:0};
const near=(d,n)=>d-n*Math.round(d/n),gap=()=>2*Math.PI/Math.min(7,Math.max(2,w.n)),many=()=>S.foods.length>5;
function spot(i){const n=w.n,d=near(i-w.pos,n),a=Math.abs(d),t=d*gap(),c=Math.cos(t),few=n<=5?.62:.42;
  return n===1?{x:180,y:w.cy+22,s:1.14,z:1,o:1,a}:{x:180+126*Math.sin(t),y:w.cy+50*c,s:few+(1-few)*Math.pow((1+c)/2,2.5),z:c,o:n>7?Math.max(0,Math.min(1,(3.55-a)/.45)):1,a}}
function place(){
  w.nodes.forEach((e,i)=>{const p=spot(i);e.style.display=p.o?'':'none';if(!p.o)return;e.style.transform=`translate(${p.x}px,${p.y}px) scale(${p.s})`;e.style.zIndex=100+Math.round(p.z*50);e.style.opacity=p.o});
  const g=gap()*w.pos;[...$('#studs').children].forEach((e,j)=>{const t=j*Math.PI/8-g,c=Math.cos(t);e.style.display=c<-.12?'none':'';e.style.transform=`translate(${180+165*Math.sin(t)}px,${w.cy+79*c+7}px)`});
  const f=((Math.round(w.pos)%w.n)+w.n)%w.n;if(f!==w.front){w.front=f;plate()}
}
function plate(){const f=S.foods[w.front],P=$('#plate .in');
  P.innerHTML=(f.m==='fav'?'<img class="m" src="img/fav.webp" alt="Favorita">':f.m==='new'?'<span class="new">Nova!</span>':S.tag&&!S.ate&&MEAL.includes(f.t)?`<span class="m">${S.night?MOON:SUN}</span>`:'')+`<b>${f.n}</b>`+(S.first||f.q<2?'':`<i>×${f.q}</i>`);
  if(S.wheel>1){pop(P,[{transform:'translateY(6px)',opacity:.2},{transform:'none',opacity:1}],150);pop(w.nodes[w.front].querySelector('img'),[{transform:'none'},{transform:'scale(1.07,.95)',offset:.35},{transform:'scale(.98,1.04)',offset:.7},{transform:'none'}],240);navigator.vibrate?.(6);if(f.m==='fav')hearts(2,180,head-S.lift+40)}
  document.querySelectorAll('.ty').forEach(e=>e.classList.toggle('on',e.dataset.t===f.t));
}
function seat(){
  const m=many();w.top=m?H-104-42:H-62;w.cy=w.top-86;S.lift=Math.max(0,paws-w.cy+29);$('#world').style.transform=S.lift?`translateY(${-S.lift}px)`:'';
  $('#plat').style.top=w.cy-82+'px';$('#platsh').style.top=w.cy+50+'px';$('#glow').style.top=w.cy+(w.n===1?-2:26)+'px';spin.style.top=w.cy-112+'px';spin.style.height=w.top-w.cy+112+'px';$('#wheel .x').style.top=w.cy-128+'px';
  const wd=S.first?220:316;Object.assign($('#plate').style,{top:w.top+'px',left:(W-wd)/2+'px',width:wd+'px'});$('#plate .in').style.right=S.first?'0':'76px';$('#plate .give').style.display=S.first?'none':'';place();
}
function openTray(){
  if(S.sleeping||S.wheel||S.eating)return;hot();const n=w.n=S.foods.length;S.wheel=1;w.to=S.best||0;w.pos=w.to-(n>2?1.7:0);w.v=0;w.front=-1;w.hold=0;
  $('#dishes').innerHTML=S.foods.map(f=>`<div class="dish"><i class="sh"></i><img src="img/${f.img}.webp" alt=""></div>`).join('');w.nodes=[...$('#dishes').children];$('#studs').innerHTML='<i></i>'.repeat(16);
  const ts=[...new Set(S.foods.map(f=>f.t))];$('#types').innerHTML=many()?ts.map((t,i)=>`<button class="ty" data-t="${t}" style="--i:${i};left:${(W-ts.length*56)/2+i*56}px"><span></span><img src="img/${t==='racao'?'kibble':'ty_'+t}.webp" alt=""><b>${TY[t]}</b></button>`).join(''):'';$('#types').offsetWidth;
  document.querySelectorAll('.ty').forEach(b=>b.onpointerdown=e=>{e.preventDefault();pop(b,[{transform:'scale(.9)'},{transform:'none'}],200);const c=S.foods.map((f,i)=>f.t===b.dataset.t?near(i-w.pos,n):1/0),d=c.reduce((a,x)=>x<1/0&&(a===null||Math.abs(x)<Math.abs(a))?x:a,null),cur=S.foods[w.front].t===b.dataset.t;if(cur){const own=S.foods.map((f,i)=>f.t===b.dataset.t?i:-1).filter(i=>i>=0),nx=own[(own.indexOf(w.front)+1)%own.length];w.to=Math.round(w.pos)+near(nx-w.front,n)}else{const first=S.foods.findIndex(f=>f.t===b.dataset.t);w.to=Math.round(w.pos)+near(first-w.front,n)}});
  seat();w.nodes.forEach((e,i)=>{const d=Math.abs(near(i-w.to,n));if(d<4)pop(e.querySelector('img'),[{transform:'translateY(40px) scale(0)'},{transform:'translateY(-6px) scale(1.1)',offset:.7},{transform:'none'}],340,120+d*50)});
  wheel.classList.add('up');veil.classList.add('on');$('#care').classList.add('away');cloud.classList.add('away');strip.classList.toggle('hush',!S.first);$('#tabs').classList.add(many()?'food':'away');emit('tray');setTimeout(()=>{if(S.wheel)S.wheel=2},380);
}
function closeTray(fed){if(!S.wheel)return;S.wheel=0;$('#world').style.transform='';wheel.classList.remove('up');veil.classList.remove('on');$('#care').classList.remove('away');cloud.classList.remove('away');strip.classList.remove('hush');$('#tabs').classList.remove('food','away');if(!fed){emit('closed');if(now&&CARE[now.id])hot(now.id)}}
function spinTick(dt){if(!S.wheel||w.hold||!w.n)return;if(Math.abs(w.to-w.pos)<.0008&&Math.abs(w.v)<.004){if(w.pos!==w.to){w.pos=w.to;place()}return}
  const h=dt/4000;for(let i=0;i<4;i++){w.v+=(120*(w.to-w.pos)-19*w.v)*h;w.pos+=w.v*h}place()}
const frontAt=()=>{const p=spot(((Math.round(w.to)%w.n)+w.n)%w.n);return[180,w.cy+(w.n===1?-14:18)]};
function pick(p){let b=-1,z=-9;w.nodes.forEach((e,i)=>{const q=spot(i);if(q.o<.5||q.z<z)return;const dx=(p[0]-q.x)/(60*q.s),dy=(p[1]-(q.y-30*q.s))/(54*q.s);if(dx*dx+dy*dy<1){b=i;z=q.z}});return b}
function serve(p){const f=S.foods[w.front];if(!f)return;eat(f,p||[180,w.cy+16])}
$('#plate .give').onclick=()=>serve();
spin.onpointerdown=e=>{
  if(!S.wheel||e.button)return;e.preventDefault();const s=at(e),id=e.pointerId,from=w.pos,px=Math.min(113,126*gap()),hit=pick(s),g=$('#ghost');let mode='',p=s,v=0,lt=e.timeStamp;w.hold=1;w.v=0;
  const mv=ev=>{if(ev.pointerId!==id)return;const q=at(ev),dx=q[0]-s[0],dy=q[1]-s[1];
    if(!mode&&Math.hypot(dx,dy)>8){mode=hit===w.front&&dy<0&&-dy>Math.abs(dx)*.8?'lift':'spin';if(mode==='lift'){g.src='img/'+S.foods[w.front].img+'.webp';g.getAnimations().forEach(a=>a.cancel());Object.assign(g.style,{width:'104px',height:'88px',opacity:1});w.nodes[w.front].classList.add('gone')}}
    if(mode==='spin'&&w.n>1){const d=Math.max(1,ev.timeStamp-lt);v=v*.6+(-(q[0]-p[0])/px/d*1000)*.4;w.pos=from-dx/px;place()}
    if(mode==='lift'){const up=ev.pointerType==='mouse'?0:30;g.style.left=q[0]-52+'px';g.style.top=q[1]-48-up+'px'}
    p=q;lt=ev.timeStamp};
  const up=ev=>{if(ev.pointerId!==id)return;removeEventListener('pointermove',mv);removeEventListener('pointerup',up);removeEventListener('pointercancel',up);w.hold=0;const ok=ev.type==='pointerup';
    if(!mode){w.to=Math.round(w.pos);if(ok&&hit>=0){if(hit===w.front)serve();else w.to=Math.round(w.pos)+near(hit-w.front,w.n)}return}
    if(mode==='spin'){if(ev.timeStamp-lt>90)v=0;w.v=v;w.to=Math.round(w.pos+v*.24);return}
    const nd=w.nodes[w.front],hd=head-S.lift;g.style.opacity=0;if(ok&&p[0]>70&&p[0]<290&&p[1]>hd-30&&p[1]<Math.max(hd+215,w.cy-84)){const y=p[1]-(ev.pointerType==='mouse'?0:30);nd.style.visibility='hidden';serve([p[0],y]);return}
    nd.classList.remove('gone');g.animate([{transform:'none',opacity:1},{transform:`translate(${180-p[0]}px,${w.cy+16-p[1]}px)`,opacity:.4}],{duration:200,easing:'ease-in'})};
  addEventListener('pointermove',mv);addEventListener('pointerup',up);addEventListener('pointercancel',up)};
veil.onpointerdown=()=>closeTray();$('#wheel .x').onclick=()=>closeTray();

/* ---------- toque e arrasto ---------- */
function drag(el,o){
  el.onpointerdown=e=>{
    if(e.button)return;e.preventDefault();const s=at(e),g=$('#ghost'),id=e.pointerId;let on=false,p=s,lp=s;el.classList.add('down');
    const mv=ev=>{if(ev.pointerId!==id)return;p=at(ev);const d=Math.hypot(p[0]-s[0],p[1]-s[1]);if(!on&&d>9&&o.src){on=true;g.src='img/'+o.src+'.webp';g.getAnimations().forEach(a=>a.cancel());Object.assign(g.style,{width:o.size+'px',height:o.size+'px',opacity:1})}
      if(on){const lift=ev.pointerType==='mouse'?0:26;g.style.left=p[0]-o.size/2+'px';g.style.top=p[1]-o.size/2-lift+'px';if(o.move?.([p[0],p[1]-lift],Math.hypot(p[0]-lp[0],p[1]-lp[1])))up(ev)}lp=p};
    const up=ev=>{if(ev.pointerId!==id)return;removeEventListener('pointermove',mv);removeEventListener('pointerup',up);removeEventListener('pointercancel',up);el.classList.remove('down');
      if(!on){if(ev.type==='pointerup')o.tap?.();return}
      const ok=o.drop?.(p);if(ok||o.done?.()){g.style.opacity=0;return}
      const h=mid(el);g.animate([{transform:'none',opacity:1},{transform:`translate(${h[0]-p[0]}px,${h[1]-p[1]}px) scale(.5)`,opacity:0}],{duration:260,easing:'ease-in'});g.style.opacity=0};
    addEventListener('pointermove',mv);addEventListener('pointerup',up);addEventListener('pointercancel',up)};
}
function bind(b,id){
  if(id==='food')drag(b,{tap:openTray});
  if(id==='sleep')drag(b,{tap:sleep});
  if(id==='play')drag(b,{src:'ball',size:44,tap:()=>toss(),drop:p=>p[1]<H-230?(toss(p),true):false});
  if(id==='brush')drag(b,{src:'brush',size:60,tap:()=>{level('brush',100);hearts(4);play([['pet_head',1.4]])},drop:p=>p[1]<paws?(level('brush',100),hearts(6),true):false});
  if(id==='bath'){let rub=0,ok=false;drag(b,{src:'sponge',size:70,tap:()=>bathe(1),move:(p,d)=>{if(p[0]>76&&p[0]<284&&p[1]>head&&p[1]<paws){rub+=d;if(Math.random()<.5)foam(...p);if(rub>420){rub=0;ok=true;bathe();return true}}},done:()=>{const r=ok;ok=false;rub=0;return r}})}
}
let pet=null;
phone.addEventListener('pointerdown',e=>{if(e.target!==phone||S.sleeping||S.wheel)return;const p=at(e);if(S.box){if(p[1]>paws-350&&p[1]<paws+20&&p[0]>30&&p[0]<330){if(S.box===1)emit('box');else if(S.box===2){S.rub={p,id:e.pointerId};stroke(46,p)}}return}
  if(p[0]>78&&p[0]<282&&p[1]>head&&p[1]<paws)pet={d:0,p,id:e.pointerId}});
addEventListener('pointermove',e=>{if(S.rub&&e.pointerId===S.rub.id){const p=at(e);stroke(Math.hypot(p[0]-S.rub.p[0],p[1]-S.rub.p[1]),p);if(S.rub)S.rub.p=p;return}
  if(!pet||e.pointerId!==pet.id)return;const p=at(e);pet.d+=Math.hypot(p[0]-pet.p[0],p[1]-pet.p[1]);pet.p=p;if(pet.d>70){pet.d=0;pet.n=(pet.n||0)+1;const e2=fx('',p[0],p[1]-20,20,'','ic_heart');gone(e2,[{transform:'scale(0)'},{transform:'translateY(-14px) scale(1.1)',offset:.3},{transform:'translateY(-60px) scale(.7)',opacity:0}],{duration:900});if(pet.n===3)petted()}});
addEventListener('pointerup',e=>{if(S.rub&&e.pointerId===S.rub.id){S.rub=null;return}if(!pet||e.pointerId!==pet.id)return;if(!pet.n&&pet.d<10)petted();pet=null});

/* ---------- a caixinha: o carinho faz ele subir ---------- */
const box=$('#box'),lid=$('#box .lid'),pup=$('#box .in img'),peek=$('#box .peek'),air=$('#pup'),bx={y:90,to:90,r:0,tr:0,sum:0,h:0};
const LOW=78,FULL=560;
function boxTick(dt){if(!S.box)return;const q=1-Math.exp(-dt/90);bx.y+=(bx.to-bx.y)*q;bx.r+=(bx.tr-bx.r)*q;const t=last/1000,b=S.box===2?Math.sin(t*2.6)*1.4:0;pup.style.transform=`translateY(${bx.y+b}px) rotate(${bx.r}deg)`}
function stroke(d,p){if(S.box!==2)return;if(p[1]<paws-352||p[1]>paws-60)return;bx.sum+=Math.min(d,40);bx.h+=d;bx.tr=Math.max(-5,Math.min(5,(p[0]-180)*.045));bx.to=Math.max(0,LOW*(1-bx.sum/FULL));
  if(bx.h>74){bx.h=0;const e=fx('',p[0],p[1]-22,22,'','ic_heart');gone(e,[{transform:'scale(0)'},{transform:'translateY(-14px) scale(1.15)',offset:.3},{transform:'translateY(-64px) scale(.7)',opacity:0}],{duration:900})}
  if(bx.sum>FULL*.5&&!bx.half){bx.half=1;emit('half')}if(bx.sum>=FULL){S.rub=null;emit('out')}}
const shake=(n=1)=>{pop(box,[{transform:'none'},{transform:'translateX(-4px) rotate(-2.2deg)'},{transform:'translateX(4px) rotate(2deg)'},{transform:'translateX(-3px) rotate(-1.6deg)'},{transform:'translateX(2px) rotate(1deg)'},{transform:'none'}],440,0,'ease-in-out');pop(lid,[{transform:'none'},{transform:`translateY(${-7*n}px) rotate(-1.6deg)`,offset:.3},{transform:'none',offset:.5},{transform:`translateY(${-4*n}px) rotate(1.2deg)`,offset:.72},{transform:'none'}],440)};
function boxReset(on){S.box=on?.5:0;box.getAnimations({subtree:true}).forEach(a=>a.cancel());air.getAnimations().forEach(a=>a.cancel());['#rays','#boxsh','#dim'].forEach(q=>$(q).getAnimations().forEach(a=>a.cancel()));Object.assign(bx,{y:120,to:120,r:0,tr:0,sum:0,h:0,half:0});
  box.style.display=$('#boxsh').style.display=on?'block':'none';lid.style.display='';peek.style.display='none';pup.style.visibility='hidden';cv.style.opacity=$('#shadow').style.opacity=on?0:1;$('#dim').style.opacity=on?.95:0;$('#rays').style.opacity=0}
const opening=$('#open'),logo=$('#open .logo'),bar=$('#open .bar'),art=$('#open .art');
function loading(ms,pic){opening.getAnimations({subtree:true}).forEach(a=>a.cancel());art.style.display=pic?'block':'none';logo.style.opacity=bar.style.opacity=1;$('#open .f').animate([{clipPath:'inset(0 96% 0 0)'},{clipPath:'inset(0 58% 0 0)',offset:.4},{clipPath:'inset(0 0 0 0)'}],{duration:ms,easing:'ease-in-out',fill:'both'})}
function loaded(){bar.animate([{transform:'none',opacity:1},{transform:'translateY(60px)',opacity:0}],{duration:320,easing:'ease-in',fill:'forwards'});logo.animate([{transform:'none'},{transform:'translateY(14px) scale(1.03)',offset:.3},{transform:'translateY(-210px)'}],{duration:520,easing:'ease-in',fill:'forwards'})}
function noOpening(){opening.getAnimations({subtree:true}).forEach(a=>a.cancel());logo.style.opacity=bar.style.opacity=0;art.style.display='none'}
async function arrival(){
  boxReset(1);loading(2300);await wait(650);shake(.6);bark(262,paws-236);await wait(1100);shake(.6);await wait(650);loaded();await wait(420);$('#dim').style.opacity=.75;
  S.box=1;say({who:'lais',text:'Oi, eu sou a Laís! Toque na caixinha.'});guide({t:'tap',a:()=>[180,paws-150],late:1500});
  const r=run;(async()=>{await nap(1700);while(r===run&&S.box===1){shake();bark(...(Math.random()<.5?[272,paws-240,'Au!',9]:[86,paws-236,'Au!',-9]));await nap(2300)}})();
  await any('box');guide(null);S.box=1.5;shake(2);await wait(430);
  // abre: a tampa voa, a luz sai e as orelhinhas aparecem
  $('#rays').animate([{opacity:0,transform:'scale(.2) rotate(0)'},{opacity:1,transform:'scale(1.05) rotate(24deg)',offset:.16},{opacity:.85,transform:'scale(1) rotate(150deg)'}],{duration:14000,fill:'forwards'});
  lid.animate([{transform:'none',opacity:1},{transform:'translate(34px,-170px) rotate(22deg)',opacity:1,offset:.38},{transform:'translate(150px,-150px) rotate(64deg)',opacity:1,offset:.66},{transform:'translate(300px,40px) rotate(130deg)',opacity:0}],{duration:900,easing:'cubic-bezier(.2,.7,.6,1)',fill:'forwards'});
  pop(box,[{transform:'none'},{transform:'scale(1.05,.93)',offset:.3},{transform:'scale(.98,1.04)',offset:.65},{transform:'none'}],380);sparks(180,paws-150,14,150);$('#dim').style.opacity=.35;
  pup.style.visibility='';await wait(260);bx.to=LOW;S.box=2;await wait(420);
  say({who:'lais',text:'É um filhotinho! Faça carinho nele.'});guide({t:'pat',a:()=>[180,paws-196],late:700});
  const h=await any('half','out');if(h==='half'){guide(null);say({who:'lais',text:'Ele gostou! Mais um pouquinho…'});guide({t:'pat',a:()=>[180,paws-232],late:2600});await any('out')}
  guide(null);S.box=2.5;bx.to=0;bx.tr=0;await wait(200);pup.style.visibility='hidden';peek.style.display='block';hearts(5,180,paws-250);
  pop(peek,[{transform:'translateY(5px)'},{transform:'translateY(-3px)',offset:.6},{transform:'none'}],260);bark(278,paws-300,'Au!',8);await wait(850);
  // pula para fora
  await peek.animate([{transform:'none'},{transform:'translateY(9px) scaleY(.97)'}],{duration:150,easing:'ease-out',fill:'forwards'}).finished;peek.style.display='none';$('#rays').animate([{opacity:.85},{opacity:0}],{duration:900,fill:'forwards'});$('#dim').style.opacity=0;
  pop(box,[{transform:'scale(1.03,.95)'},{transform:'none'}],260);
  await air.animate([{transform:'translateY(-52px) scale(.86) rotate(0)',opacity:1},{transform:'translateY(-176px) scale(.98) rotate(-5deg)',opacity:1,offset:.42,easing:'ease-in'},{transform:'translateY(0) scale(1) rotate(3deg)',opacity:1}],{duration:640,easing:'ease-out',fill:'forwards'}).finished;
  cv.style.opacity=$('#shadow').style.opacity=1;cv.style.transformOrigin='280px '+(cv.offsetHeight*.853)+'px';cv.animate([{transform:'scale(1.07,.88)'},{transform:'scale(.97,1.04)',offset:.5},{transform:'none'}],{duration:360,easing:'ease-out'});
  air.animate([{opacity:1,transform:'scale(1.07,.88)'},{opacity:0,transform:'scale(1.02,.94)'}],{duration:110,fill:'forwards'});sparks(180,paws-6,8,90);hearts(9);S.box=0;box.style.display='block';
  say({who:'lais',text:'Esse é o Tiro! Agora ele mora com você.'});play([['pet_head',1.3]]);bark(262,head+24,'Au au!',7);await wait(2300);
  // a caixa sai de cena
  $('#boxsh').animate([{opacity:1},{opacity:0}],{duration:400,fill:'forwards'});await box.animate([{transform:'none',opacity:1},{transform:'translate(-26px,-34px) rotate(-5deg)',opacity:1,offset:.35},{transform:'translate(-250px,10px) rotate(-16deg)',opacity:1}],{duration:620,easing:'ease-in',fill:'forwards'}).finished;box.style.display=$('#boxsh').style.display='none';
}
/* abrir de novo: o desenho do carregamento se transforma no quarto */
async function reopen(){
  loading(1500,1);await wait(1650);loaded();await wait(260);const z=art.z,s=1.85,ox=parseFloat(art.style.left),oy=parseFloat(art.style.top);
  await art.animate([{transform:'none',opacity:1},{transform:`translate(${180-ox-646*z*s}px,${head+92-oy-868*z*s}px) scale(${s})`,opacity:1,offset:.72},{transform:`translate(${180-ox-646*z*s*1.06}px,${head+92-oy-868*z*s*1.06}px) scale(${s*1.06})`,opacity:0}],{duration:900,easing:'cubic-bezier(.5,0,.3,1)',fill:'forwards'}).finished;art.style.display='none'}

/* ---------- topo, parede e abas ---------- */
const TABS=[['pet','Tiro'],['map','Mapa'],['tasks','Missões'],['bag','Mochila']];
function tabs(n){const t=$('#tabs');t.querySelectorAll('.tab').forEach(e=>e.remove());if(!n){t.classList.remove('up');return}
  const c=n===4?86:110,x=(W-c*n)/2;TABS.slice(0,n).forEach((a,i)=>{const b=document.createElement('button');b.className='tab'+(i?'':' act');b.style.left=x+i*c+(c-86)/2+'px';b.innerHTML=`<img class="sock" src="img/socket.webp" alt=""><img class="pict" src="img/tab_${a[0]}.webp" alt=""><b class="lab">${a[1]}</b>`;b.onclick=()=>i&&note({icon:'tab_'+a[0],text:`Aqui abre ${['','o Mapa','as Missões','a Mochila'][i]}.`});t.append(b)});t.classList.add('up')}
$('#face').onclick=()=>S.have>=S.need?grow():note({icon:'sprout',text:`Aqui abre o que falta para crescer.`},2300);
$('#gear').onclick=()=>note({icon:'gear',text:'Aqui abrem os ajustes.'});
$('#coins').onclick=()=>note({icon:'coin',text:'Suas moedas.'});
$('#book').onclick=()=>note({icon:'notebook',text:'O Caderninho mora na estante.'});
$('#photo').onclick=()=>{$('#big').classList.add('on')};$('#big').onclick=()=>$('#big').classList.remove('on');
$('#wake').onclick=wake;

/* ---------- cenas ---------- */
const F=(t,img,n,q,m)=>({t,img:img?`d_${t}_${img}`:'',n,q,m});
const pantry=()=>[F('papinha','cenoura-batata','Papinha de cenoura e batata',2),F('papinha','cenoura-ovo','Papinha de cenoura e ovo',1,'fav'),F('papinha','batata-peixe','Papinha de peixe',2),F('papinha','abobora-milho-leite','Papinha de abóbora, milho e leite',1,'new'),
  F('sopinha','cenoura-batata-abobrinha','Sopinha de cenoura, batata e abobrinha',1),F('sopinha','batata_doce-abobora-peixe_grande','Sopinha de abóbora, batata-doce e peixe',1,'new'),F('sopinha','cenoura-batata-peixe','Sopinha do pescador',2),
  F('mingau','aveia-banana','Mingau de aveia e banana',3),F('mingau','arroz-maca-leite','Arroz-doce do Tiro',1),F('mingau','milho-banana','Curau do Tiro',2,'new'),
  F('petisco','batata_doce','Petisco de batata-doce',4),F('petisco','melancia-leite','Petisco de melancia e leite',2,'new'),F('petisco','cenoura','Petisco de cenoura',2),F('petisco','maca','Petisco de maçã',3),
  F('biscoito','aveia-maca','Biscoito de aveia e maçã',2),F('biscoito','milho-ovo','Biscoito de milho e ovo',1),F('biscoito','aveia-abobora','Biscoito de aveia e abóbora',3),{t:'racao',img:'kibble',n:'Ração',q:3}];
const trio=()=>[F('sopinha','cenoura-batata-abobrinha','Sopinha de cenoura, batata e abobrinha',2),F('petisco','cenoura','Petisco de cenoura',4),{t:'racao',img:'kibble',n:'Ração',q:3}];
function reset(o){
  run++;subs=[];now=null;guide(null);mute();closeTray(1);S={v:{},shown:[],foods:[{t:'papinha',img:'mash',n:'Papinha da vovó',q:1}],...o};
  phone.className='';$('#care').innerHTML='';$('#care').className='';$('#wake').classList.remove('up');phone.querySelectorAll('.fx').forEach(e=>e.remove());$('#flash').getAnimations().forEach(a=>a.cancel());$('#ghost').style.opacity=0;
  $('#big').classList.remove('on');cloud.getAnimations().forEach(a=>a.cancel());cloud.classList.remove('away');cv.getAnimations().forEach(a=>a.cancel());noOpening();boxReset(0);
  dog.queue=[];dog.done=null;dog.clip='idle_breathe';dog.i=0;dog.t=0;dog.speed=1;dog.loops=0;dog.at=null;dog.fade=1;dog.dirty=1;
  ring(o.have,o.need);[['#face',o.face],['#coins',o.coins],['#gear',o.gear],['#photo',o.photo],['#book',o.book]].forEach(x=>$(x[0]).classList.toggle('hide',!x[1]));tabs(o.tabs||0);
}
const NEW={have:0,need:5,quiet:1,first:1,v:{food:10,bath:18,play:22,sleep:24}},FULLUI={need:13,face:1,coins:1,gear:1,photo:1,book:1,tabs:4,tag:1};
async function firstDay(){
  say({who:'lais',text:'Ele está com fome! Dê a papinha.'});await wait(500);show('food');
  for(;;){hot('food');guide({t:'tap',a:()=>mid(card('food'))});await any('tray');say({who:'lais',text:'Leve a papinha até a boquinha dele.'});guide({t:'drag',a:frontAt,b:mouth});if(await any('fed','closed')==='fed')break}
  guide(null);say({icon:'check',text:'Que delícia!'});await wait(900);$('#face').classList.remove('hide');pop($('#face'),[{transform:'scale(0)'},{transform:'scale(1.2)',offset:.7},{transform:'scale(1)'}],420);await wait(300);await step();await wait(700);
  say({who:'lais',text:'Banho! Esfregue a espuma nele.'});show('bath');hot('bath');guide({t:'rub',a:()=>mid(card('bath')),b:()=>[180,head+130]});await any('bathed');
  guide(null);say({icon:'check',text:'Cheirosinho!'});await wait(800);await step();await wait(700);
  say({who:'lais',text:'Jogue a bolinha para ele!'});show('play');hot('play');guide({t:'drag',a:()=>mid(card('play')),b:()=>[286,head+120]});await any('played');
  guide(null);say({icon:'check',text:'Boa! Ele adorou.'});await wait(1100);await step();await wait(700);
  say({who:'lais',text:'Que soninho… Hora de dormir.'});show('sleep');hot('sleep');guide({t:'tap',a:()=>mid(card('sleep'))});await any('slept');
  guide(null);say({icon:'ic_sleep',text:'Shhh… boa noite, Tiro.'});await wait(1500);await step();guide({t:'tap',a:()=>mid($('#wake'))});await any('woke');guide(null);
  tabs(2);await wait(500);say({who:'bloblo',text:'Venha ao Sítio plantar cenoura!',btn:'Ir',act:()=>say({who:'bloblo',text:'Daqui a história segue no Sítio.',btn:'De novo',act:()=>go('caixa')})});guide({t:'tap',a:()=>mid(sp.go)});
}
let opened=0;
const SCENES=[
 {id:'caixa',n:'Caixinha',s:'A surpresa chega no próprio quarto. Quanto mais carinho, mais ele sai.',async go(){reset({id:'caixa',...NEW});await arrival();mark('first');firstDay()}},
 {id:'first',n:'1º dia',s:'A tela começa vazia. Cada botão chega na hora de usar.',async go(){reset({id:'first',...NEW});await wait(700);firstDay()}},
 {id:'day',n:'Normal',s:'Toque em Comida: 18 pratos na roda. Gire com o dedo ou pule pelo tipo.',async go(){
  reset({id:'day',have:4,...FULLUI,wish:'pet',best:1,v:{food:14,bath:26,play:64,sleep:82},foods:pantry()});
  ['food','bath','play','sleep'].forEach(i=>show(i,1));if(!opened){opened=1;await reopen()}say({who:'bloblo',text:'Colher cenouras',pips:['carrot',1,4],btn:'Ir',act:()=>note({who:'bloblo',text:'O botão leva direto ao Sítio.'})});await wait(700);ask();await any('calm');await wait(3200);note({icon:'carrot',text:'As cenouras do Sítio cresceram!'},2600)}},
 {id:'gift',n:'Presente',s:'Ele pede, você dá ali mesmo. E já pode crescer.',async go(){
  reset({id:'gift',have:12,...FULLUI,ate:1,gift:1,v:{food:88,bath:74,play:81,sleep:70},foods:trio()});
  ['food','bath','play','sleep'].forEach(i=>show(i,1));eaten();say({who:'lais',text:'Dar o mordedor ao Tiro'});await wait(700);ask()}},
 {id:'night',n:'Noite',s:'Ele dorme e a tela descansa junto: só um botão.',async go(){
  reset({id:'night',have:4,...FULLUI,ate:1,night:1,morning:1,v:{food:70,bath:62,play:48,sleep:30},foods:pantry(),best:7});
  ['food','bath','play','sleep'].forEach(i=>show(i,1));eaten();say({who:'bloblo',text:'Colher cenouras',pips:['carrot',1,4],btn:'Ir',act:()=>note({who:'bloblo',text:'Dá para jogar enquanto ele dorme.'})});await wait(500);sleep()}}
];
let cur=null;
function mark(id){cur=SCENES.find(s=>s.id===id);document.querySelectorAll('#moments button').forEach(b=>{const on=b.dataset.id===id;b.setAttribute('aria-pressed',on);if(on)b.scrollIntoView({inline:'center',block:'nearest',behavior:'smooth'})});seen=0;now0()}
function go(id){mark(SCENES.some(s=>s.id===id)?id:'caixa');cur.go()}
const OLD={caixa:['box0','box1','box2','box3'],first:['first','first2','first3','first4'],day:['day','food','food2','day2'],gift:['gift'],night:['night']};let seen=0;
function now0(){const l=OLD[cur.id];$('#today img').src='img/hoje_'+l[seen%l.length]+'.webp'}
setInterval(()=>{if($('#today').classList.contains('on')&&OLD[cur.id].length>1){seen++;now0()}},1900);
function compare(old){if(old){seen=0;now0()}$('#today').classList.toggle('on',old);$('#b-old').setAttribute('aria-pressed',old);$('#b-new').setAttribute('aria-pressed',!old)}
$('#moments').innerHTML=SCENES.map(s=>`<button data-id="${s.id}" aria-pressed="false">${s.n}<small>${s.s}</small></button>`).join('');
$('#moments').onclick=e=>{const b=e.target.closest('button');if(b){compare(false);go(b.dataset.id)}};
$('#b-old').onclick=()=>compare(true);$('#b-new').onclick=()=>compare(false);
phone.addEventListener('contextmenu',e=>e.preventDefault());
addEventListener('resize',fit);
fit();
const boot=location.hash.slice(1),pic=s=>{const i=new Image;i.src='img/'+s+'.webp';return i.decode?.().catch(()=>{})};
Promise.all([load('idle_breathe'),pic('room'),pic('box_open'),pic('box_lid'),pic('op_logo'),document.fonts?.ready]).then(()=>{$('#load').classList.add('off');requestAnimationFrame(t=>{last=t;tick(t)});go(boot||'caixa');['box_pup','box_peek','box_jump','rays','b_lais','b_bloblo','tray','btn_ok','btn_go','chip','chip_on','fav',...Object.keys(TY).filter(t=>t!=='racao').map(t=>'ty_'+t)].forEach(pic);['pet_head','eat_enter','eat_loop','eat_exit','bath','play_ball','sleep_enter','sleep_loop','sleep_exit'].reduce((p,c)=>p.then(()=>load(c)),Promise.resolve()).then(()=>pantry().forEach(f=>pic(f.img)))});
window.__home={go,S:()=>S,w,bx,emit,compare,zones:v=>$('#zones').classList.toggle('on',v),openTray,closeTray,frontAt,mouth,skip:()=>opened=1,at:()=>({H,k,paws,head})};
}
