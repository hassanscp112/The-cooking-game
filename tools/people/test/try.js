const Sim=require('../sim.js');const seed=+process.argv[2]||1,yrs=+process.argv[3]||100,min=+process.argv[4]||3;
const t=Date.now();const s=Sim.make(seed);Sim.run(s,yrs*52);const ms=Date.now()-t;
const txt=x=>x.replace(/\[\[\d+\|([^\]]+)\]\]/g,'$1');
for(const e of s.events)if(e.big>=min)console.log(`Y${Math.floor(e.w/52)+1} ${Sim.season(e.w).slice(0,3)} [${e.type}${e.because.length?' <- '+e.because.map(b=>s.events[b].type).join(','):''}] ${txt(e.text)}`);
console.log('pop',s.years.map(y=>y.pop).join(' '));console.log(ms+' ms',s.events.length+' events',JSON.stringify(s.count));
