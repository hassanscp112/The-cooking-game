// Many worlds, many years: does the village stay alive, and is what happens believable?
const {Worker,isMainThread,workerData,parentPort}=require('worker_threads');const Sim=require('../sim.js');const n=+process.argv[2]||40,yrs=+process.argv[3]||200,CPU=4;
const q=(a,p)=>{a=a.slice().sort((x,y)=>x-y);return a.length?+a[Math.floor((a.length-1)*p)].toFixed(2):null};
if(!isMainThread){const T={};let dead=0,popEnd=[],popMin=[],popMax=[],ratio=[],tax=[0,0,0,0],ageD=[],ends={},price=[],wealth=[],wars=[],hungry=[],coins=[],trust=[],ms=0,jobs={},kidsDead=0,kidsAll=0,ev=0,friends=[],men=[],evy=[],kinglen=[];
for(let s=1+workerData.k;s<=workerData.n;s+=CPU){const t=Date.now();const w=Sim.make(s*7919);for(let i=0;i<workerData.yrs*52;i++){Sim.step(w);const k=w.week%52;if(k===27)ratio.push(w.v.last||0);if(k===30)tax[w.crown.tax]++;if(k===40){coins.push(w.crown.coins);trust.push(w.v.trust);men.push(w.crown.men);for(const h of Sim.homes())wealth.push(h.coins);}}
ms+=Date.now()-t;const pops=w.years.map(y=>y.pop);popEnd.push(pops.at(-1));popMin.push(Math.min(...pops));popMax.push(Math.max(...pops));if(w.events.some(e=>e.type==='empty'))dead++;
for(const e of w.events)T[e.type]=(T[e.type]||0)+1;ev+=w.events.length;evy.push(w.events.filter(e=>e.big>=3).length/workerData.yrs);for(const y of w.years){price.push(y.price);hungry.push(y.hungry)}wars.push(w.events.filter(e=>e.type==='war').length);
for(const p of w.people.values()){if(p.end&&p.end.how!=='king'&&!p.end.away){ageD.push((p.died-p.born)/52);ends[p.end.how]=(ends[p.end.how]||0)+1;}if(p.born>0&&p.mother){kidsAll++;if(p.died&&(p.died-p.born)/52<15)kidsDead++;}}
for(const r of w.crown.past)kinglen.push((r.to-r.from)/52);
for(const j of [...w.people.values()].filter(p=>p.died===null&&p.at==='here'))jobs[j.job]=(jobs[j.job]||0)+1/workerData.n;}
parentPort.postMessage({T,dead,popEnd,popMin,popMax,ratio,tax,ageD,ends,price,wealth,wars,hungry,coins,trust,ms,jobs,kidsDead,kidsAll,ev,men,evy,kinglen});}else{const R=[];let left=CPU;for(let k=0;k<CPU;k++)new Worker(__filename,{workerData:{k,n,yrs}}).on('message',r=>{R.push(r);if(!--left)show(R)});}
function show(R){const M=(a,b)=>Array.isArray(a)?(a.length===4&&b.length===4&&a===R[0].tax?a.map((x,i)=>x+b[i]):a.concat(b)):typeof a==='number'?a+b:Object.fromEntries([...new Set([...Object.keys(a),...Object.keys(b)])].map(k=>[k,(a[k]||0)+(b[k]||0)]));let o=R[0];for(const r of R.slice(1)){const t=o.tax.map((x,i)=>x+r.tax[i]);const z={};for(const k in o)z[k]=k==='tax'?t:M(o[k],r[k]);o=z;}
const {T,dead,popEnd,popMin,popMax,ratio,tax,ageD,ends,price,wealth,wars,hungry,coins,trust,ms,jobs,kidsDead,kidsAll,ev,men,evy,kinglen}=o;
const D=ageD.length;console.log('worlds',n,'years',yrs,'ms per world-year',(ms/n/yrs).toFixed(2));
console.log('emptied',dead,'| pop end',q(popEnd,.1),q(popEnd,.5),q(popEnd,.9),'| min',q(popMin,0),q(popMin,.5),'| max',q(popMax,.5),q(popMax,1));
console.log('harvest ratio',[.05,.1,.25,.5,.75,.9].map(p=>q(ratio,p)).join(' '),'| price peak of year',[.25,.5,.75,.9,.97].map(p=>q(price,p)).join(' '));
console.log('hungry people peak',[.5,.75,.9,.97].map(p=>q(hungry,p)).join(' '),'| tax levels',tax.map(x=>(x/n/yrs*100).toFixed(0)+'%').join(' '));
console.log('king coins',[.05,.25,.5,.75,.95].map(p=>q(coins,p)).join(' '),'| men',[.1,.5,.9].map(p=>q(men,p)).join(' '),'| trust',[.05,.25,.5,.75,.95].map(p=>q(trust,p)).join(' '),'| reign',q(kinglen,.5));
console.log('house coins',[.05,.25,.5,.75,.95].map(p=>q(wealth,p)).join(' '),'| wars per world',q(wars,.1),q(wars,.5),q(wars,.9),'| big events a year',q(evy,.5));
console.log('child deaths',(kidsDead/kidsAll*100).toFixed(1)+'%','| age at death',[.1,.25,.5,.75,.9].map(p=>q(ageD,p)).join(' '));
console.log('deaths by',Object.entries(ends).sort((a,b)=>b[1]-a[1]).map(([k,v])=>k+' '+(v/D*100).toFixed(1)+'%').join(', '));
console.log('events per 100 y:',Object.entries(T).sort((a,b)=>b[1]-a[1]).map(([k,v])=>k+' '+(v/n/yrs*100).toFixed(1)).join(', '));
console.log('jobs at end',Object.entries(jobs).map(([k,v])=>k+' '+v.toFixed(1)).join(', '));
}
