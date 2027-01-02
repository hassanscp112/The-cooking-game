// What people say, what they carry with them, and what one can see coming. Made from the numbers of the rules, by rules.
'use strict';
const Words = (() => {
const M = typeof Sim !== 'undefined' ? Sim : require('./sim.js');
const P = M.person, here = M.here, age = M.age, n1 = M.n1, N = M.N, he = M.he, his = M.his, him = M.him;
const yr = w => Math.floor(w / 52) + 1;
const cap = t => t[0].toUpperCase() + t.slice(1);
const kin = (p, id) => { const q = P(id); if (!q) return 'somebody'; if (p.mother === id) return 'my mother'; if (p.father === id) return 'my father'; if (p.spouse === id || p.widow === id) return q.sex === 'm' ? 'my husband' : 'my wife'; if (p.kids.includes(id)) return q.sex === 'm' ? 'my son' : 'my daughter'; if (p.mother && q.mother === p.mother) return q.sex === 'm' ? 'my brother' : 'my sister'; const m = P(p.mother), f = P(p.father); if ((m && (m.mother === id || m.father === id)) || (f && (f.mother === id || f.father === id))) return q.sex === 'm' ? 'my grandfather' : 'my grandmother'; return null; };
const one = (p, k, arr) => arr[Math.floor(M.once('talk' + k, p.id, Math.floor(wk_() / 13)) * arr.length)];
let S = null; const wk_ = () => S.week;

// ---- a memory, as a line in the list on somebody's page
function memory(s, p, m) {
  S = s; const q = typeof m.who === 'number' && m.who ? P(m.who) : null, k = m.k, nm = q ? n1(q) : '', y = `year ${m.y}`;
  if (m.told) { const t = P(m.told), who = t ? n1(t) : 'somebody', r = kin(p, m.told), rel = r ? r.replace('my ', '') : ''; const of = rel && rel !== 'somebody' ? `${M.his(p)[0].toUpperCase() + M.his(p).slice(1)} ${rel} ${who}` : who;
    return { fed: `${of} told ${him(p)} about a cook who came with a cart.`, fedall: `${of} told ${him(p)} about the winter when a cook fed everybody.`, tasted: `${of} told ${him(p)} how the cook brought a lost dish back.`, helped: `${of} told ${him(p)} that ${nm} once brought grain.`, refused: `${of} told ${him(p)} that ${nm} shut the door on them.`, grain: `${of} told ${him(p)} about the king's grain carts.`, punished: `${of} told ${him(p)} what the king's men did here.`, wardead: `${of} never forgave the king for the war, and said so at supper.`, tookin: `${of} told ${him(p)} who took ${rel === 'mother' || rel === 'grandmother' ? 'her' : 'them'} in: ${nm}.`, raid: `${of} told ${him(p)} about the night the soldiers came.`, levy: `${of} told ${him(p)} about the list the king's men read from.` }[k] || (m.v > 0 ? `${of} spoke well of ${nm || (m.who === 'you' ? 'you' : 'the king')}.` : `${of} spoke badly of ${nm || 'the king'}.`); }
  return { fed: `You cooked for ${him(p)}${m.n > 1 ? `, ${M.num(m.n)} times, last in ${y}` : ` in ${y}`}.`, fedall: `You fed the whole village in ${y}.`, tasted: `You cooked the dish of ${his(p)} childhood in ${y}.`, asked: `You asked how ${his(p)} family's dish is made, in ${y}.`, table: `You put ${him(p)} at one table with somebody, in ${y}.`,
    helped: `${nm} brought grain when there was none, ${y}.`, refused: `${nm} would not give a handful of grain, ${y}.`, spared: `${nm} saw ${him(p)} steal and kept quiet, ${y}.`, rival: `${nm} was faster, ${y}.`, wood: `${nm} carried firewood every evening, ${y}.`, healed: `${nm} sat there four nights, ${y}.`, tookin: `${nm} took ${him(p)} in, ${y}.`, forbidden: `${nm} would not allow the wedding, ${y}.`,
    wrong_debt: `${nm} never gave back what was borrowed, ${y}.`, shamed_debt: `${nm} asked for the grain in front of everybody, ${y}.`, wrong_will: `${nm} took the whole house, ${y}.`, shamed_will: `${nm} made a scene about the house, ${y}.`, wrong_row: `The quarrel with ${nm}, ${y}.`, shamed_row: `The quarrel with ${nm}, ${y}.`, wrong_theft: `${nm} stole grain, ${y}.`, shamed_theft: `${nm} shouted it down the whole street, ${y}.`,
    lost: `${nm} died, ${y}.`, tax: `What the king's men took, ${y}.`, stood: `${nm} stood in the road for everybody, ${y}.`, punished: `What the king's men did, ${y}.`, relented: `The king let them keep the grain, ${y}.`, grain: `The king sent grain, ${y}.`, silent: `The king did not help, ${y}.`, wardead: `The war took somebody from ${him(p)}, ${y}.`, levy: `The list the king's men read from, ${y}.`, raid: `The night the soldiers came, ${y}.`, soldier: `The war, ${y}.`, saw: `The king rode through, ${y}.`, burned: `The house burned down, ${y}.` }[k] || '';
}

// ---- what somebody would say to you now. The most pressing thing first.
function talk(s, p) {
  S = s; M.use(s); const out = [], v = s.v, h = M.hh(p.hh), a = age(p), c = s.crown, add = (w, t) => t && out.push([w, t]), kid = a < 12;
  if (!here(p)) return [];
  if (a < 3) return ['(says something about the spoon, possibly)'];
  const you = p.mem.filter(m => m.who === 'you').sort((x, y) => Math.abs(y.v) - Math.abs(x.v))[0];
  if (you) {
    const r = you.told ? kin(p, you.told) || 'Somebody' : '';
    add(96 + Math.abs(you.v) * 6, you.told ? ({ fed: `"${cap(r)} talked about you. The cook with the cart. I thought you would be taller."`, fedall: `"${cap(r)} told me there was a winter when nobody had anything, and a stranger cooked for all of them. That was you?"`, tasted: `"${cap(r)} said you brought our dish back. At home we say your name before we eat it. We don't actually know your name."` }[you.k] || `"${cap(r)} spoke well of you."`)
      : ({ fed: you.v > .75 ? one(p, 'f1', ['"I know you. I had not eaten for two days, and you did not ask anything. You just put the bowl down."', '"You are the cook. I still have the spoon. I was going to give it back."', '"The day you fed me I had decided to give up. I did not tell you. I am telling you now."']) : one(p, 'f2', ['"You are the one with the cart. What was in that soup? Don\'t tell me. Tell me."', '"Ah, the cook. I have tried to make it at home. The dog left the room."', '"I walk a bit slower when I pass your cart. Just so you know."']),
        fedall: one(p, 'f3', [`"The ${M.season(s.events[you.ev].w)} you fed us all. One long table. I have never liked my neighbours so much."`, '"You fed everybody. Even the ones I would not have."', '"Some of us are only here because of that pot. I count them sometimes."']), tasted: '"That was my mother\'s. How did you... no. Just let me eat."', asked: '"Did you make it? With the burnt edge? The burnt edge is the point."', table: '"You and your two spoons. Fine. It worked, a little."' }[you.k]));
  }
  if (p.sick) add(95, one(p, 's', ['"Don\'t come too near. It is in the chest."', '"I am only lying down. People lie down."', '"Is there soup? Just the smell would do."']));
  if (p.hunger > .4) add(94, kid ? '"Mother says she isn\'t hungry. She says it every evening."' : one(p, 'h', ['"We boil the same bones for the third time. The third time it is mostly hope."', '"The little one gets my share. Don\'t tell."', '"I dreamed of bread. Only bread. It did nothing, it just lay there."']));
  else if (p.hunger > .2) add(70, kid ? '"We eat once a day now. I am good at waiting."' : one(p, 'h2', ['"We manage." (looks at the pot)', '"Twice a day was nice. Once a day is also a number."']));
  if (p.grief > .45 && p.why.grief !== undefined) { const e = s.events[p.why.grief]; if (e) { const d = e.type === 'death' && P(e.who[0]); add(90, d ? one(p, 'g', [`"I still put out a bowl for ${n1(d)}. Then I eat that one too."`, `"People say it gets better. ${n1(d)} would have laughed at that."`, `"It is very quiet without ${n1(d)}. Even the door sounds different."`]) : e.type === 'heart' ? '"I am fine. I am chopping wood because I like wood."' : e.type === 'levy' ? '"There is no letter. There is never a letter."' : e.type === 'fire' ? '"One spark. We had the roof done in spring."' : e.type === 'apart' ? '"They would rather be right than have us happy."' : null); } }
  if (p.love && P(p.love)) add(66, one(p, 'l', [`"Have you seen ${n1(P(p.love))}? No reason."`, `"What would you cook for somebody who does not like onions? It is for a friend. The friend is ${n1(P(p.love))}."`]));
  if (p.due) add(64, '"Two bowls, please. One is not for me."');
  const away = p.kids.map(P).find(q => q && q.at === 'war' && q.died === null) || (p.spouse && P(p.spouse) && P(p.spouse).at === 'war' ? P(p.spouse) : null);
  if (away) add(88, `"${n1(away)} is with the king's men. If you meet soldiers on the road, look at their boots. ${cap(he(away))} has one brown lace."`);
  if (c.war && c.war.front < -22) add(80, one(p, 'w', ['"You see the smoke? Yesterday it was two. Today it is three."', '"We have buried the good pot. And the spoons. We kept one spoon."']));
  const bad = p.mem.filter(m => typeof m.who === 'number' && m.who && !m.told && m.v < -.3 && P(m.who) && here(P(m.who))).sort((x, y) => x.v - y.v)[0];
  if (bad && !kid) { const q = n1(P(bad.who)); add(60 - bad.v * 12, { refused: `"Ask ${q} how much grain there was that winter. I saw it. I saw it through the door."`, wrong_debt: `"${q} owes me nothing any more. I have stopped counting. Ask me the number and I will tell you, but I have stopped."`, shamed_debt: `"${q} could have asked quietly."`, wrong_will: `"Nice house ${q} has. Nice chair I have."`, wrong_row: `"${q} and I do not talk. It is restful."`, shamed_row: `"I don't speak to ${q}. Tell ${him(P(bad.who))} that."`, wrong_theft: `"I lock the barn now. Because of ${q}. I never had a lock before."`, shamed_theft: `"One sack. They will put it on my grave: one sack."`, forbidden: `"${q} says it was for the best. Whose?"`, rival: `"${q}? Faster. That is all. Faster."` }[bad.k]); }
  const good = p.mem.filter(m => typeof m.who === 'number' && m.who && m.v > .5 && P(m.who) && here(P(m.who))).sort((x, y) => y.v - x.v)[0];
  if (good) { const q = n1(P(good.who)); add(50, { helped: `"If ${q} ever needs a hand, I have two."`, wood: `"${q} brought wood every evening and never came in. I kept the tea warm anyway."`, healed: `"${q} sat with me four nights. ${cap(he(P(good.who)))} snores, by the way."`, tookin: `"${q} took me in. ${cap(he(P(good.who)))} never made a speech about it. There was simply one more bowl."`, spared: `"${q} knows something about me and has never said it. I think about that every day."`, stood: `"${q} stood in the road for all of us. I was behind ${him(P(good.who))}. Quite far behind."` }[good.k]); }
  if (!kid) {
    const km = p.mem.filter(m => m.who === 'king').sort((x, y) => Math.abs(y.v) - Math.abs(x.v))[0];
    if (km && Math.abs(km.v) > .25) add(46 + Math.abs(km.v) * 20, { tax: one(p, 't', ['"A third. They took a third, and the one with the list said thank you."', '"The king has never seen my barn, and he knows exactly what is in it."']), punished: '"They took the grain and they took our elder. I know now what a king is for."', wardead: '"The king won the meadow, they say. I have not seen the meadow."', levy: '"They read names from a list. It is a good list, somebody wrote it very neatly."', silent: '"We wrote to the king. Perhaps he cannot read."', grain: '"Say what you like about the king. The carts came."', relented: '"The king gave in! Nobody here says it loud, in case he hears it."', saw: '"The king ate here. Two bowls. I washed the bowl myself."', soldier: '"It was loud. Then it was not. What is there to eat?"' }[km.k]);
    if (v.price > 1.75) add(62, one(p, 'p', [`"${M.loaf()} coins for a loaf! For that I want it to sing."`, `"Bread is ${M.loaf()} coins. I eat slower now. It doesn't help."`, `"${M.loaf()} coins. I have asked the loaf what it thinks it is."`]));
    if (s.sky.said.d1 && M.wk() > 12 && M.wk() < 27 && s.sky.rain < -.38) add(58, one(p, 'd', ['"Look at the barley. Go on. It looks back at you."', '"Every evening a cloud comes, has a look, and leaves."']));
    if (s.sky.said.c1 && M.wk() > 40) add(44, one(p, 'c', ['"Come in or stay out, but shut the door."', '"Even the smoke is cold today."']));
    const dd = p.dish && M.dish(p.dish); if (dd && a > 64 && M.knows(p.dish).length === 1) add(57, `"I am the last one who makes ${dd.name}. The young ones say they will learn it. Next year, they say."`);
    const j = { farmer: ['"The field is fine. I am not. We take turns."', '"You cook it, I grow it. Nobody thanks the turnip."'], miller: ['"The stone never stops, so neither do I. I hear it in my sleep. I hear it now."', '"Everybody says the miller cheats. I weigh with my own thumbs. That came out wrong."'], baker: ['"The oven wakes me. Not the other way round."', '"The first loaf is for the oven, the second for me. Then the village."'], smith: ['"Bring me a pot with a hole and I will give you a pot with a story."', '"Iron is honest. It only bends when it is warm. Like people."'], carpenter: ['"Every house wants to fall down. I talk them out of it."', '"Measure twice. Then ask somebody taller."'], healer: ['"Half of it is willow bark. The other half is sitting there."', '"Soup works too. I don\'t tell them that."'], shepherd: ['"Forty sheep, and not one good conversation."', '"They follow me. I have no idea where I am going."'], carter: ['"There are two hundred and six holes between here and the town. I know them by name."', '"In town they put sugar on things. Strange people."'], tea: ['"Sit. It is not ready. That is the best part of tea."', '"I know everything about everybody. Milk?"'], weaver: ['"Every mistake in a cloth is a day when somebody came to talk."'], fisher: ['"The big one knows me by now."', '"The river gives. It thinks about it first."'], bees: ['"They don\'t sting me. They sting near me."'], butcher: ['"Lamb today. Don\'t look for the sheep, count them instead."'], cook: ['"You started this, you know. I cook for anybody who comes. I don\'t ask. You did not ask either."'], labourer: ['"Other people\'s fields. Same sky, though."'], helper: ['"I am learning. So far I am learning to carry."', '"I do everything that has no name."'] }[p.job];
    if (j) add(30, one(p, 'j', j));
  } else add(40, one(p, 'k', ['"Do you have bones? For the dog. We don\'t have a dog. Yet."', '"I can carry six eggs. I could carry seven this morning."', '"Is it true that there is a city with no cows?"', '"I am going to be as tall as the oven."', '"Smell my hand. Guess."']));
  if (p.mood > .72) add(36, '"A good year. I said it quietly, don\'t worry."');
  return out.sort((x, y) => y[0] - x[0]).slice(0, 3).map(x => x[1]);
}

// ---- the line that the face makes
function face(s, p) {
  const e = p.why.grief !== undefined ? s.events[p.why.grief] : null; if (p.died !== null) return 'gone'; if (p.sick) return 'ill'; if (p.hunger > .4) return 'hungry'; if (p.grief > .35) return 'sad'; if (p.king < -.55 && p.t.temper > .5) return 'angry'; if (p.hunger > .18 || (s.v.price > 2 && age(p) > 15)) return 'worried'; if (p.love) return 'love'; if (p.mood > .64) return 'happy'; return 'calm';
}
const FEELS = { gone: '', ill: 'is ill', hungry: 'is hungry', sad: 'is grieving', angry: 'is angry with the king', worried: 'is worried', love: 'is in love', happy: 'is doing well', calm: 'is all right' };
const TRAITS = [['kind', 'hard', 'kind'], ['brave', 'careful', 'brave'], ['work', 'takes it slowly', 'never sits down'], ['greed', 'gives things away', 'counts everything'], ['temper', 'patient', 'quick to shout'], ['roam', 'a homebody', 'looks down the road a lot']];
const nature = p => TRAITS.map(([k, lo, hi]) => [Math.abs(p.t[k] - .5), p.t[k] > .5 ? hi : lo]).sort((a, b) => b[0] - a[0]).slice(0, 2).map(x => x[1]);

// ---- what one can see coming. Nothing bad falls out of the sky.
function signs(s) {
  S = s; M.use(s); const v = s.v, c = s.crown, out = [], w = M.wk(), folk = s.alive.map(P).filter(here), add = (n, t) => out.push([n, t]); if (!folk.length) return [];
  const th = M.toHarvest(), wks = Math.round(v.weeks || 0);
  if (wks < th - 2 && w !== 26) add(wks < th * .6 ? 3 : 2, `Grain for ${wks} weeks. The harvest is in ${th}.`);
  if (v.price > 1.75) add(v.price > 2.8 ? 3 : 2, `A loaf costs ${M.loaf()} coins. Usually it is two.`);
  if (s.sky.rain < -.38 && w >= 13 && w < 26) add(s.sky.rain < -.55 ? 3 : 2, 'It does not rain. The harvest will be small.');
  if (s.sky.rain > .42 && w >= 17 && w < 24) add(2, 'The river is high.');
  if (c.war) add(c.war.front < -22 ? 3 : 2, c.war.front < -45 ? 'War. The soldiers are one day away.' : c.war.front < -22 ? 'War, and smoke behind the hills.' : 'War, still far away.'); else if (c.grudge > .5) add(1, 'The two kings are not on good terms.');
  if (c.tax >= 2 && w > 15 && w < 30) add(2, `The king wants ${c.tax === 3 ? 'a third of the harvest' : 'a quarter of the harvest'} this autumn.`);
  if (v.trust < -.3) add(2, 'People speak badly of the king, and not quietly.');
  if (v.ill === 'spots') add(3, 'The spotted fever is here.'); else if (v.ill) add(1, v.ill === 'cough' ? 'People are coughing.' : 'People have bad bellies.');
  if (!v.bridge) add(2, 'There is no bridge. Nothing comes, nothing goes.');
  for (const j of M.MUST) { const p = s.workers && s.workers[j]; if (p && here(p) && age(p) > 62) { const n = folk.some(q => q !== p && age(q) > 9 && (q.skill[j] || 0) > .14 && !M.CRAFTS.includes(q.job)); if (!n) add(1, `${N(p)}, the ${M.TRADES[j].word}, is ${Math.floor(age(p))}, and nobody is learning it.`); } }
  for (const d of s.dishes.values()) { if (d.lost !== null) continue; const k = M.knows(d.id); if (k.length === 1 && here(k[0]) && age(k[0]) > 66) add(1, `Only ${N(k[0])}, ${Math.floor(age(k[0]))}, can still make the ${d.fam} family's ${d.name}.`); }
  for (const b of s.buildings) if (b.state === 'building' && b.waited > 6) add(1, `The ${b.fam ? b.fam + ' house' : M.BWORD[b.type]} waits for ${b.wait === 'hands' ? 'somebody to help' : b.wait}.`);
  return out.sort((a, b) => b[0] - a[0]).slice(0, 7).map(([level, text]) => ({ level, text }));
}

// ---- two worlds side by side: a = with your deed, b = without it
function compare(a, b) {
  const A = [], ida = new Set(a.people.keys()), gone = (s, p) => p.died !== null, out = { alive: [], dead: [], born: [], never: [], other: [] };
  for (const [id, p] of a.people) { const q = b.people.get(id); if (p.at === 'castle') continue; if (!q) { if (p.mother && p.died === null) out.born.push(p); continue; } const gp = p.died !== null, gq = q.died !== null; if (!gp && gq) out.alive.push([p, q]); else if (gp && !gq) out.dead.push([p, q]); }
  for (const [id, q] of b.people) if (!a.people.has(id) && q.mother && q.died === null && q.at !== 'castle') out.never.push(q);
  return out;
}
return { talk, memory, face, FEELS, nature, signs, compare, kin };
})();
if (typeof module !== 'undefined') module.exports = Words;
