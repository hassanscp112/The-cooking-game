// What 20,000 people cost: 400 villages like this one, each with its own history, on one thread.
const M=require('../sim.js');const n=+process.argv[2]||400,warm=+process.argv[3]||20;
const V=[];let t=Date.now();for(let i=0;i<n;i++){const s=M.make(1000+i*7919);M.run?0:0;for(let k=0;k<warm*52;k++)M.step(s);V.push(s);}
const folk=()=>V.reduce((a,s)=>a+s.alive.length,0);const p=folk();console.log('people',p,'made in',((Date.now()-t)/1000).toFixed(1),'s');
t=process.hrtime.bigint();let worst=0;for(let k=0;k<52;k++){const a=process.hrtime.bigint();for(const s of V)M.step(s);worst=Math.max(worst,Number(process.hrtime.bigint()-a)/1e6);}
const ms=Number(process.hrtime.bigint()-t)/1e6/52;console.log('one week of everybody:',ms.toFixed(1),'ms, worst',worst.toFixed(1),'ms');
if(global.gc){gc();console.log('memory',(process.memoryUsage().heapUsed/1e6).toFixed(0),'MB,',(process.memoryUsage().heapUsed/p/1000).toFixed(1),'KB a person, with all history and the dead');}
const q=V[0];let b=0,c=0;for(const s of V)for(const id of s.alive){const x=s.people.get(id);b+=JSON.stringify({...x,rel:[...(x.rel||[])]}).length;c++;}console.log('as plain text a living person is',(b/c).toFixed(0),'bytes');
