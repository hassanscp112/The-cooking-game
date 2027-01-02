// Things that must always be true, whatever happens in a world.
const M=require('../sim.js'),W=require('../words.js');let bad=0;const fail=(...a)=>{if(bad++<25)console.log('FAIL',...a)};
const BAN=/\b(god|pray|church|chapel|priest|saint|cross|magic|spell|witch|curse[ds]?|wine|beer|ale|mead|drunk|tavern|pork|pig|ham|bacon|bet|gambl|dice|luck(y)?|statue|naked|kiss|ghost|devil|hell|heaven|omen|interest)\b/i;
const from=+process.argv[2]||1,to=+process.argv[3]||8;const DE=Object.keys(M.DEEDS);const said={};
for(let sd=from;sd<=to;sd++){const s=M.make(sd*104729);let last=0;
 for(let i=0;i<150*52;i++){M.step(s);
  if(i%37===0){for(const h of M.homes()){if(!(h.grain>=-1e-6&&h.coins>=-1e-6&&h.food>=-1e-6))fail('negative',sd,s.week,h.id,h.grain,h.coins,h.food);if(!h.house)fail('no house',sd,s.week,h.fam);const b=M.house(h.house);if(b&&b.hh!==h.id)fail('house not theirs',sd,s.week,h.fam,b.state);}
   const c={};for(const id of s.alive){const p=M.person(id);if(p.died!==null)fail('dead in alive',sd,s.week,p.name);if(M.here(p)){const h=M.hh(p.hh);if(!h||!h.m.includes(id))fail('homeless',sd,s.week,p.name,p.hh,p.job,p.at);if(M.age(p)>=16.2&&!p.job)fail('no job',sd,s.week,p.name);if(M.CRAFTS.includes(p.job))c[p.job]=(c[p.job]||0)+1;
     if(p.spouse){const q=M.person(p.spouse);if(!q||q.spouse!==id||q.died!==null)fail('spouse',sd,s.week,p.name);if(M.age(p)<17.9)fail('married too young',p.name,M.age(p));if(M.kin(p,q)&&s.week>20)fail('kin married',sd,p.name,q.name);}
     for(const t of W.talk(s,p)){said[t.replace(/\[\[.*?\]\]/g,'N')]=1;if(BAN.test(t))fail('word',t);if(/undefined|NaN|null/.test(t))fail('talk',t)}
     for(const m of p.mem){const t=W.memory(s,p,m);if(!t||/undefined|NaN|null/.test(t))fail('memory',m.k,m.told,t)}}}
   for(const k in c)if(c[k]>2)fail('too many',sd,s.week,k,c[k]);
   for(const x of W.signs(s))if(/undefined|NaN|null/.test(x.text))fail('sign',x.text);}
  if(i%90===45&&i>1000){const k=DE[Math.floor(M.roll('deed')*DE.length)],f=s.alive.map(M.person).filter(M.here);if(f.length>3){const p=f[i%f.length],q=f[(i*7+1)%f.length];if(p!==q){const a=p.id,b=k==='home'?s.book[0]:q.id;M.act(s,k,a,b);}}}
  for(;last<s.events.length;last++){const e=s.events[last];if(BAN.test(e.text))fail('word',e.text);if(/undefined|NaN|null/.test(e.text))fail('text',e.type,e.text);for(const b of e.because)if(b>=e.id)fail('cause after effect',e.type);}
 }
 const r=M.again(s,-1);const sig=x=>x.events.length+'|'+x.alive.join()+'|'+x.events.slice(-40).map(e=>e.text).join();if(sig(r)!==sig(s))fail('the same seed and deeds gave another world',sd,r.events.length,s.events.length);
}
console.log(bad?bad+' faults':'all good','worlds',from,'to',to,'| different things said',Object.keys(said).length);process.exit(bad?1:0);
