// Quantas pescarias cada desafio leva, com os robôs do laboratório. node medida.js
const L='/home/user/tiro-adventure/tools/lab_briga/';const lago=require(L+'robo_lago.js'),briga=require(L+'robo.js');
for(const bot of ['vitor','iniciante'])for(const id of ['lambari','barrigudinho','tilapia','cara','mandi','piau']){let n=200,hook=0,quick=0,calm=0,win=0,k3=0,ace=0;
for(let s=1;s<=n;s++){const d=lago.play(id,bot,'normal',s*13+5),r=d.report();if(!r.hooked)continue;hook++;const b=briga.play(id,bot,'normal',s*7+3);const D=b.duel||b;if(D.state!=='won')continue;win++;const q=r.perfectHook,c=r.scares===0&&r.spat===0,k=D.stars()===3;quick+=q;calm+=c;k3+=k;ace+=q&&k;}
const p=x=>Math.round(100*x/n)+'%';console.log(bot.padEnd(10),id.padEnd(13),'morde',p(hook),'pega',p(win),'rápido',p(quick),'sem susto',p(calm),'sem nó',p(k3),'craque',p(ace));}
