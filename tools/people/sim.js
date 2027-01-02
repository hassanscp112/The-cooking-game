// The rules of one village and its king. No picture, no screen: it runs in a browser, in Node, and can be moved to Godot.
//
// Three ideas carry everything:
// 1. Every roll of chance is a number worked out from (seed, what, who, when). So the same seed and the same
//    deeds always give the same world. Saving a world = its seed + what the player did. Two worlds that differ
//    in one deed differ only in what that deed caused.
// 2. Every event knows which earlier events caused it. That chain is what the diary shows.
// 3. One step is one week. Where somebody stands at ten in the morning is worked out by the picture when it is looked at.
'use strict';
const Sim = (() => {
const LAND = typeof Land !== 'undefined' ? Land : require('./land.js');
const YEAR = 52, HARVEST = 26, TAXES = 30, FAIR = 34;
let S = null;                                                     // the world being worked on

// ---------------------------------------------------------------- chance
const STR = new Map();
const code = s => { let h = STR.get(s); if (h === undefined) { h = 2166136261; for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619); h |= 0; STR.set(s, h); } return h; };
const mix = h => { h = Math.imul(h ^ (h >>> 16), 0x85ebca6b); h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35); return h ^ (h >>> 16); };
const hash = (k, a, b, t) => mix(mix(mix(mix(S.seed ^ code(k)) + 0x9e37 ^ a) + 0x79b9 ^ b) + 0x7f4a ^ t) >>> 0;
const roll = (k, a = 0, b = 0) => hash(k, a, b, S.week) / 4294967296;        // new every week
const yroll = (k, a = 0, b = 0) => hash(k, a, b, -1 - year()) / 4294967296;  // new every year
const once = (k, a = 0, b = 0) => hash(k, a, b, 0x5bd1) / 4294967296;        // never changes
const pick = (k, arr, a = 0) => arr[Math.floor(roll(k, a, 7) * arr.length)];
const say = (k, arr) => {                                            // words take turns: no line comes back before the others were used
  const n = S.said[k] = (S.said[k] || 0) + 1, L = arr.length, i = (n - 1) % L, c = Math.floor((n - 1) / L);
  return arr.map((t, j) => [hash('say', code(k), c * 64 + j, 1), t]).sort((a, b) => a[0] - b[0])[i][1];
};
const clamp = (v, a = 0, b = 1) => v < a ? a : v > b ? b : v;
const year = () => Math.floor(S.week / YEAR) + 1;
const wk = () => S.week % YEAR;
const season = w => ['spring', 'summer', 'autumn', 'winter'][Math.floor((((w % YEAR) + YEAR) % YEAR) / 13)];
const toHarvest = () => ((HARVEST - wk() + YEAR) % YEAR) || YEAR;

// ---------------------------------------------------------------- names (placeholders; the real ones are Hassan's)
const MEN = 'Aro Bram Cal Dov Edo Fenn Gil Hod Ivo Jarn Kell Lorn Mako Nim Orin Pell Quin Rusk Sten Tam Ulf Varo Wim Yan Arlo Bento Corin Dario Falk Garo Hale Isko Joss Karo Lino Milo Nuri Otto Pavo Remo Silo Timo Vito Yoren Zoran Bas Tobin Evo Rafe Kuno'.split(' ');
const WOMEN = 'Ada Bela Cira Dara Edda Fila Gerda Hala Ines Juna Kaya Lena Mira Nela Ona Petra Runa Suri Tilda Una Vera Wilma Yara Zita Alma Brisa Clea Dina Elin Fara Greta Hedda Ilsa Jora Kira Lila Mina Nora Orla Pia Rena Sana Tova Willa Ysa Zora Maren Selda Tamsin Odile'.split(' ');
const FAMS = 'Reed Hill Brook Ash Stone Moss Thorn Marsh Wren Hazel Birch Clay Fern Flint Frost Gale Heath Oat Quill Rook Sedge Vale Weir Yarrow Barley Burr Cobb Loam Tallow Dell'.split(' ');
const QUIRKS = [
  'talks to the hens as if they owed something', 'counts the planks of the bridge every time', 'keeps a pebble from every sad day', 'never sits with the back to a door',
  'smells the bread before paying, twice', 'sleeps with the hood on, even in summer', 'says good night to the river', 'is sure the well is getting deeper',
  'eats the crust first and looks proud', 'wears two different shoes and calls them a pair', 'hides one turnip in every pocket', 'whispers to dough so it rises',
  'has never once admitted to being cold', 'remembers the weather of every wedding', 'picks up sticks and cannot put them down again', 'names every spoon',
  'laughs a little too late at everything', 'wipes the door handle after guests', 'walks around puddles the long way', 'waves at carts that are empty',
  'salts food without tasting it', 'keeps the smallest onion as a pet', 'yawns when somebody lies', 'always carries a lid, never the pot',
  'knocks on trees before leaning on them', 'folds cloth when worried', 'has an opinion on gravel', 'stirs only to the left',
  'saves the last spoon for somebody who is not there', 'thinks the moon follows the baker', 'can tell who walked by from the mud', 'apologises to vegetables before cutting them',
  'knows a shorter way to everywhere, and it is longer', 'keeps a list of borrowed buckets', 'hums through the nose when counting', 'will not step on shadows at noon',
  'eats standing, in case', 'polishes one button and ignores the rest', 'collects bent nails', 'sneezes three times at honey',
];

// Every family line has one dish of its own. It lives in people, not in a list: when the last one who can make it dies, it is gone.
const DISHES = ['sour lentil soup with mint', 'onion soup with burnt bread on top', 'lamb stewed with quinces', 'barley with walnuts', 'chickpeas with lemon and cumin', 'river fish in dill broth', 'mushroom dumplings', 'pumpkin soup with one hot pepper',
  'cabbage leaves stuffed with rice', 'noodle soup with too much garlic', 'bean stew that stands by itself', 'milk rice with honey', 'flatbread with green onions', 'sour plum soup', 'chicken with dried apricots', 'yoghurt soup with barley', 'smoked eggplant with sesame', 'duck in cherry broth',
  'carrots in butter and thyme', 'goat with figs', 'nettle soup', 'egg soup with sorrel', 'leek pie', 'beet broth, very red', 'pulled noodles with lamb fat', 'wheat porridge with marrow', 'spinach with pomegranate', 'sheep cheese baked in vine leaves', 'turnips in sour milk', 'pea soup with mutton bones',
  'rice with broken noodles', 'dumplings in garlic yoghurt', 'quince and carrot stew', 'bread soup', 'pears cooked in tea', 'fried dough with sesame'];
function newDish(p) { const d = { id: p.id, name: '', fam: p.fam, lost: null, ev: null }, used = new Set([...S.dishes.values()].map(x => x.name)); let i = Math.floor(once('dish', p.id) * DISHES.length), n = 0; while (used.has(DISHES[i]) && n++ < DISHES.length) i = (i + 7) % DISHES.length; d.name = DISHES[i]; S.dishes.set(d.id, d); p.dish = d.id; return d; }
const dish = id => S.dishes.get(id);
const knows = id => S.alive.map(P).filter(p => p.dish === id);
function dishGone(p, e) {
  const d = dish(p.dish); if (!d || d.lost !== null || knows(d.id).length) return;
  d.lost = ev('dishlost', S.book.includes(d.id) ? `${n1(p)} was the last in the ${d.fam} line who made the ${d.name}. Only you know it now.` : say('dl', [`Nobody can make the ${d.fam} family's ${d.name} any more. ${n1(p)} was the last, and always said: "A bit of this."`, `With ${n1(p)} went the ${d.name}. Everybody remembers how it tasted. Nobody asked how it was made.`, `They tried to cook ${n1(p)}'s ${d.name}, from memory. It was soup, but it was not that.`]), { who: [p], big: 2, because: [e] });
}

// ---------------------------------------------------------------- trades
// wage: coins a week from outside the village when the road is open. share: part of what the village spends.
const TRADES = {
  farmer:    { word: 'farmer', verb: 'works the fields' },
  labourer:  { word: 'field hand', verb: 'works on other people\'s fields' },
  miller:    { word: 'miller', verb: 'runs the mill', need: 14, share: .2, out: 0, at: 'mill', gone: 'The mill wheel stands still. Everybody grinds by hand now.' },
  baker:     { word: 'baker', verb: 'bakes for the village', need: 14, share: .2, out: 0, at: 'oven', gone: 'The oven is cold. There is nobody left who bakes.' },
  smith:     { word: 'smith', verb: 'works the forge', need: 16, share: .15, out: 3, at: 'forge', gone: 'The forge is cold. Broken ploughs stay broken.' },
  carpenter: { word: 'carpenter', verb: 'builds and mends', need: 16, share: .1, out: 2, at: 'workshop', gone: 'There is no carpenter any more. Roofs wait.' },
  healer:    { word: 'healer', verb: 'looks after the sick', need: 16, share: .08, out: 1, at: 'home', gone: 'There is no healer any more. People hope instead.' },
  shepherd:  { word: 'shepherd', verb: 'keeps the sheep', need: 12, share: .05, out: 6, at: 'hill', gone: 'Nobody keeps the sheep. They stand about and wonder.' },
  carter:    { word: 'carter', verb: 'drives the cart to town', need: 14, share: .05, out: 6, at: 'road', gone: 'Nobody drives to town any more. Salt and iron run low.' },
  tea:       { word: 'tea keeper', verb: 'keeps the tea house', need: 24, share: .1, out: 1, at: 'teahouse', gone: 'The tea house is shut. People stand outside it anyway.' },
  weaver:    { word: 'weaver', verb: 'weaves cloth', need: 20, share: .05, out: 6, at: 'home', gone: null },
  fisher:    { word: 'fisher', verb: 'fishes the river', need: 24, share: .02, out: 2, at: 'river', gone: null },
  bees:      { word: 'beekeeper', verb: 'keeps the bees', need: 28, share: .02, out: 5, at: 'hives', gone: null },
  butcher:   { word: 'butcher', verb: 'cuts meat', need: 34, share: .08, out: 1, at: 'home', gone: null },
  cook:      { word: 'cook', verb: 'cooks for anybody who comes', need: 999, share: .12, out: 2, at: 'kitchen', gone: null },
  helper:    { word: 'helper', verb: 'helps at home' },
};
const CRAFTS = Object.keys(TRADES).filter(k => TRADES[k].share);
const MUST = ['miller', 'baker', 'smith', 'carpenter', 'healer', 'shepherd', 'carter', 'tea'];

// ---------------------------------------------------------------- people
const P = id => S.people.get(id);
const age = p => ((p.died ?? S.week) - p.born) / YEAR;
const N = p => `[[${p.id}|${p.name} ${p.fam}]]`;                    // a name the page can turn into a link
const n1 = p => `[[${p.id}|${p.name}]]`;
const he = p => p.sex === 'm' ? 'he' : 'she', his = p => p.sex === 'm' ? 'his' : 'her', him = p => p.sex === 'm' ? 'him' : 'her';
const He = p => p.sex === 'm' ? 'He' : 'She';
const here = p => p.at === 'here' && p.died === null;
const list = a => a.length < 2 ? (a[0] || '') : a.slice(0, -1).join(', ') + ' and ' + a[a.length - 1];
const NUM = 'no one two three four five six seven eight nine ten eleven twelve'.split(' ');
const num = n => NUM[n] || String(n);
const Num = n => { const w = num(n); return w[0].toUpperCase() + w.slice(1); };

function person(id, sex, born, o = {}) {
  while (S.people.has(id)) id++;
  const used = new Set(); for (const q of S.alive) used.add(P(q).name);
  const src = sex === 'm' ? MEN : WOMEN; let i = Math.floor(once('name', id) * src.length), n = 0;
  while (used.has(src[i]) && n++ < src.length) i = (i + 1) % src.length;
  const tr = k => clamp(.5 + (once('t' + k, id) + once('u' + k, id) - 1) * .62);
  const inherit = k => { const m = P(o.mother), f = P(o.father); return m && f ? clamp(tr(k) * .6 + (m.t[k] + f.t[k]) / 2 * .4) : tr(k); };
  const p = { id, name: src[i], sex, fam: o.fam || FAMS[Math.floor(once('fam', id) * FAMS.length)], born, died: null, end: null,
    mother: o.mother || 0, father: o.father || 0, spouse: 0, kids: [], hh: 0, at: o.at || 'here', job: null, skill: {},
    t: { kind: inherit('kind'), brave: inherit('brave'), work: inherit('work'), greed: inherit('greed'), temper: inherit('temper'), roam: inherit('roam') },
    quirk: Math.floor(once('quirk', id) * QUIRKS.length), health: 88, hunger: 0, sick: null, immune: {}, lame: false, mood: .6, grief: 0, tired: 0,
    king: 0, mem: [], rel: new Map(), fr: 0, love: 0, since: 0, life: [], why: {}, hope: 0 };
  S.people.set(id, p); S.alive.push(id);
  return p;
}
const spouse = p => p.spouse ? P(p.spouse) : null;
const kin = (a, b) => {                                              // closer than second cousins: no wedding
  const up = p => { const r = new Set([p.id]); for (const x of [p.mother, p.father]) if (x) { r.add(x); const q = P(x); if (q) { if (q.mother) r.add(q.mother); if (q.father) r.add(q.father); } } return r; };
  const A = up(a); for (const x of up(b)) if (A.has(x)) return true; return false;
};
const rel = (a, b) => a.rel.get(b.id) || 0;
function like(a, b, v) { if (a === b) return; const n = (a.rel.get(b.id) || 0) + v; a.rel.set(b.id, n < -100 ? -100 : n > 100 ? 100 : n); }

// What people carry with them. who: a person's id, 'you' (the cook), 'king', or 0.
function remember(p, k, who, v, ev, told = 0) {
  if (age(p) < 4 && !told) return;
  const old = p.mem.find(m => m.k === k && m.who === who && !m.told === !told);
  if (old) { old.v = clamp(old.v + v * .5, -1, 1); old.ev = ev ?? old.ev; old.y = year(); old.n = (old.n || 1) + 1; }
  else { p.mem.push({ k, who, v, y: year(), ev, told }); if (p.mem.length > 12) { let w = 0; p.mem.forEach((m, i) => { if (Math.abs(m.v) < Math.abs(p.mem[w].v)) w = i; }); p.mem.splice(w, 1); } }
  if (typeof who === 'number' && who && P(who)) like(p, P(who), v * 60);
  if (who === 'king') p.king = clamp(p.king + v * .5, -1, 1);
}

// ---------------------------------------------------------------- events: what, who, how big (1 small talk .. 5 a day nobody forgets), because of what
function ev(type, text, o = {}) {
  const id = S.events.length, because = [...new Set((o.because || []).filter(x => x !== null && x !== undefined && x >= 0))];
  const roots = new Set(o.root ? [id] : []); for (const b of because) for (const r of S.events[b].roots) roots.add(r);
  const who = (o.who || []).map(p => typeof p === 'number' ? p : p.id);
  S.events.push({ id, w: S.week, type, text, big: o.big || 1, who, because, led: [], roots: [...roots], at: o.at || null });
  for (const b of because) S.events[b].led.push(id);
  for (const q of who) { const p = P(q); if (p && !o.quiet) p.life.push(id); }
  return id;
}
const recent = (id, weeks) => id !== null && id !== undefined && S.week - S.events[id].w <= weeks ? id : null;

// ---------------------------------------------------------------- households
const HH = id => S.houses_.get(id);
const members = h => h._m || (h._m = h.m.map(P));                     // kept until somebody joins or leaves
const grown = h => members(h).filter(p => age(p) >= 14);
const head = h => { let b = null; for (const p of members(h)) if (age(p) >= 14 && (!b || (age(p) >= 21) - (age(b) >= 21) > 0 || ((age(b) >= 21) === (age(p) >= 21) && Math.abs(age(p) - 48) < Math.abs(age(b) - 48)))) b = p; return b || members(h)[0]; };
function household(id, fam) { const h = { id, fam, m: [], house: null, grain: 0, food: 0, coins: 0, sheep: 0, hens: 0, debt: null, eaten: 1, why: null, hungry: 0, tools: .8, asked: -99, saved: 0 }; S.houses_.set(id, h); return h; }
function join(p, h) { leaveHouse(p); p.hh = h.id; h.m.push(p.id); h._m = null; h._nw = h._hw = -1; S._hs = null; }
function leaveHouse(p) { if (S.workers && p.at !== 'here' && S.workers[p.job] === p) S.workers[p.job] = null; const h = HH(p.hh); if (h) { h.m = h.m.filter(x => x !== p.id); h._m = null; h._nw = h._hw = -1; S._hs = null; } p.hh = 0; }
const fieldsOf = h => S.fields.filter(f => f.hh === h.id);
const homes = () => { if (!S._hs) { S._hs = []; for (const h of S.houses_.values()) if (h.m.length) S._hs.push(h); } return S._hs; };

// ---------------------------------------------------------------- buildings: ready-made, only the place is chosen
const SIZE = { house: 15, longhouse: 19, mill: 16, oven: 11, forge: 15, workshop: 15, teahouse: 16, hives: 11, granary: 16, tower: 13, well: 9, kitchen: 14, barn: 17, market: 18 };
const BWORD = { house: 'house', longhouse: 'long house', mill: 'mill', oven: 'bread oven', forge: 'forge', workshop: 'workshop', teahouse: 'tea house', hives: 'bee garden', granary: 'grain store', tower: 'watchtower', well: 'well', kitchen: 'open kitchen', barn: 'hay barn', market: 'market roof' };
function findPlace(type, near) {
  const big = SIZE[type]; let best = null;
  const stand = S.buildings.filter(b => b.state !== 'gone');
  for (const s of LAND.spots) {
    if (s.far && !S.v.bridge) continue;
    let close = 1e9; for (const b of stand) { const d = Math.hypot(b.x - s.x, (b.y - s.y) * 1.15) - (big + SIZE[b.type]); if (d < close) close = d; if (close < 1) break; }
    if (close < 1) continue;
    const why = []; let v = 0;
    const pts = (n, w) => { v += n; if (w && n > 0) why.push([n, w]); };
    if (type === 'mill') { if (s.river > 24) continue; pts(40 - s.river, 'the wheel needs the river'); }
    else if (!s.dry) v -= 40; else pts(6, 'dry ground, above the flood line');
    if (type === 'forge') pts(Math.min(40, close) * .8, 'away from the straw roofs, because of the sparks');
    if (type === 'tower') { pts((400 - s.y) * .12 + (s.road === 'far lane' || s.x > 480 ? 30 : 0), 'from here one sees the border road'); }
    if (type === 'oven' || type === 'well' || type === 'teahouse' || type === 'market' || type === 'kitchen') pts(60 - s.mid * .5, 'near the green, where everybody passes');
    if (type === 'hives') pts(Math.min(60, s.mid) * .3 + (s.wood ? 12 : 0), 'at the edge, where nobody gets stung');
    if (type === 'granary' || type === 'market') pts(s.road === 'main road' ? 24 : 0, 'by the main road, so carts can load');
    if (type === 'house' || type === 'longhouse' || type === 'workshop') {
      pts(s.road === 'main road' ? 10 : 6, s.road === 'main road' ? 'by the main road' : 'along the ' + s.road);
      v -= Math.max(0, s.mid - 60) * .16;
      pts(close < 14 ? 6 : 0, 'neighbours close enough to hear');
      if (close < 5) v -= 9;
    }
    if (near) { const d = Math.hypot(near.x - s.x, near.y - s.y); pts(Math.max(0, 46 - d * .3), near.word); }
    if (s.x > 515) v -= 26;
    v += once('spot', s.x, s.y) * 5;
    if (!best || v > best.v) best = { v, x: s.x, y: s.y, why: why.sort((a, b) => b[0] - a[0]).slice(0, 2).map(w => w[1]) };
  }
  return best;
}
function place(type, o = {}) {
  let at = o.at || findPlace(type, o.near);
  if (!at) { const r = S.buildings.filter(b => (b.state === 'burnt' || b.state === 'ruin') && !b.hh).sort((a, b) => (o.near ? Math.hypot(a.x - o.near.x, a.y - o.near.y) - Math.hypot(b.x - o.near.x, b.y - o.near.y) : a.made - b.made))[0]; if (!r) return null; r.state = 'gone'; at = { x: r.x, y: r.y, why: ['on the old ground, because there is no free spot left'] }; }
  const b = { id: S.nextB++, type, x: at.x, y: at.y, why: at.why || [], made: S.week, state: o.state || 'ok', part: o.state === 'building' ? 0 : 4, done_: 0, wait: '', waited: 0, hh: o.hh || 0, ev: null, by: o.by || '', empty: 0, fam: '', look: Math.floor(once('look', S.nextB) * 4) };
  S.buildings.push(b); return b;
}
const B = id => S.buildings.find(b => b.id === id);
const have = t => S.buildings.some(b => b.type === t && b.state === 'ok');

// ---------------------------------------------------------------- the beginning
const START = [
  // trade of man, of woman, fields, children, an old parent?
  ['farmer', 'farmer', 3, 3, 1], ['farmer', 'weaver', 2, 2, 0], ['farmer', 'farmer', 2, 3, 0], ['farmer', 'healer', 2, 1, 1], ['farmer', 'farmer', 2, 2, 0],
  ['miller', 'baker', 0, 2, 0], ['smith', 'helper', 0, 2, 1], ['carpenter', 'tea', 0, 1, 0], ['shepherd', 'farmer', 1, 2, 0], ['carter', 'helper', 1, 1, 0],
];
function make(seed) {
  S = { seed: seed | 0, week: -1, people: new Map(), alive: [], houses_: new Map(), fields: [], buildings: [], nextB: 1, events: [], years: [], deeds: [],
    v: { wood: 30, straw: 20, price: 1, elder: 0, bridge: true, road: 1, store: 0, trust: 0, why: {}, vacant: {}, dirty: 0, letter: null, alarm: 0, founded: 0, beans: 0, closed: 0, high: 1, loud: {} },
    sky: null, crown: null, feuds: [], said: {}, book: [], dishes: new Map(), count: { born: 0, died: 0, came: 0, left: 0 } };
  S.fields = LAND.fields.map(f => ({ i: f.i, hh: 0, soil: f.soil, wet: f.wet, open: f.i < LAND.FIRST_FIELDS, crop: 'grain', tired: 0 }));
  let id = 1, hid = 1, fi = 0; const fams = FAMS.map((f, i) => [once('fams', i), f]).sort((a, b) => a[0] - b[0]).map(x => x[1]);
  // the first buildings stand before the first houses
  for (const t of ['mill', 'oven', 'forge', 'teahouse', 'well']) place(t, t === 'well' ? { at: { x: LAND.wells[0][0], y: LAND.wells[0][1], why: ['in the middle, so that everybody walks the same'] } } : {});
  for (const [jm, jw, nf, kids, old] of START) {
    const fam = fams[hid - 1], h = household(hid, fam);
    const am = 30 + Math.floor(once('am', hid) * 15), aw = am - 1 - Math.floor(once('aw', hid) * 5);
    const m = person(id++, 'm', -Math.round(am * YEAR) - Math.floor(once('bm', hid) * 50), { fam }), w = person(id++, 'f', -Math.round(aw * YEAR) - Math.floor(once('bw', hid) * 50), { fam: fams[hid + 11] });
    newDish(w); m.spouse = w.id; w.spouse = m.id; m.job = jm; w.job = jw; m.skill[jm] = .7; w.skill[jw === 'helper' ? jm : jw] = jw === 'helper' ? .4 : .7;
    join(m, h); join(w, h); like(m, w, 60); like(w, m, 60);
    for (let k = 0; k < kids; k++) { const a = Math.min(aw - 19, 16) - k * 3 - once('ka', hid, k) * 2; if (a < 0) continue; const c = person(id++, once('sex', hid, k) < .5 ? 'm' : 'f', -Math.round(a * YEAR), { fam, mother: w.id, father: m.id }); m.kids.push(c.id); w.kids.push(c.id); join(c, h); like(c, m, 50); like(c, w, 50); like(m, c, 60); like(w, c, 60); if (a >= 14) c.job = jm === 'farmer' ? 'farmer' : 'helper'; }
    if (old) { const o = person(id++, once('os', hid) < .5 ? 'm' : 'f', -Math.round((am + 22 + once('oa', hid) * 5) * YEAR), { fam }); m[o.sex === 'm' ? 'father' : 'mother'] = o.id; o.kids.push(m.id); o.job = jm; o.skill[jm] = .9; join(o, h); like(o, m, 50); like(m, o, 50); }
    for (let k = 0; k < nf && fi < LAND.FIRST_FIELDS; k++) S.fields[fi++].hh = hid;
    h.coins = 60 + Math.floor(once('coins', hid) * 120); h.grain = h.m.length * 3.6 * 27 * .8; h.sheep = jm === 'shepherd' ? 12 : 1 + Math.floor(once('sh', hid) * 3); h.hens = 3;
    const b = place(h.m.length > 5 ? 'longhouse' : 'house', { hh: hid, near: jm === 'farmer' ? { x: LAND.fields[Math.max(0, fi - 1)].x + 30, y: LAND.fields[Math.max(0, fi - 1)].y, word: 'close to their own fields' } : jm === 'miller' ? { x: 470, y: 262, word: 'close to the mill' } : null }); h.house = b.id; b.fam = fam; hid++;
  }
  S.nextH = 100;
  for (const a of S.alive) for (const b of S.alive) if (a < b && P(a).hh !== P(b).hh) { const v = Math.round((once('r', a, b) - .42) * 50); if (Math.abs(v) > 10) { P(a).rel.set(b, v); P(b).rel.set(a, v); } }
  crownStart();
  S.events.length = 0; for (const p of S.people.values()) p.life.length = 0;
  ev('start', `${Num(S.alive.filter(i => here(P(i))).length)} people live here. Ten houses, a mill, an oven, one well.`.replace(/^(\d+)/, '$1'), { big: 3 });
  chooseElder(null);
  return S;
}

// ---------------------------------------------------------------- the king, and the king over the border: the same bot
const KINGDOM = ['the Hill village', 'the Lake village', 'the Border village'];       // placeholders
function ruler(id, sex, bornWeek, o) { const p = person(id, sex, bornWeek, { ...o, at: 'castle' }); S.alive = S.alive.filter(x => x !== id); S.court.push(id); p.job = 'ruler'; return p; }
function crownStart() {
  S.court = [];
  const k = ruler(9001, once('ks') < .7 ? 'm' : 'f', -Math.round((28 + once('ka') * 16) * YEAR), { fam: 'of the Castle' });
  const c1 = ruler(9002, once('hs') < .5 ? 'm' : 'f', -Math.round((4 + once('ha') * 9) * YEAR), { fam: 'of the Castle' }), c2 = ruler(9003, once('h2') < .5 ? 'm' : 'f', -Math.round((1 + once('hb') * 3) * YEAR), { fam: 'of the Castle' });
  for (const c of [c1, c2]) { k.kids.push(c.id); c[k.sex === 'm' ? 'father' : 'mother'] = k.id; }
  S.crown = { king: k.id, since: 0, past: [], coins: 900, grain: 3000, men: 24, tax: 1, taxWhy: null, grudge: .15, grudgeWhy: null, war: null, peaceSince: 0, thought: [], did: '', why: {}, heard: 0,
    towns: KINGDOM.map((n, i) => ({ name: n, people: [64, 46, 52][i], food: 1, trust: .1, hurt: 0 })),
    other: { name: 'the king over the river', coins: 900, grain: 3000, men: 24, food: 1, t: { brave: once('ob'), greed: once('og'), kind: once('ok'), temper: once('ot') }, grudge: .15, age: 30 + once('oa') * 15, n: 0 } };
}
const king = () => P(S.crown.king);
const K = p => (p.sex === 'm' ? 'King ' : 'Queen ') + n1(p);
const TAXWORD = ['light', 'normal', 'heavy', 'crushing'], TAXGRAIN = [.06, .13, .24, .36], TAXCOIN = [5, 14, 34, 64];

// ---------------------------------------------------------------- weather: one sky a year, seen coming
function newSky(y) {
  const wave = (n, k) => { const a = y / n, i = Math.floor(a), f = a - i, s = f * f * (3 - 2 * f); return once(k, i) * (1 - s) + once(k, i + 1) * s; };
  const r = k => hash(k, 0, 0, -1 - y) / 4294967296;
  const rain = clamp((wave(7, 'wr') * .9 + r('rain') * 1.1 - 1) * 1.25, -1, 1);           // -1 drought .. 1 flood summer
  const cold = clamp(wave(9, 'wc') * .5 + r('cold') * .62 - .08);
  return { rain, cold, frost: r('frost') < .1 + cold * .1 ? .5 + r('fr2') * .5 : 0, said: {}, flood: false, why: { dry: null, wet: null, frost: null, cold: null }, forced: {} };
}
function skyTalk() {
  const w = wk(), k = S.sky, y = year();
  if (w === 5 && k.frost && !k.said.frost) { k.said.frost = 1; k.why.frost = ev('weather', say('frost', ['One white morning in spring, and the blossom was gone.', 'Frost long after it should have been over. The beans had just dared to look out.', 'A late frost. In the morning the young barley lay flat and glassy.', 'Frost came back in spring, after everybody had put the blankets away.']), { big: 2 }); }
  if (k.back && w === 12) { ev('weather', 'It rained today. Nobody went inside.', { big: 3, because: [k.back] }); k.back = 0; }
  if (k.rain < -.38) {
    if (w === 13 && !k.said.d1) { k.said.d1 = 1; k.why.dry = ev('weather', say('d1', ['The stream behind the mill is down to a whisper.', 'Dust on everything. The hens like it.', 'Three weeks without rain. The old people say it was worse once, and enjoy saying it.', 'No rain for three weeks. The barley is waiting.', 'The sky has been empty since spring. People look up while talking.']), { big: 2, because: [k.forced.dry] }); }
    if (w === 23 && k.rain < -.8 && S.workers && S.workers.miller && !k.said.d3) { k.said.d3 = 1; const e = ev('weather', say('d3', ['The river is too low for the mill. {m} turns the stone by hand, and looks at the sky, and turns the stone.', 'The mill wheel hangs in the air. {m} has started to grind by hand, one bowl at a time.']).replace('{m}', N(S.workers.miller)), { who: [S.workers.miller], big: 2, because: [k.why.dry] }); S.v.price += .35; S.workers.miller.why.weak = e; }
    if (w === 19 && k.rain < -.55 && !k.said.d2) { k.said.d2 = 1; k.why.dry = ev('weather', say('d2', ['The grass is the colour of bread. That is not a good sign for bread.', 'They carry water to the fields in soup pots.', 'The mill turns twice, stops, and thinks about it.', 'Still no rain. One can wade the river with dry knees.', 'The ground has cracks wide enough to lose a spoon in.']), { big: 3, because: [k.why.dry] }); }
  }
  if (k.rain > .42) {
    if (w === 17 && !k.said.w1) { k.said.w1 = 1; k.why.wet = ev('weather', say('w1', ['It has rained for so long that somebody\'s boots have mushrooms.', 'The fields squeak when one walks on them.', 'Rain. The hay is rotting before it is cut.', 'It rains every day. The river is brown and fast.', 'Rain again. The ducks are the only ones in a good mood.']), { big: 2, because: [k.forced.wet] }); }
    if (w === 22 && k.rain > .72 && !k.flood) {
      k.flood = true; k.why.wet = ev('flood', say('fl', ['In the night the river stood up. In the morning there were fish between the cabbages.', 'The river took the low fields, two fences and somebody\'s favourite bench.', 'The river came over its bank in the night and stood in the low fields.', 'The river left its bed. By morning it was in the gardens.']), { big: 4, because: [k.why.wet] });
      S.v.dirty = 9; S.v.why.dirty = k.why.wet;
      if (S.v.bridge && k.rain > .86) { S.v.bridge = false; S.v.bridgeLeft = 26; S.v.why.road = ev('bridge', 'The flood took the bridge. The road ends in the water now.', { big: 4, because: [k.why.wet] }); }
    }
  }
  if (w === 41 && k.cold > .62 && !k.said.c1) { k.said.c1 = 1; k.why.cold = ev('weather', k.cold > .84 ? say('c1', ['The birds fall silent first. Then the dogs. Now even the children are quiet. It is that cold.', 'The coldest winter anybody can remember. The well froze, then the river.', 'Snow up to the window sills, and it is only the beginning of winter.', 'It is so cold that the hens live indoors now. They have opinions about the furniture.', 'The river froze in one night. One can hear it at the other end of the village.', 'Nobody has seen the road for two weeks. There is only white with a fence in it.']) : say('c2', ['The ink froze, so nobody wrote anything down, except this.', 'People visit each other more in this cold. It saves wood.', 'The well has a lid of ice. They break it with the soup ladle.', 'A hard winter. The snow squeaks.', 'The cold came early and sat down.', 'Ice on the inside of the windows.', 'The wood piles are getting shorter faster than the nights.']), { big: k.cold > .82 ? 3 : 2, because: [k.forced.cold] }); }
}

// ---------------------------------------------------------------- food
const need = p => { const a = age(p); return a < 3 ? 1.2 : a < 8 ? 2.2 : a < 14 ? 3.2 : a > 64 ? 3.3 : p.sex === 'm' ? 4.4 : 3.9; };     // kilos of grain a week, or as much of something else
const needs = h => { if (h._nw === S.week) return h._n; let n = 0; for (const p of members(h)) n += need(p); h._nw = S.week; return h._n = n; };
const hands = h => { if (h._hw === S.week) return h._h; let n = 0; for (const p of members(h)) { const a = age(p); if (a >= 10 && a < 72) n += (a < 14 ? .35 : a > 62 ? .55 : 1) * clamp(p.health / 75, .2, 1) * (.75 + p.t.work * .5) * (p.lame ? .6 : 1); } h._hw = S.week; return h._h = n; };
const stock = () => { let g = S.v.store; for (const h of homes()) g += h.grain; return g; };
function worker(t) { let b = null; for (const i of S.alive) { const p = P(i); if (here(p) && p.job === t && (!b || (p.skill[t] || 0) > (b.skill[t] || 0))) b = p; } return b; }
const skillOf = t => { const p = S.workers[t]; return p && !p.sick ? .35 + .65 * (p.skill[t] || 0) : p ? .25 : 0; };

function work() {
  const w = wk(), hs = homes(), pop = S.pop;
  S.workers = {}; for (const i of S.alive) { const p = P(i); if (p.at === 'here' && TRADES[p.job] && TRADES[p.job].share) { const b = S.workers[p.job]; if (!b || (p.skill[p.job] || 0) > (b.skill[p.job] || 0)) S.workers[p.job] = p; } }
  const green = w >= 12 && w < 40, road = S.v.road, lean = w > 15 ? clamp(1 - Math.max(0, -S.sky.rain - .5) * 1.5, .3, 1) : w < 12 && S.v.lean ? .6 : 1; if (w === 40) S.v.lean = S.sky.rain < -.7;      // gardens, milk and fish fail with the rain too
  // what the village spends, and who gets it
  let pot = 0; for (const h of hs) { const sp = Math.max(0, h.coins - 12) * .028; h.coins -= sp; pot += sp * .74; h.was = h.coins; }
  for (const c of CRAFTS) {
    const p = S.workers[c]; if (!p) continue; const h = HH(p.hh); if (!h) continue; const t = TRADES[c], s = skillOf(c);
    h.coins += pot * t.share * s + (t.out * 1.5 + 2) * s * road * clamp(pop / 40, .6, 1.3);
    if (c === 'fisher') h.food += (w > 40 ? 3 : 9) * s * lean; if (c === 'shepherd') h.food += (green ? 4 : 1);
    if (c === 'cook') for (const q of hs) if (q.eaten < .95) q.food += .5 * q.m.length * s;       // a cook stretches what there is
  }
  for (const h of hs) {
    const hn = hands(h);
    if (green) h.food += Math.min(h.m.length * 3, hn * (w > 20 && w < 34 ? 3.1 : 1.7) * (1 + S.sky.rain * .25) * lean); else h.food += h.m.length * .25 * lean;
    h.food += (h.sheep * (green ? .34 : .05) + h.hens * .12) * lean; h.food *= green ? .93 : .955;
    h.tools = clamp(h.tools - .006 + .012 * skillOf('smith') * (.4 + .6 * road));
    for (const p of members(h)) { const c = p.job; if (c && c !== 'helper' && TRADES[c]) p.skill[c] = (p.skill[c] || 0) + (1 - (p.skill[c] || 0)) * .0022; if (c === 'helper' || (age(p) > 9 && age(p) < 20)) { const m = members(h).find(q => q !== p && CRAFTS.includes(q.job)); if (m) p.skill[m.job] = (p.skill[m.job] || 0) + (Math.max(.1, (m.skill[m.job] || .3) - .1) - (p.skill[m.job] || 0)) * .0024; } }
  }
  const hand = hs.filter(h => fieldsOf(h).length).sort((a, b) => fieldsOf(b).length - fieldsOf(a).length)[0];
  if (hand) for (const h of hs) for (const p of members(h)) if (p.job === 'labourer' && h !== hand) { const pay = Math.min(4, Math.max(0, hand.coins * .1)); hand.coins -= pay; h.coins += pay + 3 + 2 * road; hand.extra = (hand.extra || 0) + .02; }
  for (const h of hs) { const f = fieldsOf(h).length; if (f < 2) for (const p of members(h)) if (p.job === 'farmer' || (p.job === 'helper' && age(p) > 15)) h.coins += (f ? 1.8 : 1) * (.5 + .5 * road) * (w > 38 || w < 14 ? 1.5 : 1); }      // baskets, yarn, carrying: what one does besides
  for (const h of hs) h.inc = (h.inc || 0) * .96 + Math.max(0, h.coins - h.was) * .04;
}

function harvest() {
  const k = S.sky, why = [], got = {}; let sum = 0, lostWet = 0;
  let m = 1 - Math.max(0, -k.rain - .15) * .78 - Math.max(0, k.rain - .3) * .34 - k.frost * .2 + (k.rain > -.15 && k.rain < .3 ? .08 : 0);
  if (k.bounty) m *= 1.35;
  for (const h of homes()) {
    const fs = fieldsOf(h); if (!fs.length) continue;
    const farm = members(h).filter(p => p.job === 'farmer').length ? hands(h) : hands(h) * .6, wf = clamp((farm + (h.extra || 0)) / (fs.length * .95), .3, 1.12); h.extra = 0; let y = 0;
    for (const f of fs) {
      let g = 520 * f.soil * (1 - f.tired) * m * wf * (.82 + h.tools * .22);
      if (k.flood) { g *= 1 - f.wet * .85; lostWet += f.wet; }
      if (S.v.beans) { g *= 1.06; if (k.rain < 0 || k.frost) g += 110 * (1 - m) * 1.6; f.tired = Math.max(0, f.tired - .05); }
      f.tired = clamp(f.tired + .016 - (h.sheep > 2 ? .012 : .004), 0, .28);
      if (roll('rest', f.i) < .25) f.tired *= .4;
      y += Math.max(40, g);
    }
    h.grain += y; sum += y; got[h.id] = y;
  }
  let eat = 0; for (const h of homes()) eat += needs(h) * .68 * YEAR;
  const old = stock() - sum, ratio = sum / Math.max(1, eat); S.v.last = ratio; S.v.lastKg = Math.round(sum);
  for (const c of [k.why.frost, k.why.dry, k.why.wet]) if (c !== null) why.push(c);
  if (S.v.taken && S.week - S.v.taken < 40) why.push(S.v.why.levy);
  const smithless = !S.workers.smith && homes().some(h => h.tools < .45);
  const pct = Math.round(ratio * 100);
  if (ratio < .62) S.v.why.harvest = ev('harvest', say('h0', [`The barns are mostly air. Bread for ${Math.max(1, Math.round(ratio * 12))} months, if nobody is greedy.`, `The harvest failed. What came in will feed the village for ${Math.max(1, Math.round(ratio * 12))} months, not twelve.`, `They cut the fields in four days, because there was so little to cut. Enough for ${Math.max(1, Math.round(ratio * 12))} months.`]), { big: 4, because: why });
  else if (ratio < .9) S.v.why.harvest = ev('harvest', say('h1', [`They had hoped for more. About ${Math.round(ratio * 12)} months of bread.`, `The last sheaf came in early, because there were not many before it. Bread for about ${Math.round(ratio * 12)} months.`, `A thin harvest: bread for about ${Math.round(ratio * 12)} months.`, `The barns are not full. About ${Math.round(ratio * 12)} months of bread.`]) + (smithless ? ' Half the ploughs are broken.' : ''), { big: 3, because: smithless ? [...why, S.v.vacant.smith?.ev] : why });
  else { S.v.why.harvest = null; if (ratio > 1.55 || k.bounty) { const e = ev('harvest', say('h2', ['The barn doors would not close any more. Nobody minded.', 'They ran out of sacks and used trousers.', 'A fat year. Even the mice are generous.', 'The fields gave so much that people became suspicious.', 'A harvest like in the old stories. The carts came home singing, or at least the wheels did.', 'So much grain that people slept in it.']), { big: 3, because: k.bounty ? [k.bounty] : [] }); for (const i of S.alive) P(i).mood = clamp(P(i).mood + .12); k.good = e; } }
  if (S.v.beans) {
    const y = Math.floor((S.week - S.v.beans) / YEAR), b = [S.v.why.beans], far = [S.v.beanSaid || 0, y]; const saved = clamp((1 - m) * .5, 0, .4);
    if (saved > .12) { const mo = Math.max(1, Math.round(saved * ratio * 12)); ev('field', say('bn', [`The barley gave up, the new beans did not. Without them the winter would be ${num(mo)} ${mo === 1 ? 'month' : 'months'} longer.`, `They call them the cook's beans now. In a year like this they are ${num(mo)} ${mo === 1 ? 'month' : 'months'} of food.`]), { big: 3, because: [...b, ...why] }); }
    if (far[0] < 1) { S.v.beanSaid = 1; ev('field', 'The new beans hang on every fence. The children count them, and the count is always different.', { big: 2, because: b }); }
    else if (far[0] < 2 && y >= 1) { S.v.beanSaid = 2; const p = S.alive.map(P).filter(q => here(q) && age(q) > 30).sort((q, z) => roll('bd', z.id) - roll('bd', q.id))[0]; if (p) ev('learn', `${N(p)} forgot the new beans on the fire, all night. Now everybody forgets them on purpose.`, { who: [p], big: 2, because: b }); }
    else if (far[0] < 3 && y >= 3) { S.v.beanSaid = 3; ev('gift', `Two people from ${KINGDOM[0]} came to ask for bean seed. They got a sack of it, and a very long explanation.`, { big: 3, because: b }); S.crown.towns[0].beans = 1; }
    else if (far[0] < 4 && y >= 8) { S.v.beanSaid = 4; ev('field', `One can buy the cook's beans in the city now. They say there that they come from far away.`, { big: 3, because: b }); for (const t of S.crown.towns) t.beans = 1; }
  }
  S.v.straw = Math.min(70, S.v.straw + sum / 330);
  if (old > 0) for (const h of homes()) h.grain -= Math.max(0, h.grain - (got[h.id] || 0)) * .2;      // mice, damp: old grain does not keep
  S.v.hungerSaid = 0;
  // neighbours, the same sky but not the same fields
  for (let i = 0; i < 3; i++) { const t = S.crown.towns[i]; t.food = clamp((t.beans ? m + (1 - m) * .35 : m) * (.85 + yroll('tf', i) * .35) * (1 - t.hurt * .5), .2, 1.6); }
  S.crown.other.food = clamp(m * .6 + .5 * yroll('of') + .15, .2, 1.6);
}

function setPrice() {
  const v = S.v; let nd = 0; for (const h of homes()) nd += needs(h) * .68; nd = Math.max(1, nd * toHarvest());
  const scarce = Math.pow(nd / Math.max(20, stock()), 1.4), outside = clamp(1.15 / Math.max(.3, S.crown.towns[0].food * .5 + S.crown.towns[1].food * .5), .7, S.sky.rain < -.8 || S.v.lean ? 4 : 2.4) * (S.crown.war ? 1.25 : 1);
  let t = clamp(scarce, .55, 4.5); if (v.road > .5) t = Math.min(t, outside * 1.7); if (!S.workers.miller) t *= 1.12; if (!S.workers.baker) t *= 1.05;
  v.out = outside; v.price += (t - v.price) * .16;
  const p = v.price, L = v.loud;
  const why = () => [recent(v.why.harvest, 60), recent(v.why.tax, 40), recent(v.why.levy, 52), v.road < .5 ? v.why.road : null, recent(v.why.raid, 52), S.crown.war ? S.crown.war.ev : null].filter(x => x !== null && x !== undefined);
  if (p > 1.75 && !L.p1) { L.p1 = 1; v.why.price = ev('price', say('p1', [`${loaf()} coins for a loaf. The queue is shorter and the faces are longer.`, `Bread is ${loaf()} coins. Some have started to weigh it again at home.`, `A loaf costs ${loaf()} coins now. In a good year it is two.`, `Bread went up to ${loaf()} coins. ${S.workers.baker ? n1(S.workers.baker) + ' says it is not the baker\'s fault.' : 'Everybody has a theory.'}`]), { big: 2, because: why() }); }
  if (p > 2.8 && !L.p2) { L.p2 = 1; v.why.price = ev('price', `A loaf costs ${loaf()} coins. People buy half of one.`, { big: 3, because: [v.why.price, ...why()] }); }
  if (p < 1.2 && (L.p1 || L.p2)) { if (L.p2) ev('price', `A loaf costs ${loaf()} coins again. ${say('ch', ['People bought two, to be sure.', 'The queue at the oven was all smiles and elbows.'])}`, { big: 1 }); L.p1 = L.p2 = 0; }
  if (S.years.cur) S.years.cur.price = Math.max(S.years.cur.price, p);
}
const loaf = () => Math.max(1, Math.round(S.v.price * 2));

function eat() {
  const hs = homes(), v = S.v, th = toHarvest(), sell = [];
  // autumn: farmers sell what they don't need. Greedy ones wait for a better price.
  for (const h of hs) { h.plan = needs(h) * .68 * th; h.spare = h.grain - h.plan * (1.12 + (1 - (head(h).t.greed)) * .1); if (h.spare > 30) sell.push(h); }
  if (wk() >= 31 && wk() <= 50 && v.road > .5 && v.price < 1.25) for (const h of sell) { const g = Math.min(h.spare, 90) * (1 - head(h).t.greed * .5); h.grain -= g; h.spare -= g; h.coins += g * .44 * v.out; }
  for (const h of hs) {
    const nd = needs(h); let other = Math.min(h.food, nd * .55); h.food -= other; let left = nd - other, got = 0;
    // not enough until harvest and not enough coins to buy the rest: eat less early
    const short = h.plan > 0 ? (h.grain + (Math.max(0, h.coins - 5) + (h.inc || 0) * th * .8) / Math.max(.6, v.price)) / h.plan : 2;
    const ration = short >= .92 ? 1 : clamp(.5 + short * .5, .6, 1); const want = left * (ration < 1 ? Math.max(.25, (nd * ration - other) / Math.max(.1, left)) : 1);
    got = Math.min(h.grain, want); h.grain -= got;
    if (got < want - .2) got += buy(h, want - got, sell);
    if (other + got < nd * .72) got += help(h, nd * .9 - other - got, sell);
    h.eaten = clamp((other + got) / nd);
    if (h.eaten < .74) { h.hungry++; if (h.hungry === 4) hungryNow(h); if (h.hungry > 6 && roll('steal', h.id) < .05) steal(h); } else if (h.eaten > .85) { if (h.hungry > 8 && h.why !== null) { h.why = null; } h.hungry = Math.max(0, h.hungry - 2); }
  }
  // a debt is paid after the harvest, never with anything on top
  if (wk() === 29) for (const h of hs) if (h.debt) { const c = HH(h.debt.to), pay = Math.min(h.debt.kg, Math.max(0, h.grain - h.plan * .55)); h.grain -= pay; if (c) c.grain += pay; h.debt.kg -= pay; if (h.debt.kg < 5) { const a = head(h), b = c && head(c); if (b) { ev('debt', `${N(a)} carried the borrowed grain back to ${N(b)}, to the last kilo.`, { who: [a, b], because: [h.debt.ev] }); like(a, b, 12); like(b, a, 16); } h.debt = null; } else if (!c || !c.m.length) h.debt = null; else if (year() - h.debt.y >= 3) { const a = head(h), b = head(c), e = [h.debt.ev]; if (b.t.kind > .48) { ev('debt', say('debtk', [`${N(b)} told ${N(a)} to keep the borrowed grain. "I was tired of remembering it," ${he(b)} said.`, `${N(a)} came again to explain about the grain. ${N(b)} put a bowl in front of ${him(a)} and talked about something else.`]), { who: [b, a], big: 2, because: e }); like(a, b, 30); } else { const n = Math.min(2, h.sheep); h.sheep -= n; c.sheep += n; ev('debt', n ? `${N(b)} led ${num(n)} sheep out of ${N(a)}'s yard, for the grain. Nobody said a word.` : `${N(b)} took ${N(a)}'s good pot, for the grain. Nobody said a word.`, { who: [b, a], big: 2, because: e }); like(a, b, -18); } h.debt = null; } else if (year() - h.debt.y === 2) quarrel(head(c), head(h), 'debt', [h.debt.ev], `${N(head(c))} asked for the grain back in front of everybody. ${N(head(h))} had nothing to give.`); }
}
function buy(h, kg, sell) {
  let got = 0; const v = S.v;
  for (const s of sell) { if (kg - got < .1) break; if (s === h || s.spare <= 0) continue; if (feud(h, s)) continue; const price = v.price * (1 + head(s).t.greed * .3), can = Math.min(kg - got, s.spare, h.coins / price); if (can <= 0) continue; h.coins -= can * price; s.coins += can * price; s.grain -= can; s.spare -= can; got += can; }
  if (got < kg && v.road > .5 && h.coins > 2) { const price = Math.max(v.price, v.out * 1.25), can = Math.min(kg - got, h.coins / price); h.coins -= can * price; got += can; }
  return got;
}
function help(h, kg, sell) {
  let got = 0; const v = S.v, a = head(h);
  if (v.store > 0) { const g = Math.min(kg, v.store); v.store -= g; got += g; if (!v.loud.store && (v.price > 1.5 || v.hungry > S.pop * .2)) { v.loud.store = 1; const e = P(v.elder); ev('store', `The common store was opened.${e ? ` ${N(e)} measured it out with a wooden bowl, the same for everybody.` : ''}`, { who: e ? [e] : [], big: 2, because: [v.why.harvest, v.why.storeFill] }); if (e) for (const q of S.alive) if (here(P(q))) like(P(q), e, 8); } if (got >= kg) return got; }
  if (h.sheep > 0 && roll('kill', h.id) < .5) { h.sheep--; got += 15; h.food += 10; if (h.sheep === 0) ev('sheep', `${N(a)} gave up the last sheep.`, { who: [a], because: [h.why, v.why.price] }); return got; }
  // ask a neighbour
  if (S.week - h.asked > 5) {
    h.asked = S.week; let best = null;
    for (const s of homes()) { if (s === h || s.grain < 40) continue; const b = head(s), weeks = s.grain / Math.max(1, needs(s) * .68), v2 = rel(b, a) * .6 + b.t.kind * 70 - b.t.greed * 45 + Math.min(30, (weeks - toHarvest()) * 1.5) + (kin(a, b) ? 40 : 0) - (feud(h, s) ? 200 : 0) + roll('ask', h.id, s.id) * 12 + (b.mem.some(m => m.who === 'you' && m.v > .3) ? 24 : 0); if (!best || v2 > best.v2) best = { s, b, v2 }; }
    if (best) {
      const { s, b, v2 } = best, rich = s.grain > needs(s) * .68 * toHarvest() * 1.2;
      if (v2 > 52) { const g = Math.min(s.grain * .3, kg * 6); s.grain -= g; got += Math.min(g, kg); h.grain += Math.max(0, g - kg); const fed = b.mem.find(m => m.who === 'you' && m.v > .3), e = ev('gift', fed && roll('asyou', b.id) < .7 ? say('pass', [`${N(b)} brought a pot of soup to ${N(a)}. "Somebody did this for me once," ${he(b)} said, and sat down until it was empty.`, `${N(b)} fed the house of ${N(a)} for a week, and did not ask anything. That is how ${he(b)} had learned it.`]) : say('gift', [`${N(b)} cooked twice the usual amount and asked ${N(a)} for help with it.`, `"Your sack fell off my cart," ${N(b)} told ${N(a)}. ${N(b)} has no cart.`, `${N(b)} put a sack of grain at the door of ${N(a)} and left before anybody could say anything.`, `${N(b)} brought grain to ${N(a)}. "We had too much," ${he(b)} said. They did not.`, `${N(b)} shared with the house of ${N(a)}.`], h.id), { who: [b, a], big: 2, because: [h.why ?? v.why.price ?? v.why.harvest, fed ? fed.ev : null] }); for (const q of members(h)) remember(q, 'helped', b.id, .7, e); b.hope += .1; }
      else if (v2 > 22) { const g = Math.min(s.grain * .2, kg * 5); s.grain -= g; got += Math.min(g, kg); h.grain += Math.max(0, g - kg); if (!h.debt) { const e = ev('loan', `${N(b)} lent ${N(a)} ${Math.round(g)} kilos of grain until the harvest, and asked for the same back, no more.`, { who: [b, a], because: [h.why ?? v.why.price] }); h.debt = { to: s.id, kg: g, y: year(), ev: e }; like(a, b, 14); } else h.debt.kg += g; }
      else if (rich && roll('no', h.id) < .6) { const e = ev('refuse', say('no', [`${N(a)} came to ${N(b)} with an empty bowl and left with it.`, `${N(a)} asked ${N(b)} for grain. ${N(b)} said there was none, standing in front of ${Math.round(s.grain / 10) * 10} kilos.`, `${N(b)} shut the door on ${N(a)}. One could hear the grain behind it.`], h.id), { who: [b, a], big: 2, because: [h.why ?? v.why.price ?? v.why.harvest] }); for (const q of members(h)) remember(q, 'refused', b.id, -.75, e); like(b, a, -8); }
    }
  }
  return got;
}
function steal(h) {
  const a = head(h), no = a.mem.find(m => m.k === 'refused' && year() - m.y < 2); if (!a || age(a) < 15 || (a.t.brave < .45 && !no) || S.week - (h.stole || -999) < 90) return;
  const s = (no && P(no.who) && here(P(no.who)) && HH(P(no.who).hh)) || homes().filter(x => x !== h && x.grain > needs(x) * 12).sort((x, y) => y.grain - x.grain)[0]; if (!s || s === h || s.grain < 50) return; h.stole = S.week; const b = head(s); s.grain -= 40; h.grain += 40;
  if (b.t.kind > .52 && rel(b, a) > -35) { const e = ev('steal', say('st1', [`${N(b)} heard somebody in the barn at night, saw that it was ${N(a)}, and went back to bed. In the morning ${he(b)} left the barn door open.`, `A sack is missing at the house of ${N(b)}. ${He(b)} knows that ${N(a)} has it, and told everybody it was the mice.`]), { who: [b, a], big: 2, because: [h.why, no ? no.ev : null] }); remember(a, 'spared', b.id, .75, e); a.grief = Math.min(1, a.grief + .1); }
  else quarrel(b, a, 'theft', [h.why, no ? no.ev : null], `${N(b)} caught ${N(a)} in ${his(b)} barn with a sack of grain. ${He(b)} shouted until the whole street was awake.`);
}
function hungryNow(h) {
  const a = head(h), v = S.v, why = [recent(v.why.harvest, 60), recent(v.why.price, 52), recent(v.why.tax, 45), recent(v.why.levy, 60), recent(v.why.raid, 60), recent(h.lost, 80)];
  h.why = ev('hunger', say('hun', [`${N(a)} says nobody is hungry at home, and says it too fast.`, `${N(a)} sold the good pot. There was nothing to put in it.`, `In the house of ${N(a)} the children know how many spoons are left in the sack.`, `The house of ${N(a)} eats once a day now.`, `At ${n1(a)}'s table the soup is mostly water.`, `${N(a)} sent the children to bed early, so that they would not ask.`, `In the house of ${N(a)} they boil the same bones again.`], h.id), { who: [a], big: 2, because: why });
  for (const p of members(h)) p.why.weak = h.why;
}

// ---------------------------------------------------------------- bodies
const ILL = { cough: { word: 'the winter cough', len: 5, hurt: 2.4, home: .28, near: .026, kill: .0024 }, belly: { word: 'the belly sickness', len: 4, hurt: 4, home: .2, near: .018, kill: .0055 }, spots: { word: 'the spotted fever', len: 6, hurt: 6.5, home: .42, near: .05, kill: .036 } };
function fallIll(p, k, why) { if (p.sick || (p.immune[k] || -999) > S.week || p.died !== null) return false; p.sick = { k, w: 0, why }; p.why.weak = why; return true; }
function outbreak(k, why, n = 1, own) {
  const t = ILL[k]; let c = 0; const txt = { cough: say('co', ['Somebody coughed, then everybody did.', 'The winter cough is here again, and it is staying for a while.', 'People are coughing in the queue at the oven.', 'The winter cough is going round.']), belly: say('be', ['The water tastes of river. Several people are lying down.', 'Belly sickness. The well stands too close to where the flood was.']), spots: say('sp', ['Somebody came home with red spots on the arms. By evening nobody sat next to anybody.', 'The spotted fever is in the village.']) }[k];
  const e = ev('sickness', own || txt, { big: k === 'spots' ? 4 : 2, because: [why] }); S.v.why.sick = e; S.v.ill = k;
  const folk = S.alive.map(P).filter(here).sort((a, b) => hash('pat', a.id, 0, S.week) - hash('pat', b.id, 0, S.week)); for (const p of folk) { if (c >= n) break; if (fallIll(p, k, e)) c++; }
}
function bodies() {
  const w = wk(), v = S.v, heal = skillOf('healer'), cold = w >= 39 ? S.sky.cold : w < 4 ? S.sky.cold * .5 : 0, folk = S.alive.map(P).filter(here);
  const wells = have('well') ? S.buildings.filter(b => b.type === 'well' && b.state === 'ok').length : 0;
  if (v.dirty > 0) { v.dirty--; if (roll('dirty') < .1 / Math.max(1, wells) && !folk.some(p => p.sick)) outbreak('belly', v.why.dirty, 2); }
  if (w > 39 && roll('cough') < .02 + cold * .05 && !folk.some(p => p.sick)) outbreak('cough', S.sky.why.cold, 2);
  if (w > 14 && w < 24 && S.sky.rain < -.6 && roll('low') < .025 && !folk.some(p => p.sick)) outbreak('belly', S.sky.why.dry, 1, 'The well is so low that it smells. Two people are in bed with bad bellies.');
  if (cold > .84 && w >= 43) {                                       // a winter like this takes animals, and roofs where people feed the fire too well
    if (w === 46) { let n = 0; for (const h of homes()) { const t = Math.floor(h.sheep * (.25 + roll('fz', h.id) * .3)); h.sheep -= t; n += t; } if (n > 2) { const sh = S.workers.shepherd; ev('sheep', `${Num(n)} sheep froze in one night, standing up.${sh ? ` ${N(sh)} counted them twice, hoping to be wrong.` : ''}`, { who: sh ? [sh] : [], big: 3, because: [S.sky.why.cold] }); } }
    if (!S.sky.burn && roll('hearth') < .07) { const b = S.buildings.filter(b => b.state === 'ok' && (b.type === 'house' || b.type === 'longhouse') && b.hh); if (b.length) { const q = b[Math.floor(roll('hb') * b.length)], a = head(HH(q.hh)); S.sky.burn = 1; if (a) { const e = ev('fire', `${N(a)} put one log too many on the fire, so that the children would sleep. The ${q.fam} house burned down in the snow.`, { who: [a], big: 4, because: [S.sky.why.cold] }); burn(q, e); } } }
    if (!S.sky.share && roll('share') < .12) { const L = folk.filter(p => age(p) > 62 && members(HH(p.hh)).length < 3), a = L[0], g = a && folk.filter(q => q.hh !== a.hh && age(q) > 20 && !feud(HH(q.hh), HH(a.hh)) && members(HH(q.hh)).length > 2).sort((x, y) => rel(y, a) + y.t.kind * 40 - rel(x, a) - x.t.kind * 40)[0]; if (g) { S.sky.share = 1; const e = ev('gift', `${N(a)} sleeps by the fire of ${N(g)} until the cold is over. ${He(a)} brought ${his(a)} own chair.`, { who: [g, a], big: 2, because: [S.sky.why.cold] }); remember(a, 'tookin', g.id, .6, e); a.warmed = S.week + 10; } }
  }
  const byHouse = {}; let ill = 0; for (const p of folk) if (p.sick) { ill++; (byHouse[p.hh] = byHouse[p.hh] || []).push(p); }
  for (const p of folk) {
    const a = age(p), h = HH(p.hh) || { eaten: 1, m: [] };
    p.hunger += (clamp((.97 - h.eaten) * 1.9) - p.hunger) * .085;
    let warm = 1; if (cold > .45) { const bitter = Math.max(0, cold - .84) * 1.3; const strong = members(h).some(q => age(q) > 14 && age(q) < 64 && q.health > 45); warm = strong ? .9 : h.coins > 40 ? .75 : h.wood > S.week ? .9 : .3; if (warm < .5 && a > 55 && !h.woodAsked) { h.woodAsked = year(); const f = folk.filter(q => q.hh !== p.hh && age(q) > 12 && age(q) < 60 && rel(q, p) + q.t.kind * 50 > 42).sort((x, y) => rel(y, p) - rel(x, p))[0]; if (f) { h.wood = S.week + 22; const e = ev('wood', `${N(f)} carries firewood to ${N(p)} every evening, and never comes in.`, { who: [f, p], because: [S.sky.why.cold] }); remember(p, 'wood', f.id, .6, e); } } warm -= bitter; if (p.warmed > S.week) warm = .95; }
    if (w === 30) h.woodAsked = 0;
    const chill = cold * (1 - warm) * (a > 60 || a < 4 ? 1 : .4);
    const old = a > 50 ? (a - 50) * .75 : 0, goal = clamp(94 - old - p.hunger * (a < 6 || a > 58 ? 88 : 70) - chill * 60 - (p.lame ? 6 : 0) - p.grief * 10, 2, 100);
    p.health += (goal - p.health) * (goal < p.health ? .09 : .07);
    if (p.sick) {
      const t = ILL[p.sick.k]; p.sick.w++; p.health -= t.hurt * (1.25 - heal * .75) * (a < 5 || a > 60 ? 1.5 : 1);
      if (roll('kill', p.id) < t.kill * (1.5 - heal) * (a < 4 || a > 60 ? 3 : a < 12 ? 1.1 : p.sick.k === 'spots' ? .9 : .4) * (1 + Math.max(0, 62 - p.health) / 18)) { die(p, p.sick.k, [p.sick.why, h.eaten < .8 ? h.why : null, !S.workers.healer && v.vacant.healer ? v.vacant.healer.ev : null]); continue; }
      if (p.sick.w >= t.len) { p.immune[p.sick.k] = S.week + (p.sick.k === 'spots' ? 5200 : 130); const bad = p.health < 32; if (bad && S.workers.healer && S.workers.healer !== p) { const d = S.workers.healer, e = ev('healed', `${N(p)} was nearly gone. ${N(d)} sat there four nights, and ${he(p)} got up again.`, { who: [p, d], big: 2, because: [p.sick.why] }); remember(p, 'healed', d.id, .8, e); } p.sick = null; }
    } else if (ill && v.ill) {
      const t = ILL[v.ill]; if ((p.immune[v.ill] || -999) < S.week) { const inH = byHouse[p.hh] ? byHouse[p.hh].length : 0; const c = 1 - Math.pow(1 - t.home, inH) * Math.pow(1 - t.near * (v.closed ? .5 : 1), Math.max(0, ill - inH) * 24 / Math.max(24, folk.length)); if (roll('catch', p.id) < c * (1 + Math.max(0, 60 - p.health) / 60) * .55) fallIll(p, v.ill, v.why.sick); }
    }
    // the end
    const base = a < 1 ? .04 : a < 5 ? .006 : a < 15 ? .0018 : .0016 + .00005 * Math.exp((a - 15) * .117);
    let hz = base / YEAR * Math.exp(clamp((72 - p.health) / 15, 0, 4)); if (p.health < 20) hz += (20 - p.health) / 20 * .09;
    if (roll('die', p.id) < hz) {
      if (p.hunger > .42) die(p, 'hunger', [h.why, recent(v.why.harvest, 70)]);
      else if (chill > .22) die(p, 'cold', [S.sky.why.cold]);
      else if (a < 3) die(p, 'small', [recent(h.why, 40)]);
      else if (a > 58) die(p, 'age', []);
      else accident(p);
      continue;
    }
    p.grief = Math.max(0, p.grief - .012);
    const m = .56 + (h.eaten - .9) * .9 - p.grief * .5 - p.hunger * .35 + (p.spouse && spouse(p) && here(spouse(p)) ? .05 : 0) + p.king * .05 + (S.workers.tea ? .04 : 0) + (S.workers.cook ? .05 : 0) + (p.sick ? -.15 : 0) + friendsOf(p) * .02;
    p.mood += (clamp(m) - p.mood) * .06;
  }
  if (!folk.some(p => p.sick)) v.ill = null;
}
const friendsOf = p => { if ((S.week + p.id) % 9 === 0) { let n = 0; for (const v of p.rel.values()) if (v > 45) n++; p.fr = Math.min(4, n); } return p.fr; };
function accident(p) {
  const w = wk(), j = p.job, tired = members(HH(p.hh) || { m: [] }).filter(q => age(q) > 13).length < 2;
  const t = { carter: ['the cart turned over on the wet slope', 'was driving home in the dark, to be back sooner'], fisher: ['the boat came back alone', 'had gone out in spite of the wind'], carpenter: ['a beam slipped', 'was working alone, with nobody to hold the other end'], miller: ['the mill belt caught a sleeve', 'had not slept for two nights, because everybody wanted flour at once'], shepherd: ['a fall from the rocks', 'had gone after one lost sheep in the fog'], smith: ['the old scaffold by the forge came down', 'had meant to mend it since spring'] }[j] || (w > 39 ? ['the ice on the river broke', 'took the short way home'] : w < 13 ? ['a chill that went to the chest', 'had stood in the wet field for three days'] : ['a fall from the hay loft', tired ? 'had nobody to hold the ladder' : 'had said the ladder was good enough']);
  die(p, 'accident', [], t);
}
function die(p, how, why, acc) {
  const a = Math.floor(age(p)), h = HH(p.hh), v = S.v, kids = p.kids.map(P).filter(q => q && q.died === null);
  const t = { age: say('dage', [`${N(p)} died at ${a}. Half the village had been taught something by ${him(p)}, mostly patience.`, `${N(p)} did not come to the door this morning. ${He(p)} was ${a}.`, `${N(p)}, ${a}, finished the soup, washed the bowl, lay down and died.`, `They buried ${N(p)} under the big oak. ${He(p)} had lived ${a} years and complained about most of them, happily.`, `${N(p)} died in ${his(p)} sleep at ${a}. ${He(p)} looked pleased about it.`, `${N(p)} died, ${a} years old, in ${his(p)} own bed.`, `${N(p)} sat down in the sun and did not get up again. ${He(p)} was ${a}.`, `${N(p)} died at ${a}. ${He(p)} had already told everybody who gets the good pot.`], p.id),
    hunger: a < 14 ? `${N(p)} died of hunger. ${He(p)} was ${a || 'not yet one'}.` : say('dh', [`${N(p)} died of hunger, ${a} years old. ${He(p)} had been giving ${his(p)} share away.`, `${N(p)} died of hunger at ${a}.`], p.id),
    cold: `${N(p)} died in the cold, ${a} years old. The woodpile was empty.`, small: `${N(p)} died${a < 1 ? ' before the first birthday' : `, ${a} ${a === 1 ? 'year' : 'years'} old`}.`, birth: `${N(p)} died giving birth, ${a} years old.`,
    cough: `${N(p)} died of the winter cough, ${a || 'not one'} ${a === 1 ? 'year' : 'years'} old.`, belly: `${N(p)} died of the belly sickness, ${a || 'not one'} ${a === 1 ? 'year' : 'years'} old.`, spots: `${N(p)} died of the spotted fever, ${a || 'not one'} ${a === 1 ? 'year' : 'years'} old.`,
    war: `${N(p)} fell in the war, ${a} years old.`, raid: `${N(p)} was killed at ${his(p)} own door when the soldiers came. ${He(p)} was ${a}.`, accident: acc ? `${N(p)} died, ${a} years old: ${acc[0]}. ${He(p)} ${acc[1]}.` : '' }[how];
  const e = ev('death', t, { who: [p], big: a < 14 || a > 66 ? 2 : 3, because: why }); p.end = { how, ev: e };
  p.died = S.week; S.count.died++; if (S.workers && S.workers[p.job] === p) S.workers[p.job] = null; if (S.years.cur) S.years.cur.died++; S.alive = S.alive.filter(x => x !== p.id); p.sick = null; if (p.at !== 'here') p.end.away = true;
  const s = spouse(p); if (s && s.died === null) { s.spouse = 0; s.widow = p.id; s.grief = Math.min(1, s.grief + .9); s.why.grief = e; remember(s, 'lost', p.id, .01, e); }
  for (const q of S.alive.map(P)) {
    if (q === s) continue; const close = q.mother === p.id || q.father === p.id ? .8 : p.mother === q.id || p.father === q.id ? 1 : rel(q, p) > 50 ? .5 : q.hh && q.hh === p.hh ? .4 : 0; if (close) { q.grief = Math.min(1, q.grief + close * (a > 68 ? .5 : 1)); q.why.grief = e; if (close > .7) remember(q, 'lost', p.id, .01, e); } if (q.love === p.id) { q.love = 0; q.grief = Math.min(1, q.grief + .8); q.why.grief = e; } q.rel.delete(p.id);
  }
  // what a parent leaves in the children: the two strongest things
  for (const k of kids) { const best = p.mem.filter(m => Math.abs(m.v) > .3).sort((x, y) => Math.abs(y.v) - Math.abs(x.v)).slice(0, 2); for (const m of best) remember(k, m.k, m.who, m.v * (m.told ? .5 : .65), m.ev, m.told || p.id); }
  if (how === 'war' || how === 'raid') for (const q of kids.concat(s ? [s] : [], [P(p.mother), P(p.father)].filter(x => x && x.died === null))) remember(q, 'wardead', 'king', -.8, e);
  if (h) { h.lost = e; leaveHouse(p); afterDeath(p, h, e); }
  if (v.elder === p.id) { v.elder = 0; chooseElder(e); }
  if (CRAFTS.includes(p.job)) { v.vacant[p.job] = { w: S.week, ev: e, who: p.id }; }
  if (p.dish) dishGone(p, e);
  return e;
}
function afterDeath(p, h, e) {
  if (h.m.length === 0) { emptyHouse(h, e, p); return; }
  if (!members(h).some(q => age(q) >= 16)) adopt(h, e);
}
function emptyHouse(h, e, last) {
  const heirs = last ? last.kids.map(P).filter(q => q && here(q) && q.hh) : [], b = B(h.house);
  if (heirs.length) { const k = heirs[0], to = HH(k.hh); to.grain += h.grain; to.coins += h.coins; to.sheep += h.sheep; for (const f of fieldsOf(h)) f.hh = to.id; if (heirs.length > 1 && h.coins + fieldsOf(to).length * 20 > 60 && k.t.greed > .5 && heirs[1].hh !== k.hh) quarrel(heirs[1], k, 'will', [e], `${N(k)} took ${last ? n1(last) + '\'s' : 'the'} house and everything in it. ${N(heirs[1])} got a chair.`); }
  else { S.v.store += h.grain * .5; for (const f of fieldsOf(h)) f.hh = 0; }
  h.grain = h.coins = h.sheep = 0; if (b) { b.hh = 0; b.empty = S.week; b.fam = h.fam; }
  (S._hs = null, S.houses_.delete(h.id));
}
function adopt(h, e) {
  const kids = members(h), a = kids[0]; let best = null;
  for (const q of homes()) { if (q === h) continue; const b = head(q); if (age(b) < 18) continue; const v = (kin(a, b) ? 60 : 0) + b.t.kind * 50 + rel(b, a) * .3 + Math.min(20, q.grain / Math.max(1, needs(q) * 4)) - q.m.length * 4 + roll('ad', q.id) * 8; if (!best || v > best.v) best = { v, q, b }; }
  if (!best) { for (const k of kids) goAway(k, 'city', [e], null); return; }
  const { q, b } = best, rel_ = kin(a, b), x = ev('adopt', `${list(kids.map(n1))} ${kids.length > 1 ? 'have' : 'has'} nobody left at home. ${N(b)} took ${kids.length > 1 ? 'them' : him(a)} in${rel_ ? '' : ', though they are no family at all'}.`, { who: [b, ...kids], big: 3, because: [e] });
  for (const k of kids) { join(k, q); remember(k, 'tookin', b.id, .9, x); like(b, k, 40); }
  q.grain += h.grain; q.coins += h.coins; q.sheep += h.sheep; for (const f of fieldsOf(h)) f.hh = q.id; const bb = B(h.house); if (bb) { bb.hh = 0; bb.empty = S.week; bb.fam = h.fam; } (S._hs = null, S.houses_.delete(h.id));
}

// ---------------------------------------------------------------- families
function births() {
  for (const i of S.alive.slice()) {
    const w = P(i); if (w.sex !== 'f' || !w.spouse || !here(w)) continue; const a = age(w), h = HH(w.hh), m = spouse(w); if (a < 18 || a > 43 || !h || !m) continue;
    if (w.due && S.week >= w.due) { w.due = 0; birth(w, P(w.by) || m, h); continue; }
    if (w.due || !here(m) || (w.lastBirth && S.week - w.lastBirth < 74)) continue;
    const alive = w.kids.map(P).filter(k => k && k.died === null).length;
    let c = .0098 * (a < 32 ? 1 : a < 38 ? .6 : .25) * (alive < 2 ? 1.25 : alive < 4 ? .7 : .28) * clamp(1.15 - w.hunger * 2, .05, 1) * (S.pop > 54 ? .7 : S.pop < 32 ? 1.35 : 1);
    if (roll('conceive', w.id) < c) { w.due = S.week + 38; w.by = m.id; }
  }
}
function birth(w, m, h) {
  w.lastBirth = S.week; const n = w.kids.length, twins = once('twin', w.id, n) < .012, c = [], orphan = m.died !== null;
  for (let k = 0; k < (twins ? 2 : 1); k++) { const id = (hash('child', w.id, n + k, 0x77) & 0x3fffffff) + 0x40000000, b = person(P(id) ? id + 1 : id, once('sx', w.id, n + k) < .5 ? 'm' : 'f', S.week, { fam: m.fam, mother: w.id, father: m.id }); b.health = clamp(84 - w.hunger * 40, 30, 90); w.kids.push(b.id); m.kids.push(b.id); join(b, h); like(w, b, 70); like(m, b, 60); like(b, w, 60); like(b, m, 50); c.push(b); S.count.born++; if (S.years.cur) S.years.cur.born++; }
  const first = n === 0, e = ev('birth', twins ? `${N(w)} had twins, ${n1(c[0])} and ${n1(c[1])}. ${N(m)} counted them again.` : orphan ? `${N(w)} had a ${c[0].sex === 'm' ? 'boy' : 'girl'}, ${N(c[0])}. The father did not live to see it.` : say('bi', [`${n1(w)} and ${n1(m)} have a ${c[0].sex === 'm' ? 'son' : 'daughter'}, ${N(c[0])}. Born between the soup and the bread.`, `${N(c[0])} arrived in the night. ${n1(w)} is well. ${n1(m)} had to sit down.`, `There is one more in the house of ${n1(w)} and ${n1(m)}: ${N(c[0])}.`, `${N(c[0])} was born${first ? ', the first child of ' + n1(w) + ' and ' + n1(m) : ' to ' + n1(w) + ' and ' + n1(m)}.`, `A ${c[0].sex === 'm' ? 'boy' : 'girl'} for ${n1(w)} and ${n1(m)}: ${N(c[0])}.`, `${n1(w)} and ${n1(m)} have ${first ? 'a child' : 'another child'}, ${N(c[0])}. Loud.`], w.id), { who: [w, m, ...c], big: twins ? 2 : 1, because: [w.wed ?? null] });
  w.mood = clamp(w.mood + .15); m.mood = clamp(m.mood + .15);
  if (roll('labour', w.id) < .005 + Math.max(0, 60 - w.health) * .0006 + (S.workers.healer ? 0 : .01)) die(w, 'birth', [e, S.workers.healer ? null : S.v.vacant.healer?.ev ?? null, HH(w.hh)?.why]);
}
const feud = (h, g) => S.feuds.find(f => !f.over && ((f.a === h.fam && f.b === g.fam) || (f.a === g.fam && f.b === h.fam)));
function quarrel(a, b, k, because, text) {
  const e = ev('quarrel', text, { who: [a, b], big: 2, because }); remember(a, 'wrong_' + k, b.id, -.5, e); remember(b, 'shamed_' + k, a.id, -.45, e);
  const ha = HH(a.hh), hb = HH(b.hh); if (ha && hb && ha !== hb && ha.fam !== hb.fam && !feud(ha, hb) && rel(a, b) < -32 && rel(b, a) < -28 && a.t.temper + b.t.temper > .8) { const f = ev('feud', `The ${ha.fam} house and the ${hb.fam} house do not speak any more.`, { who: [a, b], big: 3, because: [e] }); S.feuds.push({ a: ha.fam, b: hb.fam, ev: f, w: S.week, over: 0 }); }
  return e;
}
function peace(f, because, text, who) { f.over = S.week; const e = ev('peace', text, { who, big: 3, because: [f.ev, ...because] }); for (const i of S.alive) for (const j of S.alive) { const p = P(i), q = P(j); if ((p.fam === f.a && q.fam === f.b) || (p.fam === f.b && q.fam === f.a)) { if (rel(p, q) < 0) p.rel.set(q.id, rel(p, q) * .2); p.mem = p.mem.filter(m => !(m.who === q.id && m.v < 0)); } } return e; }

function social() {
  const folk = S.alive.map(P).filter(here), n = folk.length; if (n < 2) return;
  for (const p of folk) {
    if (age(p) < 7 || p.sick) continue;
    const q = folk[Math.floor(roll('meet', p.id) * n)]; if (q === p || age(q) < 7) continue;
    const fit = 1 - Math.abs(p.t.kind - q.t.kind) - Math.abs(p.t.temper - q.t.temper) * .6, v = (fit - .42) * 5 + (p.mood + q.mood - 1.05) * 3 + (once('pair', Math.min(p.id, q.id), Math.max(p.id, q.id)) - .5) * 6;
    const was = rel(p, q); like(p, q, v); like(q, p, v * .8); const now = rel(p, q);
    if (was < 74 && now >= 74 && p.hh !== q.hh && Math.abs(age(p) - age(q)) < 14 && p.sex === q.sex && (p.friends || 0) < 2 && (q.friends || 0) < 3) { p.friends = (p.friends || 0) + 1; q.friends = (q.friends || 0) + 1; if (roll('frs', p.id) < .4) ev('friends', say('fr', [`${N(p)} and ${N(q)} found out that they both cannot stand turnips.`, `${N(p)} and ${N(q)} got lost together in the fog, and now they are friends.`, `${N(p)} told ${N(q)} a secret. By evening nobody else knew it. So that is a friend.`, `${N(p)} and ${N(q)} are seen together all the time now.`, `${N(p)} and ${N(q)} became friends over a borrowed bucket.`, `${N(p)} saved a seat at the tea house for ${N(q)}. That settles it.`], p.id), { who: [p, q], because: [S.feed ? S.feed.ev : null] }); }
    if (v < -2.2 && p.t.temper > .5 && p.mood < .56 && roll('row', p.id) < .09 && age(p) > 15 && age(q) > 15 && p.hh !== q.hh) { const why = [HH(p.hh)?.why ?? null, p.why.grief !== undefined && p.grief > .3 ? p.why.grief : null, S.v.price > 1.7 ? S.v.why.price : null].filter(x => x !== null && x !== undefined); quarrel(p, q, 'row', why, say('row', [`${N(p)} said ${N(q)}'s bread looked like a hat. ${n1(q)} said it was a hat.`, `${N(p)} found ${his(p)} bucket at the house of ${N(q)}. For the third time.`, `${N(q)} laughed when ${N(p)} fell into the ditch, and laughed a little too long.`, `${N(p)} and ${N(q)} do not agree where one garden ends and the other begins. They moved the stones twice in one night.`, `${N(p)} shouted at ${N(q)} about a gate. It was not about the gate.`, `${N(p)} and ${N(q)} argued in front of the oven until the bread burned.`, `${N(p)} called ${N(q)} a thief, over a rake.`, `${N(p)} let ${his(p)} sheep into ${N(q)}'s garden, and did not hurry to fetch them.`], p.id)); }
  }
  // love: grown, not married, not kin
  if (S.week % 3 === 0) for (const p of folk) {
    const a = age(p); if (p.spouse || a < 18 || a > 46 || p.grief > .4) continue;
    if (p.love) { const q = P(p.love); if (!q || !here(q) || q.spouse) { p.love = 0; continue; } if (q.love === p.id && p.id < q.id && S.week - Math.max(p.since, q.since) > 22) wed(p, q); continue; }
    let best = null, late = null; for (const q of folk) { if (q.sex === p.sex || q.spouse || q.hh === p.hh) continue; const b = age(q); if (b < 18 || b > 46 || Math.abs(a - b) > 11 || q.grief > .5) continue; if (kin(p, q)) continue; const v = rel(p, q) * .5 + rel(q, p) * .4 + once('spark', Math.min(p.id, q.id), Math.max(p.id, q.id)) * 60; if (q.love) { if (!late || v > late.v) late = { v, q }; continue; } if (!best || v > best.v) best = { v, q }; }
    if (late && late.v > 58 && (!best || late.v > best.v + 8) && p.hurt !== late.q.id && roll('late', p.id) < .2) { const q = late.q, o = P(q.love); p.hurt = q.id; if (o && o !== p) { const e = ev('heart', say('ht', [`${N(p)} does not walk past the house of ${N(q)} any more. ${N(o)} walks there now.`, `${N(p)} had carved a spoon for ${N(q)}. ${N(o)} was faster, with a worse spoon.`, `${N(p)} says ${he(p)} does not mind about ${N(q)} and ${N(o)}. ${He(p)} says it about once an hour.`]), { who: [p, q, o], big: 2, because: [q.loveEv] }); p.grief = Math.min(1, p.grief + .55); p.why.grief = e; remember(p, 'rival', o.id, -.55, e); continue; } }
    if (best && best.v > 42 - (a - 18) * 1.6 && roll('fall', p.id) < .16) { const q = best.q; p.love = q.id; q.love = p.id; p.since = q.since = S.week; like(p, q, 30); like(q, p, 30); p.loveEv = q.loveEv = ev('love', say('lo', [`${N(p)} has started to comb ${his(p)} hair under the hood, where nobody sees it. It is because of ${N(q)}.`, `${N(p)} and ${N(q)} took two hours to fetch one bucket of water.`, `${N(p)} gave ${N(q)} the crust. Nobody gives away the crust.`, `${N(p)} found a reason to walk past the house of ${N(q)}. Three times.`, `${N(q)} laughed at something ${N(p)} said. It was not that funny.`, `${N(p)} carried water for ${N(q)}, who lives next to the well.`, `${N(p)} mended a fence for ${N(q)}. It had not been broken.`], p.id), { who: [p, q], because: [S.feed ? S.feed.ev : null] }); }
  }
}
function wed(p, q) {
  const hp = HH(p.hh), hq = HH(q.hh), f = hp && hq && feud(hp, hq), man = p.sex === 'm' ? p : q, wom = p.sex === 'm' ? q : p;
  if (f) { const soft = (head(hp).t.kind + head(hq).t.kind) / 2 + roll('soft', p.id) * .3; if (soft > .62) peace(f, [p.loveEv], `The ${f.a} house and the ${f.b} house sat down at one table, because ${N(p)} and ${N(q)} asked them to. It was quiet until the soup came.`, [p, q]); else if ((p.t.roam + q.t.roam) / 2 > .45) { const e = ev('elope', `${N(p)} and ${N(q)} married in the next village, without their families, and did not come back.`, { who: [p, q], big: 3, because: [f.ev, p.loveEv] }); p.spouse = q.id; q.spouse = p.id; goAway(p, 'city', [e], null, true); goAway(q, 'city', [e], null, true); return; } else { const e = ev('apart', `${N(p)} and ${N(q)} were not allowed to marry. The ${f.a} house and the ${f.b} house saw to that.`, { who: [p, q], big: 2, because: [f.ev, p.loveEv] }); p.love = q.love = 0; p.grief = q.grief = .7; p.why.grief = q.why.grief = e; remember(p, 'forbidden', head(hq).id, -.6, e); remember(q, 'forbidden', head(hp).id, -.6, e); return; } }
  marry(man, wom, [p.loveEv]);
}
function marry(man, wom, because) {
  man.spouse = wom.id; wom.spouse = man.id; man.love = wom.love = 0;
  const hm = HH(man.hh), hw = HH(wom.hh), e = ev('wedding', say('we', [`${N(man)} and ${N(wom)} are married. The soup was so good that two guests cried and blamed the onions.`, `${N(man)} married ${N(wom)}. Every chair in the village was carried to the green, and nobody got the right one back.`, `${N(wom)} and ${N(man)} married today. The hens got in.`, `${N(man)} and ${N(wom)} married. Everybody ate too much.`, `${N(man)} and ${N(wom)} married on the green. It rained on the soup, and nobody minded.`, `Wedding: ${N(man)} and ${N(wom)}. ${n1(man)} forgot ${his(man)} words and said "bread".`, `${N(wom)} and ${N(man)} married. The table went round two corners.`], man.id), { who: [man, wom], big: 2, because });
  wom.wed = man.wed = e; for (const i of S.alive) if (here(P(i))) P(i).mood = clamp(P(i).mood + .03);
  const eldest = hm && !members(hm).some(x => x !== man && age(x) >= 18 && age(x) < 50 && x.spouse) && members(hm).some(x => age(x) > 47) && hm.m.length < 7;
  const alone = hm && hm.m.length === 1, hers = hw && hw.m.length === 1;
  if (alone || eldest) { join(wom, hm); if (hw) afterMove(hw, e); if (!wom.job || wom.job === 'farmer' || wom.job === 'helper' || wom.job === 'labourer') wom.job = fieldsOf(hm).length ? 'farmer' : 'helper'; return; }
  if (hers) { join(man, hw); if (hm) afterMove(hm, e); return; }
  newHome(man, wom, hm, hw, e);
}
function afterMove(h, e) { if (!h.m.length) emptyHouse(h, e, null); else if (!members(h).some(q => age(q) >= 16)) adopt(h, e); }
function newHome(man, wom, hm, hw, e) {
  const h = household(S.nextH = Math.max(S.nextH + 1, 100), man.fam); h.born = S.week; const kidsM = (hm && !members(hm).some(x => x !== man && age(x) >= 16) ? members(hm).filter(x => x !== man) : man.kids.map(P).filter(k => k && here(k) && age(k) < 16 && k.hh === man.hh)), kidsW = (hw && !members(hw).some(x => x !== wom && age(x) >= 16) ? members(hw).filter(x => x !== wom) : wom.kids.map(P).filter(k => k && here(k) && age(k) < 16 && k.hh === wom.hh));
  for (const x of [man, wom, ...kidsM, ...kidsW]) join(x, h);
  for (const o of [hm, hw]) if (o) { const g = Math.min(o.coins * .22, 120); o.coins -= g; h.coins += g; const r = Math.min(o.grain * .25, 300); o.grain -= r; h.grain += r; if (o.sheep > 2) { o.sheep--; h.sheep++; } }
  h.hens = 2;
  // land: parents with plenty give one, or a free field, or a new one is cleared
  const give = [hm, hw].filter(o => o && fieldsOf(o).length >= 3)[0], craft = [man, wom].some(x => CRAFTS.includes(x.job)); if (give) fieldsOf(give)[0].hh = h.id;
  let free = S.fields.filter(f => f.open && !f.hh); while (free.length && fieldsOf(h).length < (craft ? 1 : 2)) { free[0].hh = h.id; free = free.slice(1); }
  if (!fieldsOf(h).length && !craft) { const c = S.fields.find(f => !f.open && (f.i < 14 || LAND.fields[f.i].x < 500 || S.v.bridge)); if (c) { c.open = true; c.hh = h.id; ev('clear', `${N(man)} and ${N(wom)} are clearing a new field${LAND.fields[c.i].x > 500 ? ' across the river' : ' at the edge of the wood'}. The stumps are winning.`, { who: [man, wom], because: [e] }); } }
  for (const x of [man, wom]) if (!CRAFTS.includes(x.job)) x.job = fieldsOf(h).length ? 'farmer' : 'labourer';
  const old = S.buildings.filter(b => (b.type === 'house' || b.type === 'longhouse') && b.state === 'ok' && !b.hh); const near = hm && B(hm.house);
  if (old.length) { const b = old.sort((x, y) => y.empty - x.empty)[0]; b.hh = h.id; h.house = b.id; const was = b.fam; b.fam = h.fam; if (was && was !== h.fam && S.week - b.empty > 40) ev('movein', `${N(man)} and ${N(wom)} moved into the old ${was} house and opened all the windows.`, { who: [man, wom], because: [e] }); }
  else { const b = place('house', { hh: h.id, state: 'building', near: near ? { x: near.x, y: near.y, word: `close to ${his(man)} family` } : null }); if (b) { h.house = b.id; b.fam = h.fam; b.ev = ev('build', `A new house for ${n1(man)} and ${n1(wom)}: ${list(b.why)}.`, { who: [man, wom], because: [e] }); h.coins = Math.max(0, h.coins - 20); } else { for (const x of h.m.slice()) join(P(x), hm || hw); (S._hs = null, S.houses_.delete(h.id)); for (const f of S.fields) if (f.hh === h.id) f.hh = (hm || hw).id; } }
  for (const o of [hm, hw]) if (o) afterMove(o, e);
}

// ---------------------------------------------------------------- coming, going, learning
function goAway(p, where, because, text, silent) {
  const h = HH(p.hh), e = silent ? null : ev('leave', text || `${N(p)} left the village.`, { who: [p], big: 2, because }); p.at = where; p.left = S.week; p.leftWhy = e; p.from = h ? h.id : 0;
  if (v_(p) && S.v.elder === p.id) { S.v.elder = 0; chooseElder(e); } if (CRAFTS.includes(p.job)) S.v.vacant[p.job] = { w: S.week, ev: e, who: p.id };
  if (p.love && P(p.love)) { P(p.love).love = 0; p.love = 0; } S.count.left++; if (S.years.cur) S.years.cur.left++;
  leaveHouse(p); if (h) { if (!h.m.length) emptyHouse(h, e, null); else if (!members(h).some(q => age(q) >= 16)) adopt(h, e); } return e;
}
const v_ = p => true;
function leaving() {
  if (S.week % 4) return; const v = S.v;
  for (const i of S.alive.slice()) {
    const p = P(i); if (!p) continue; const a = age(p);
    if (!here(p)) { if (p.at === 'city' || p.at === 'castle') awayLife(p); continue; }
    if (a < 17 || a > 34 || p.spouse || p.love || CRAFTS.includes(p.job) || p.id === v.elder) continue;
    const h = HH(p.hh); if (!h) continue; const sib = members(h).filter(q => q !== p && age(q) > 15 && age(q) < 40).length, landless = !fieldsOf(h).length;
    const c = (.0035 + p.t.roam * .012) * (sib ? 1.3 : .35) * (S.pop > 52 ? 2.8 : S.pop > 43 ? 1.6 : S.pop < 30 ? .3 : .8) * (landless ? 1.4 : 1) * (1 + p.hunger * 4) * (p.mood < .4 ? 1.8 : 1) * (v.road < .5 ? .2 : 1);
    if (roll('go', p.id) < c) { const hung = p.hunger > .25, sad = p.grief > .35; goAway(p, 'city', [hung ? h.why : null, sad ? p.why.grief : null, v.price > 1.8 ? v.why.price : null], hung ? say('go1', [`${N(p)} left for the city, so that there is one plate less to fill.`, `${N(p)} went to look for work in the city. ${He(p)} took the smaller loaf.`], p.id) : sad ? `${N(p)} left. Too many things here remind ${him(p)} of somebody.` : say('go2', [`${N(p)} walked down the road this morning with a sack on ${his(p)} back and did not turn round. ${his(p) === 'his' ? 'His' : 'Her'} mother saw it.`, `${N(p)} left to learn something that nobody here can teach ${him(p)}.`, `${N(p)} left before sunrise. On the table lay a note and the better half of a loaf.`, `${N(p)} left for the city with one sack and a very good pair of boots.`, `${N(p)} went to see what is behind the hill, and sent word that it is another hill.`, `${N(p)} left for the city. ${He(p)} said for one summer.`], p.id)); }
  }
  // a whole house leaves
  for (const h of homes()) { const a = head(h), hg = members(h).reduce((s, p) => s + p.hunger, 0) / h.m.length; if (hg > .45 && v.road > .5 && !fieldsOf(h).some(f => f) && roll('flee', h.id) < .05 || (hg > .55 && v.trust < -.3 && roll('flee2', h.id) < .035 && v.road > .5)) { const ms = members(h), e = ev('exodus', `The ${h.fam} family loaded everything on one cart and left: ${list(ms.map(n1))}. Nobody helped, nobody stopped them.`, { who: ms, big: 4, because: [h.why, v.why.tax !== undefined && v.trust < -.3 ? v.why.tax : null] }); for (const p of ms) goAway(p, 'city', [e], null, true); } }
  // newcomers
  const empty = S.buildings.filter(b => (b.type === 'house' || b.type === 'longhouse') && b.state === 'ok' && !b.hh), freeLand = S.fields.filter(f => f.open && !f.hh).length;
  if (v.road > .5 && v.price < 1.7 && !v.closed) {
    const gap = MUST.find(j => v.vacant[j] && !worker(j) && S.week - v.vacant[j].w > 36 && S.pop > TRADES[j].need - 4);
    if (gap && roll('new', code(gap)) < .07) { newcomers(gap, [v.vacant[gap].ev], empty[0]); return; }
    if (S.pop < 36 && (empty.length || freeLand) && roll('settle') < .012 + (36 - S.pop) * .0016) newcomers(null, [], empty[0]);
  }
}
function newcomers(job, because, b, story) {
  const base = 100000 + S.week * 10, fam = FAMS[Math.floor(roll('nf') * FAMS.length)], a = 24 + Math.floor(roll('na') * 12), h = household(++S.nextH, fam);
  const m = person(base, 'm', S.week - a * YEAR, { fam }), w = person(base + 1, 'f', S.week - (a - 2) * YEAR, {}); m.spouse = w.id; w.spouse = m.id; join(m, h); join(w, h); like(m, w, 55); like(w, m, 55);
  const kids = Math.floor(roll('nk') * 3); for (let k = 0; k < kids; k++) { const c = person(base + 2 + k, roll('ns', k) < .5 ? 'm' : 'f', S.week - Math.round((1 + k * 2.4 + roll('nb', k)) * YEAR), { fam, mother: w.id, father: m.id }); m.kids.push(c.id); w.kids.push(c.id); join(c, h); like(w, c, 60); like(c, w, 50); like(m, c, 50); }
  newDish(w); h.coins = 40; h.grain = 120; h.hens = 2; S.count.came += h.m.length; if (S.years.cur) S.years.cur.came += h.m.length;
  const who = roll('nw') < .6 ? m : w; if (job) { who.job = job; who.skill[job] = .6; delete S.v.vacant[job]; } const o = who === m ? w : m; let n = 0; for (const f of S.fields) if (f.open && !f.hh && n < (job ? 1 : 2)) { f.hh = h.id; n++; } if (!job) m.job = w.job = n ? 'farmer' : 'labourer'; else o.job = n ? 'farmer' : 'helper';
  const text = story ? story(m, w, h) : job ? `${N(who)}, a ${TRADES[job].word}, came with ${his(who)} family, because people on the road said the place was empty.` : say('nc', [`${N(m)} and ${N(w)} stopped here because a wheel broke. That was a month ago. They live here now.`, `${N(m)} and ${N(w)} came down the road with a cart${kids ? ' and ' + num(kids) + (kids > 1 ? ' children' : ' child') : ''} and asked whose empty house that was.`, `New people: ${N(m)} and ${N(w)}. They brought a cat that hates everybody equally.`], m.id);
  const e = ev('arrive', text, { who: members(h), big: 3, because });
  if (b) { b.hh = h.id; h.house = b.id; b.fam = fam; } else { const nb = place('house', { hh: h.id, state: 'building' }); if (nb) { h.house = nb.id; nb.fam = fam; nb.ev = e; } }
  return e;
}
function awayLife(p) {
  const a = age(p), yrs = (S.week - p.left) / YEAR;
  if (roll('adie', p.id) < 4 * (.002 + .00004 * Math.exp((a - 15) * .1)) / YEAR * (p.at === 'city' ? 1.4 : 1)) { p.died = S.week; p.end = { how: 'away', ev: null, away: true }; S.alive = S.alive.filter(x => x !== p.id); const mate = spouse(p); if (mate && mate.died === null) { mate.spouse = 0; mate.widow = p.id; } const kin_ = S.alive.map(P).filter(q => here(q) && (q.id === p.mother || q.id === p.father || q.mother === p.id || q.mother && q.mother === p.mother)); if (kin_.length) { const e = ev('letter', `Word came from the city: ${N(p)} has died there, ${Math.floor(a)} years old.`, { who: [p, ...kin_.slice(0, 2)], big: 1, because: [p.leftWhy] }); for (const q of kin_) { q.grief = Math.min(1, q.grief + .35); q.why.grief = e; } } return; }
  if (p.at !== 'city' || yrs < 2 || p.spouse || S.v.road < .5) return;
  const home = [P(p.mother), P(p.father)].find(q => q && here(q)), want = MUST.find(j => S.v.vacant[j] && !worker(j));
  const c = .0006 + (home ? .0011 : 0) + (S.pop < 36 ? .003 : 0) + (want ? .003 : 0) - (S.v.price > 2 ? .004 : 0) + (p.mem.some(m => m.who === 'you') ? .002 : 0);
  if (a < 44 && roll('back', p.id) < c) {
    const job = want || (roll('bj', p.id) < .3 ? pick('bjj', ['weaver', 'butcher', 'fisher', 'bees'], p.id) : null); p.at = 'here'; const h = home && HH(home.hh) ? HH(home.hh) : S.houses_.size ? homes().slice().sort((x, y) => x.m.length - y.m.length)[0] : null; if (!h) { p.at = 'city'; return; }
    join(p, h); h.coins += 60 + Math.round(yrs * 8); if (job && !worker(job)) { p.job = job; p.skill[job] = .55; delete S.v.vacant[job]; } else p.job = fieldsOf(h).length ? 'farmer' : 'labourer';
    const e = ev('return', `${N(p)} came back after ${num(Math.round(yrs))} years${job && p.job === job ? `, and is a ${TRADES[job].word} now` : ''}. ${say('re', ['Nobody recognised the boots, everybody recognised the walk.', 'There was soup on the fire, by chance, for one more.', He(p) + ' had a speech ready, and forgot it at the gate.', 'The house seemed smaller. It was the same house.', 'The dog pretended not to know ' + him(p) + '.', He(p) + ' says the city is loud and the bread is thin.', He(p) + ' walked through the whole village before knocking at home.'], p.id)}`, { who: [p], big: 3, because: [p.leftWhy, want ? S.v.vacant[want]?.ev : null] }); S.count.came++; if (home) home.mood = clamp(home.mood + .3); p.leftWhy = e;
  }
}
function growUp() {                                                  // once a year, in early spring
  const v = S.v;
  for (const i of S.alive.slice()) {
    const p = P(i); if (!here(p)) continue; const a = age(p), h = HH(p.hh); if (!h) continue;
    if (!p.dish && a > 9 && a < 26) { const t = [P(p.mother), P(p.father), ...members(h)].find(q => q && here(q) && q !== p && q.dish && (age(q) > a + 14)); if (t && yroll('dish', p.id) < (a < 16 ? .09 : .05) + t.t.kind * .06 && knows(t.dish).length < 4) p.dish = t.dish; }
    if (!p.taste && a > 3) { const t = [P(p.mother), P(p.father), ...members(h)].find(q => q && here(q) && q.dish); if (t) p.taste = t.dish; }
    for (const m of p.mem) m.v *= .985; for (const [k, x] of p.rel) { if (Math.abs(x) < 7) p.rel.delete(k); else p.rel.set(k, x * .97); } if (p.rel.size > 24) { const o = [...p.rel].sort((x, y) => Math.abs(x[1]) - Math.abs(y[1])); for (let j = 0; j < o.length - 24; j++) p.rel.delete(o[j][0]); } p.friends = Math.max(0, (p.friends || 0) - .07); p.king *= .93;
    if (a >= 14 && !p.job) {
      const fed = p.mem.find(m => m.who === 'you' && m.k === 'fed' && m.v > .45 && !m.told), par = [P(p.mother), P(p.father)].filter(Boolean), craft = par.map(q => q.job).find(j => CRAFTS.includes(j) && j !== 'cook');
      if (fed && !worker('cook') && a < 20) { p.job = 'cook'; p.skill.cook = .35; const e = ev('cook', `${N(p)} wants to be a cook. ${He(p)} has wanted it since the day a stranger with a cart fed ${him(p)}.`, { who: [p], big: 3, because: [fed.ev] }); if (!have('kitchen')) { const b = place('kitchen', { state: 'building' }); if (b) { b.ev = e; b.by = p.id; } } continue; }
      const olds = CRAFTS.map(worker0).filter(q => q && q.hh !== p.hh && age(q) > 46 && !S.alive.some(x => { const y = P(x); return here(y) && y !== q && (y.skill[q.job] || 0) > .2; }));
      const learn = olds.sort((x, y) => rel(p, y) - rel(p, x))[0];
      if (craft && !members(h).some(q => q !== p && q.job === 'helper' && age(q) < 30)) p.job = 'helper';
      else if (learn && (p.t.work > .4 || p.t.roam > .5)) { p.job = 'helper'; p.master = learn.id; p.skill[learn.job] = .12; ev('learn', `${N(p)} is learning to be a ${TRADES[learn.job].word} from ${N(learn)}. So far ${he(p)} sweeps.`, { who: [p, learn] }); like(p, learn, 15); like(learn, p, 15); }
      else p.job = fieldsOf(h).length ? 'farmer' : craft ? 'helper' : 'labourer';
    }
    if (p.master) { const m = P(p.master); if (m && here(m) && m.job) p.skill[m.job] = clamp((p.skill[m.job] || 0) + .09, 0, .75); else p.master = 0; }
    if (!CRAFTS.includes(p.job) && a > 14) { const f = fieldsOf(h).length; if (f && (p.job === 'labourer' || (p.job === 'helper' && !members(h).some(q => CRAFTS.includes(q.job)) && !p.master))) p.job = 'farmer'; if (!f && p.job === 'farmer') p.job = members(h).some(q => CRAFTS.includes(q.job)) ? 'helper' : 'labourer'; }
    if (Math.floor(a) === 12) { for (const q of [P(p.mother), P(p.father)]) if (q && q.died === null) for (const m of q.mem.filter(m => Math.abs(m.v) > .5).slice(0, 1)) remember(p, m.k, m.who, m.v * (m.told ? .5 : .6), m.ev, m.told || q.id); }
  }
}
function shareLand() {                                               // once a year: more hands than land, or more land than hands
  const hs = homes(), few = hs.filter(h => members(h).some(p => p.job === 'farmer' || p.job === 'labourer') && !members(h).some(p => CRAFTS.includes(p.job))).map(h => ({ h, v: fieldsOf(h).length - hands(h) * .8 })).sort((a, b) => a.v - b.v);
  for (const f of S.fields) if (f.hh && !HH(f.hh)) f.hh = 0;
  for (const { h } of few) {
    const n = fieldsOf(h).length, hn = hands(h); if (n > 1 || hn < 1.1) continue; const a = head(h), free = S.fields.find(f => f.open && !f.hh);
    if (free) { free.hh = h.id; if (n === 0) for (const p of members(h)) if (p.job === 'labourer') p.job = 'farmer'; continue; }
    const rich = hs.filter(o => o !== h && !feud(o, h) && fieldsOf(o).length > Math.max(1, hands(o) * 1.25)).sort((x, y) => rel(head(y), a) - rel(head(x), a))[0];
    if (rich && rel(head(rich), a) > -10) { const b = head(rich); fieldsOf(rich)[0].hh = h.id; h.coins -= Math.min(h.coins * .3, 30); ev('field', `${N(b)} gave ${N(a)} a field to work. ${say('fld', ['The ditch still needs digging, whoever owns it.', 'It was paid with a handshake and a pot of soup.', `"Mind the wet corner," ${he(b)} said. That was the whole contract.`, age(b) > 58 ? `${He(b)} is not getting younger, and neither is the field.` : 'There were too few hands for it.', 'They shook hands over the ditch.'], a.id)}`, { who: [b, a] }); like(a, b, 12); if (n === 0) for (const p of members(h)) if (p.job === 'labourer') p.job = 'farmer'; continue; }
    if (hn > 2 && yroll('clear', h.id) < .3) { const c = S.fields.find(f => !f.open && (LAND.fields[f.i].x < 500 || S.v.bridge)); if (c) { c.open = true; c.hh = h.id; ev('clear', `The ${h.fam} house is clearing a new field${LAND.fields[c.i].x > 500 ? ' across the river' : ' at the edge of the wood'}. The stumps are winning.`, { who: [a] }); if (n === 0) for (const p of members(h)) if (p.job === 'labourer') p.job = 'farmer'; } }
  }
}
const worker0 = t => worker(t);
function fillJobs() {
  const v = S.v;
  for (const t of CRAFTS) {
    if (t === 'cook') continue; const have_ = worker(t), T = TRADES[t];
    if (have_) { if (v.vacant[t]) delete v.vacant[t]; continue; }
    if (S.pop < T.need * .6) continue; const gone = v.vacant[t], folk = S.alive.map(P).filter(p => here(p) && age(p) >= 15 && age(p) < 66 && !CRAFTS.includes(p.job) && (p.skill[t] || 0) > .14);
    if (folk.length) { const p = folk.sort((a, b) => b.skill[t] - a.skill[t])[0], was = gone && P(gone.who); p.job = t; p.master = 0; ev('takeover', was && (was.id === p.mother || was.id === p.father || was.widow === p.id || p.widow === was.id) ? `${N(p)} ${T.verb} now, as ${his(p)} ${was.id === p.father ? 'father' : was.id === p.mother ? 'mother' : was.sex === 'm' ? 'husband' : 'wife'} did.` : `${N(p)} ${T.verb} now. ${p.skill[t] < .35 ? say('tk', ['Somebody has to.', 'There was no speech.', 'On the first day everybody came to watch.', 'It looks different when one does it oneself.', 'Slowly.', 'The first week was loud.', 'People are polite about it.'], p.id) : ''}`.trim(), { who: was ? [p, was] : [p], big: 2, because: [gone?.ev] }); delete v.vacant[t]; continue; }
    if (gone && !gone.said && S.week - gone.w > 5 && T.gone) { gone.said = 1; gone.ev = ev('vacant', T.gone, { big: 3, because: [gone.ev] }); }
    if (!gone && T.gone) v.vacant[t] = { w: S.week, ev: null, who: 0 };
    if ((!gone || S.week - gone.w > 60) && (T.gone || S.pop > T.need)) { const c = S.alive.map(P).filter(p => here(p) && age(p) >= 15 && age(p) < 36 && !CRAFTS.includes(p.job) && p.t.work > .45 && (fieldsOf(HH(p.hh) || { id: -1 }).length < 2 || members(HH(p.hh)).length > 3)).sort((a, b) => b.t.work - a.t.work)[0]; if (c && roll('self', code(t)) < (T.gone ? .05 : .012)) { c.job = t; c.skill[t] = .1; ev('takeover', T.gone ? `Nobody showed ${N(c)} how, but ${he(c)} ${T.verb} now. It is not good yet. It is something.` : `${N(c)} ${T.verb} now. ${t === 'bees' ? 'The bees have not agreed yet.' : t === 'fisher' ? 'The river has not noticed yet.' : t === 'weaver' ? 'The first cloth has corners in odd places.' : 'The knife is sharp, the apron is new.'}`, { who: [c], big: 2, because: [gone?.ev] }); if (t === 'bees' && !have('hives')) place('hives', { state: 'building' }); delete v.vacant[t]; } }
  }
}
function chooseElder(because) {
  let best = null; for (const i of S.alive) { const p = P(i); if (!here(p) || age(p) < 34) continue; let v = 0; for (const j of S.alive) { const q = P(j); if (here(q)) v += rel(q, p); } v = v / 8 + Math.min(60, age(p)) * .5 + p.t.kind * 14 + p.t.brave * 8; if (!best || v > best.v) best = { v, p }; }
  if (!best) return; S.v.elder = best.p.id; const p = best.p; ev('elder', `${N(p)} is the village elder now. ${say('el', ['The first order was to mend the bench.', 'Two people were against it, and both were asleep.', He(p) + ' got a stick, and does not know what it is for.', 'It was decided at the oven, like everything.', 'Nobody asked ' + him(p) + ' twice.', He(p) + ' said no first, as one should.', 'The chair was too big. ' + He(p) + ' kept it.', 'The hens came to look.'], p.id)}`, { who: [p], big: 2, because: [because] });
}

// ---------------------------------------------------------------- building. Four parts, each needs its stuff and hands.
// The one who builds works by the same rules a player would: no wood, no frame; no straw, no roof; no hands, no house.
const PARTS = [{ word: 'stone footing', work: 3, wood: 0, straw: 0 }, { word: 'wooden frame', work: 5, wood: 8, straw: 0 }, { word: 'walls', work: 5, wood: 3, straw: 1 }, { word: 'roof', work: 4, wood: 2, straw: 9 }];
const NOROOF = { mill: 1, hives: 1, well: 1 };
function raise(b) {
  const v = S.v, w = wk(), king_ = b.by === 'king', h = HH(b.hh), house = b.type === 'house' || b.type === 'longhouse', c = S.workers.carpenter, big = house ? 1 : 1.5;
  let part = PARTS[b.part]; if (part && b.part === 3 && NOROOF[b.type]) { b.part = 4; part = null; }
  if (!part) { b.state = 'ok'; b.done = S.week; b.wait = ''; const e = b.type === 'oven' || !house ? ev('built', `The ${BWORD[b.type]} is finished.${c && !king_ ? ` ${N(c)} walked round it three times and knocked on everything.` : ''}`, { who: c && !king_ ? [c] : [], big: 2, because: [b.ev] }) : h && S.week - b.made > 40 ? ev('built', `The ${b.fam} house has a roof at last. It took ${num(Math.round((S.week - b.made) / 4.3))} months.`, { who: [head(h)], because: [b.waitEv ?? b.ev] }) : null; return; }
  if (b.done_ === 0 && !king_) { if (v.wood < part.wood * big) { stuck(b, 'wood'); return; } if (v.straw < part.straw * big) { stuck(b, 'straw'); return; } v.wood -= part.wood * big; v.straw -= part.straw * big; }
  if (w > 41 && S.sky.cold > .5) { b.wait = 'frost'; return; }
  let n = (c ? .35 + skillOf('carpenter') * .8 : .1) + (king_ ? 1.6 : 0); if (h) { n += grown(h).length * .22; const a = head(h); if (a) n += Math.min(3, a.fr) * .18; } else if (!king_) n += .7; if (v.ill === 'spots') n *= .3; if (w > 22 && w < 30) n *= .5;
  if (n < .35) { stuck(b, 'hands'); return; } b.wait = ''; b.waited = 0; b.done_ += n / big; if (b.done_ >= part.work) { b.part++; b.done_ = 0; }
}
function stuck(b, what) {
  b.wait = what; b.waited++; if (b.waited !== 7) return; const h = HH(b.hh), a = h && head(h), nm = b.fam ? `The new ${b.fam} house` : `The ${BWORD[b.type]}`, v = S.v;
  b.waitEv = ev('unfinished', what === 'straw' ? `${nm} stands without a roof. There was not enough straw this year${a ? `, and ${N(a)} looks at the sky a lot` : ''}.` : what === 'wood' ? `${nm} has stopped growing. Nobody has wood to spare.` : `${nm} stands half finished. ${S.workers.carpenter ? 'Nobody has time to help.' : 'There is no carpenter, and it shows.'}`, { who: a ? [a] : [], big: 2, because: [b.ev, what === 'straw' ? v.why.harvest : what === 'hands' ? v.vacant.carpenter?.ev : null] });
}

// ---------------------------------------------------------------- the village as a whole
function village() {
  const v = S.v, w = wk(), e = P(v.elder), folk = S.alive.map(P).filter(here);
  v.trust = folk.length ? folk.reduce((s, p) => s + p.king, 0) / folk.length : 0;
  v.road = (v.bridge ? 1 : .35) * (w >= 41 && S.sky.cold > .82 ? .5 : 1) * (S.crown.war && S.crown.war.front < -25 ? .4 : 1) * (v.closed ? .25 : 1) * (v.calm && !S.crown.war && S.week < v.calm.to ? 1.18 : 1);
  v.wood = Math.min(60, v.wood + folk.filter(p => age(p) > 13 && age(p) < 60).length * (w > 41 ? .01 : .028)); v.straw *= w > 38 ? .945 : .985;
  for (const b of S.buildings) {
    if (b.state === 'building') raise(b);
    if ((b.type === 'house' || b.type === 'longhouse') && b.state === 'ok' && !b.hh && S.week - b.empty > 9 * YEAR) { b.state = 'ruin'; ev('ruin', `The roof of the old ${b.fam || ''} house fell in during the night. Nobody had lived there for nine years.`, { because: [] , big: 2 }); }
  }
  if (!v.bridge) { v.bridgeLeft -= .4 + skillOf('carpenter') * .7 + (v.kingsBridge ? 1 : 0); if (v.bridgeLeft <= 0) { v.bridge = true; v.kingsBridge = false; const c = S.workers.carpenter; ev('bridge', `The bridge stands again. ${c ? N(c) + ' walked over it first, slowly.' : 'A goat walked over it first.'}`, { who: c ? [c] : [], big: 3, because: [v.why.road] }); v.why.road = null; } }
  if (w === 29 && e && v.last > .95) { let g = 0; for (const h of homes()) { const s = Math.max(0, h.grain - needs(h) * .68 * YEAR) * (.1 + e.t.kind * .12); h.grain -= s; g += s; } v.store = Math.min(v.store * .9 + g, 3200); if (g > 60 && !v.loud.fill) { v.loud.fill = 1; v.why.storeFill = ev('store', `${N(e)} had everybody put some grain aside in the common store. "For the year nobody wants," ${he(e)} said.`, { who: [e], big: 1 }); } } if (w === 20) { v.loud.store = 0; if (yroll('ff') < .3) v.loud.fill = 0; }
  // a letter to the king when it gets bad
  const weeks = stock() / Math.max(1, homes().reduce((s, h) => s + needs(h) * .68, 0)); v.weeks = weeks; v.hungry = folk.filter(p => p.hunger > .22).length;
  if (e && !v.letter && v.hungry > folk.length * .25 && weeks < toHarvest() * .7 && S.week - (v.lastLetter || -99) > 34) { v.letter = S.week; v.lastLetter = S.week; v.why.letter = ev('plea', `${N(e)} wrote to the king: "We have bread for ${num(Math.max(1, Math.round(weeks)))} weeks. The harvest is in ${toHarvest()}."`, { who: [e], big: 3, because: [homes().map(h => h.why).find(x => x !== null) ?? null, v.why.harvest, recent(v.why.tax, 40)] }); }
  // who keeps the sheep alive
  if (w === 6) for (const h of homes()) if (h.sheep > 1) h.sheep = Math.min(26, Math.round(h.sheep * (S.workers.shepherd ? 1.34 : .95))); if (w === 36) for (const h of homes()) { const k = Math.max(0, h.sheep - (members(h).some(p => p.job === 'shepherd') ? 14 : 4)); h.sheep -= k; h.food += k * 9; h.coins += k * 5; }
  if (w === 46 && S.sky.cold > .74 && S.workers.shepherd && roll('wolf') < .6) { const p = S.workers.shepherd, h = HH(p.hh), n = Math.min(h.sheep, 2 + Math.floor(roll('wn') * 5)); if (n > 0) { h.sheep -= n; ev('wolves', `Wolves came down from the hill, because there was nothing left up there. ${N(p)} lost ${num(n)} sheep.`, { who: [p], big: 2, because: [S.sky.why.cold] }); } }
  // fire needs a dry summer and a tired hand
  if (w > 15 && w < 27 && S.sky.rain < -.5 && S.workers.baker) { const p = S.workers.baker, tired = (p.grief > .4 ? .5 : 0) + (p.health < 60 ? .4 : 0) + (v.price > 1.8 ? .15 : 0) + .08; if (roll('fire') < .05 * tired) fire([S.sky.why.dry, p.grief > .4 ? p.why.grief : null], `${p.grief > .4 ? 'had not slept since the funeral' : p.health < 60 ? 'was ill and baked anyway' : 'had turned round for one moment'}`, p); }
  // a grown village builds together
  if (w === 2 && folk.length > 46 && e) { const wish = [['barn', 46], ['well', 52], ['market', 58], ['granary', 50]].find(([t, n]) => folk.length >= n && S.buildings.filter(b => b.type === t && b.state !== 'gone').length < (t === 'well' ? 2 : 1)); const coins = homes().reduce((s, h) => s + h.coins, 0); if (wish && coins > folk.length * 14 && yroll('wish') < .4) { for (const h of homes()) h.coins *= .88; const b = place(wish[0], { state: 'building' }); if (b) b.ev = ev('build', `The village put its coins together for a ${wish[0] === 'well' ? 'second well' : BWORD[wish[0]]}. Place: ${list(b.why)}.`, { who: [e], big: 3 }); } }
  // the fair
  if (w === FAIR && v.calm && S.week < v.calm.to && !S.crown.war && v.road > .6 && v.calm.n < 3) { const T = [['Traders from over the river came to the autumn fair. At first everybody counted their own fingers after shaking hands. By evening they were comparing soups.', 3], ['The traders from over the river came again. This time somebody had kept them a place by the fire.', 2], ['A third year with the traders from over the river. Nobody remembers any more what the old trouble was about, and two people have started to quarrel about it.', 2]][v.calm.n++]; const x = ev('fair', T[0], { big: T[1], because: [v.calm.ev] }); v.calm.ev = x; for (const h of homes()) h.coins += 6 + h.sheep; }
  if (w === FAIR && v.road > .6 && !v.closed && folk.length) { let n = 0; for (const p of folk) { const a = age(p); if (p.spouse || p.love || a < 20 || a > 42 || p.grief > .5 || n >= 2) continue; if (yroll('fair', p.id) < .3) { n++; fairMatch(p); } } }
  if (v.closed && !folk.some(p => p.sick) && S.week - v.closed > 8) { v.closed = 0; ev('open', 'The road is open again.', { big: 1 }); }
  if (v.ill === 'spots' && !v.closed && e && e.t.brave + e.t.kind > .9 && S.week - S.events[v.why.sick].w > 1) { v.closed = S.week; ev('closed', `${N(e)} had the road closed with two carts. Nobody in, nobody out, until the fever is gone.`, { who: [e], big: 3, because: [v.why.sick] }); }
}
function fire(because, how, p) {
  const near = S.buildings.filter(b => b.state === 'ok' && (b.type === 'house' || b.type === 'longhouse') && b.hh).sort((a, b) => { const o = S.buildings.find(x => x.type === 'oven'); return Math.hypot(a.x - o.x, a.y - o.y) - Math.hypot(b.x - o.x, b.y - o.y); }).slice(0, 1 + Math.floor(roll('fn') * 2.2)); if (!near.length) return;
  const e = ev('fire', `A spark from the oven went into the dry straw.${p ? ` ${N(p)} ${how}.` : ''} ${near.length === 1 ? 'The ' + near[0].fam + ' house burned down.' : num(near.length)[0].toUpperCase() + num(near.length).slice(1) + ' houses burned down: ' + list(near.map(b => b.fam)) + '.'}`, { who: p ? [p] : [], big: 4, because }); for (const b of near) burn(b, e); return e;
}
function burn(b, e) {
  const h = HH(b.hh); b.state = 'burnt'; b.burnt = S.week; b.hh = 0; if (!h) return; h.lost = e; h.grain *= .25; h.coins *= .6; for (const p of members(h)) { p.grief = Math.min(1, p.grief + .3); p.why.grief = e; remember(p, 'burned', 0, .02, e); }
  const em = S.buildings.find(x => (x.type === 'house' || x.type === 'longhouse') && x.state === 'ok' && !x.hh); if (em) { em.hh = h.id; h.house = em.id; em.fam = h.fam; }
  else { const nb = place('house', { hh: h.id, state: 'building', near: { x: b.x, y: b.y, word: 'next to where the old one stood' } }); if (nb) { h.house = nb.id; nb.fam = h.fam; nb.ev = e; } }
}
function fairMatch(p) {
  const a = age(p), sex = p.sex === 'm' ? 'f' : 'm', stay = S.pop < 40 ? .85 : S.pop < 52 ? .55 : .25, h = HH(p.hh);
  if (CRAFTS.includes(p.job) || p.id === S.v.elder || roll('stay', p.id) < stay) { const q = person(200000 + S.week * 20 + Math.floor(roll('fq', p.id) * 9), sex, S.week - Math.round((a + (sex === 'f' ? -2 : 2)) * YEAR), {}); q.job = 'farmer'; if (q.sex === 'f' && roll('fw', q.id) < .15) { q.skill.weaver = .5; } const e = ev('fair', `At the autumn fair ${N(p)} met ${N(q)}, from ${pick('ft', KINGDOM, q.id)}.`, { who: [p, q] }); S.count.came++; const man = sex === 'm' ? q : p, wom = sex === 'm' ? p : q; like(p, q, 50); like(q, p, 50);  if (sex === 'f') marry(man, wom, [e]); else { join(q, h); marry(man, wom, [e]); } }
  else goAway(p, 'married', [], `At the autumn fair ${N(p)} met somebody from ${pick('ft', KINGDOM, p.id)}, and moved there. ${He(p)} took ${his(p)} own pillow.`);
}

// ---------------------------------------------------------------- the king thinks: every season, every choice gets a number, the biggest wins
function crown() {
  const c = S.crown, o = c.other, k = king(), w = wk();
  if (roll('kdie') < (.0016 + .00005 * Math.exp((age(k) - 15) * .117)) / YEAR * (c.war && k.t.brave > .6 ? 2.5 : 1) || age(k) > 86) { kingDies(); return; }
  if (w % 13 === 7) for (const i of S.court.slice()) { const p = P(i); if (p.id !== c.king && p.mother !== c.king && p.father !== c.king) continue; if (age(p) > 22 && p.kids.length < 2 && once('ck', p.id, p.kids.length) * 900 < S.week - p.born - 22 * YEAR) { const b = ruler((hash('royal', p.id, p.kids.length, 5) & 0x1fffffff) + 0x20000000, once('rs', p.id, p.kids.length) < .5 ? 'm' : 'f', S.week, { fam: 'of the Castle' }); p.kids.push(b.id); b[p.sex === 'm' ? 'father' : 'mother'] = p.id; } }
  o.age += 1 / YEAR; if (o.age > 58 && roll('odie') < .0012) { o.n++; o.age = 24 + once('oa', o.n) * 14; for (const t of ['brave', 'greed', 'kind', 'temper']) o.t[t] = once('o' + t, o.n); o.grudge *= .5; ev('otherking', 'The old king over the river has died. A new one sits there now, and nobody knows much about him.', { big: 2 }); if (c.war && o.t.kind > .5) endWar('newking'); }
  // money and grain
  const folk = S.pop + c.towns.reduce((s, t) => s + t.people, 0); c.coins -= c.men * .42 + 4 + (c.war ? c.men * .5 : 0); c.grain -= c.men * 3.2; c.grain = Math.max(0, c.grain * .999); o.coins -= o.men * .42 + 4 + (c.war ? o.men * .5 : 0);
  if (w === TAXES) collect(); if (w === TAXES) o.coins += 1000 * clamp(o.food, .5, 1.2) * (1 + o.t.greed * .5);
  for (const t of c.towns) { if (w === 48) { t.people = clamp(Math.round(t.people * (1 + (t.food - .78) * .05 - t.hurt * .07)), 12, 120); t.hurt *= .6; } }
  if (c.war) war();
  if (w === 20 && !c.war) border();
  if (w % 13 === 3) think();
  if (S.v.letter && S.week - S.v.letter === 3) answer();
}
function collect() {
  const c = S.crown, v = S.v, k = king(), hs = homes(); let g = 0, m = 0, worst = 0;
  const hide = v.trust < -.35 && c.tax >= 2, e = P(v.elder);
  if (v.trust < -.45 && c.tax >= 2 && e && e.t.brave > .55 && v.hungry > 3) { rebel(e); return; }
  for (const h of hs) { let t = h.grain * TAXGRAIN[c.tax] * (hide ? .72 : 1), q = Math.min(h.coins * .7, TAXCOIN[c.tax]); h.grain -= t; h.coins -= q; g += t; m += q; if (h.grain < needs(h) * .68 * 40) worst++; }
  c.grain += g; c.coins += m; for (const t of c.towns) { c.grain += t.people * 190 * TAXGRAIN[c.tax] * clamp(t.food, .3, 1.2); c.coins += t.people * (2.2 + TAXCOIN[c.tax] / 5.5) * clamp(t.food, .4, 1.1); t.trust = clamp(t.trust + (c.tax === 0 ? .15 : c.tax === 1 ? .02 : c.tax === 2 ? -.1 : -.25), -1, 1); }
  const cart = Math.max(1, Math.round(g / 350)); v.taxKg = Math.round(g); if (c.tax >= 2 || (worst > hs.length * .5 && (v.last ?? 1) < .95)) { v.why.tax = ev('tax', c.tax === 3 ? `The king's men took a third of the grain and ${Math.round(m)} coins. They had brought ${num(cart + 1)} carts, as if they had known.` : c.tax === 2 ? `The king's men came for the tax: ${Math.round(g)} kilos of grain, nearly a quarter. ${hide ? 'They did not ask about the new hay stack, and nobody told them.' : 'They counted twice.'}` : `The king's tax was the usual one. This year the usual one is a lot: ${Math.round(g)} kilos.`, { big: c.tax === 3 ? 4 : 3, because: [c.taxWhy, recent(v.why.harvest, 10)] }); }
  else v.why.tax = c.tax === 0 && c.askTax && S.week < c.askTax ? ev('tax', say('tx0', ['The king\'s men took one sack from each house and said that was all. Somebody asked them to count again.', 'The tax cart left half empty. The man with the list looked almost disappointed.', 'The king\'s men came, ate soup, took very little and left.']), { big: 2, because: [c.askEv] }) : null;
  if (c.tax >= 2 && v.why.tax !== null) taxed(); else v.taxed = 0;
  for (const i of S.alive) { const p = P(i); if (here(p) && age(p) > 12) { if (c.tax === 3) remember(p, 'tax', 'king', -.5, v.why.tax); else if (c.tax === 2) remember(p, 'tax', 'king', -.22, v.why.tax); else if (c.tax === 0) p.king = clamp(p.king + .06, -1, 1); if (worst > hs.length * .5 && c.tax) p.king = clamp(p.king - .12, -1, 1); } }
}
// what a hard tax does at the kitchen table
function taxed() {
  const c = S.crown, v = S.v, t = [v.why.tax], hs = homes(), folk = S.alive.map(P).filter(p => here(p) && age(p) > 17), e = P(v.elder); v.taxed = (v.taxed || 0) + 1; if (!folk.length) return;
  const sly = folk.filter(p => age(p) > 24).sort((x, y) => y.t.brave + y.t.greed + roll('sly', y.id) * .5 - x.t.brave - x.t.greed - roll('sly', x.id) * .5)[0]; if (sly && HH(sly.hh)) { const g = Math.round(40 + roll('hid') * 60); HH(sly.hh).grain += g; ev('tax', say('hide', [`${N(sly)} had two sacks under the floor. The king's men stood on them while they counted.`, `${N(sly)} buried a sack behind the bread oven, and now walks past it very often.`, `${N(sly)} told the king's men about the mice. Very big mice, ${he(sly)} said. Whole sacks.`]), { who: [sly], big: 2, because: t }); }
  const bare = hs.filter(h => h.sheep > 0 && h.coins < 60).sort((x, y) => x.coins - y.coins)[0]; if (bare) { const a = head(bare); bare.sheep--; ev('sheep', say('lead', [`${N(a)} led a sheep to the tax cart, because there was nothing else. It looked back for a long time.`, `${N(a)} paid with a sheep. The children had given it a name.`]), { who: [a], big: 2, because: t }); }
  if (c.tax === 3 && v.road > .5) { const y = folk.filter(p => age(p) < 31 && !p.spouse && !p.love && !CRAFTS.includes(p.job) && p.id !== v.elder).sort((x, z) => z.t.roam + z.t.temper - x.t.roam - x.t.temper)[0]; if (y) goAway(y, 'city', t, say('txgo', [`${N(y)} left the week after the tax. "In the city they at least pay me for carrying sacks away," ${he(y)} said.`, `${N(y)} looked into the empty barn, took ${his(y)} coat and went to the city.`])); }
  if (v.taxed >= 2 && e && here(e) && !c.war) v.petition = { w: S.week + 5, ev: ev('plea', say('pet', [`${N(e)} wrote to the king: "You have counted our sacks. Now come and count our children."`, `${N(e)} sent the king an empty sack, with a letter inside. The letter said: "This is the rest."`]), { who: [e], big: 3, because: t }) };
}
function petition() {
  const c = S.crown, v = S.v, k = king(), q = v.petition; if (!q || S.week < q.w) return; v.petition = null; const yes = k.t.kind * .9 - k.t.greed * .5 - k.t.temper * .15 + (k.mem.find(m => m.who === 'you')?.v || 0) * .3 + roll('pet') * .25 > .28;
  if (yes) { const e = ev('relent', say('petyes', [`${K(k)} read the letter twice and sent one cart back, full. The tax will be the normal one again.`, `${K(k)} answered with four words: "I did not know." The tax will be the normal one again.`]), { who: [k], big: 3, because: [q.ev] }); c.tax = 1; c.rich = 0; c.taxWhy = e; const hs = homes(); for (const h of hs) h.grain += 350 / hs.length; for (const i of S.alive) if (here(P(i)) && age(P(i)) > 11) remember(P(i), 'relented', 'king', .3, e); }
  else { const e = ev('silence', say('petno', [`The king's answer was a list, with the same numbers on it.`, `No answer from ${K(k)}. The man who carried the letter says it was used to light a candle.`]), { who: [k], big: 3, because: [q.ev] }); for (const i of S.alive) if (here(P(i)) && age(P(i)) > 11) remember(P(i), 'silent', 'king', -.3, e); }
}
function rebel(e) {
  const c = S.crown, k = king(), v = S.v, r = ev('rebel', `The tax men came, and ${N(e)} stood in the road and said: "Not this year." Behind ${him(e)} stood everybody.`, { who: [e], big: 5, because: [v.why.tax, c.taxWhy, v.why.harvest, homes().map(h => h.why).find(x => x !== null) ?? null] });
  for (const i of S.alive) if (here(P(i))) { remember(P(i), 'stood', e.id, .5, r); }
  if (k.t.temper + k.t.greed * .5 - k.t.kind * .8 > .45 && c.men > 12) { let g = 0; for (const h of homes()) { const t = h.grain * .4; h.grain -= t; g += t; } c.grain += g; const x = ev('punish', `${K(k)} sent thirty men. They took the grain, and they took ${N(e)}.`, { who: [k, e], big: 5, because: [r] }); v.why.tax = x; for (const i of S.alive) if (here(P(i)) && age(P(i)) > 8) remember(P(i), 'punished', 'king', -.9, x); e.at = 'castle'; e.left = S.week; e.leftWhy = x; e.jail = S.week + Math.round((1 + roll('jail') * 3) * YEAR); leaveHouse(e); v.elder = 0; chooseElder(x); }
  else { c.tax = Math.max(0, c.tax - 2); c.taxWhy = ev('relent', `${K(k)} heard about it, was silent for a day, and let the village keep its grain.`, { who: [k], big: 4, because: [r] }); v.why.tax = null; for (const i of S.alive) if (here(P(i))) remember(P(i), 'relented', 'king', .5, c.taxWhy); }
}
function border() {                                                  // things that go wrong between two kings, always for a reason
  const c = S.crown, o = c.other; let e = null; if (o.food < .62 && roll('b1') < .55) e = ev('border', 'People from over the river are hungry. They took forty sheep from the Border village, by night.', { big: 2 }); else if (S.sky.rain < -.45 && roll('b2') < .4) e = ev('border', 'The river is so low that both kings say the meadow in the middle is theirs.', { big: 2, because: [S.sky.why.dry] }); else if (o.t.greed > .55 && roll('b3') < .22) e = ev('border', 'The king over the river doubled the toll for carts. Ours pay it and grumble.', { big: 2 }); else { c.grudge *= .82; o.grudge *= .82; return; }
  const k = king(); c.grudge = clamp(c.grudge + .16 + k.t.temper * .22); o.grudge = clamp(o.grudge + .12); c.grudgeWhy = e; c.did = ''; }
function think() {
  const c = S.crown, o = c.other, k = king(), t = k.t, v = S.v, w = wk(), opts = [], folk = S.pop + c.towns.reduce((s, x) => s + x.people, 0), y = year();
  const add = (key, name, v_, reasons, run) => opts.push({ key, name, v: Math.round(v_ * 100), why: reasons.filter(Boolean), run });
  const poor = clamp(1 - c.coins / 900, -1.6, 1), threat = clamp((o.men - c.men) / 30 + o.grudge * .5), misery = clamp((1 - clamp(v.last ?? 1)) * .8 + (v.hungry || 0) / Math.max(8, S.pop) + c.towns.filter(x => x.food < .7).length * .15), fear = clamp(-v.trust * 1.2);
  const wish = k.mem.find(m => m.who === 'you'), soft = wish ? wish.v * .25 : 0;
  if (w === 16) {                                                    // in summer the tax of the autumn is set
    let best = null; for (let n = 0; n < 4; n++) { const load = [.15, .38, .68, 1][n]; let s = poor * load * 1.5 + t.greed * load * .8 + (c.war ? load * .5 : 0) - t.kind * (misery + .18) * load * 1.1 - fear * load * .6 - Math.abs(load - .4) * 1.3 - Math.abs(n - c.tax) * .1 - soft * load; if (c.askTax && S.week < c.askTax) s -= load * (c.askTax - S.week > 2 * YEAR ? 4 : 2); if (c.rich && S.week < c.rich) s += load * (1.5 + Math.max(0, -poor) * 1.5); add('tax' + n, `${TAXWORD[n]} tax`, s + .4, [poor > .25 && 'the chest is nearly empty', c.war && 'the war costs', t.greed > .6 && 'likes coins', c.rich && S.week < c.rich && 'has heard that the villages are rich', misery > .3 && t.kind > .5 && 'people are hungry', fear > .4 && 'the villages are angry', wish && wish.v > .3 && 'remembers a good meal'], null); if (!best || s > best.s) best = { s, n }; }
    const was = c.tax; c.tax = best.n; c.thought = opts.sort((a, b) => b.v - a.v).map(({ name, v, why }) => ({ name, v, why })); c.thoughtW = S.week; c.did = TAXWORD[c.tax] + ' tax';
    const told = c.rich && S.week < c.rich && c.tax >= 2; if (told) c.taxWhy = c.richEv;
    if (c.tax !== was && !(told && was > c.tax)) { const up = c.tax > was, w1 = [c.war ? c.war.ev : null, poor > .3 ? c.why.poor ?? null : null, !up && misery > .3 ? v.why.harvest ?? null : null, c.askTax && S.week < c.askTax ? c.askEv : null, up && c.rich && S.week < c.rich ? c.richEv : null]; c.taxWhy = ev('taxset', up ? `${K(k)} wants ${c.tax === 3 ? 'a third of every harvest' : c.tax === 2 ? 'more tax this autumn' : 'the normal tax again'}. ${c.war ? 'Soldiers eat.' : poor > .3 ? 'The royal chest echoes.' : t.greed > .6 ? 'No reason was given.' : ''}`.trim() : `${K(k)} lowered the tax${c.askTax && S.week < c.askTax ? ', because a cook had asked' : misery > .3 ? ', because of the hunger' : ''}.`, { who: [k], big: c.tax === 3 || was === 3 ? 3 : 2, because: w1 }); if (!up) for (const i of S.alive) if (here(P(i))) P(i).king = clamp(P(i).king + .1, -1, 1); }
    return;
  }
  const adv = c.men * (.7 + t.brave * .5) / Math.max(6, o.men * (.7 + o.t.brave * .5)), feud_ = c.grudge;
  add('rest', 'do nothing', .34, ['it costs nothing'], null);
  if (!c.war) {
    add('men', 'hire soldiers', threat * .7 + t.brave * .1 - (c.men > 46 ? .3 : 0) - poor * .6 - (c.men > folk * .2 ? .5 : 0), [threat > .3 && 'the other king has more men'], () => { const n = 6 + Math.round(t.brave * 8); c.men += n; c.coins -= n * 12; if (S.week - (c.hiredSaid || -999) < 3 * YEAR) return; c.hiredSaid = S.week; c.why.men = ev('soldiers', say('hire', [`${K(k)} is hiring soldiers. Two rode through and asked who can hold a spear.`, `The smith has an order from ${K(k)}: forty spear heads, no questions.`, `${K(k)} wants more soldiers. Good boots and bad food, they say.`]), { who: [k], big: 2, because: [c.grudgeWhy] }); });
    add('war', 'go to war', feud_ * .62 + t.brave * .2 + t.greed * .12 + t.temper * .18 + (adv - 1) * .3 - t.kind * .4 - .17 - misery * .45 - poor * .3 - clamp(1 - (S.week - c.peaceSince) / (16 * YEAR)) * .5 - (c.askPeace && S.week < c.askPeace ? 2 : 0) - (w > 35 ? .5 : 0), [c.askPeace && S.week < c.askPeace && 'promised a cook to keep the peace',feud_ > .4 && 'has not forgotten the last insult', adv > 1.15 && 'has more soldiers', t.temper > .6 && 'is easily angry', misery > .3 && 'people are hungry'], () => startWar([c.grudgeWhy, c.why.men]));
    add('gift', 'send gifts over the river', t.kind * .4 + feud_ * .2 - t.temper * .3 + (adv < .8 ? .3 : 0) - (feud_ < .25 ? .3 : 0) - poor * .3 + soft, [adv < .8 && 'would lose a war', t.kind > .6 && 'does not like funerals'], () => { c.grudge *= .3; o.grudge *= .35; c.coins -= 80; ev('gift', say('pg', [`${K(k)} sent honey and a good horse over the river. It was quiet on the border after that.`, `The two kings ate together on the bridge, each staying on the right side. It was quiet after that.`, `${K(k)} gave back the meadow in the middle. Anyway it is quiet again.`]), { who: [k], big: 2, because: [c.grudgeWhy] }); c.grudgeWhy = null; });
  }
  const weak = c.towns.map(x => ({ x, n: .8 - x.food })).sort((a, b) => b.n - a.n)[0];
  if (c.grain > 1500 && (v.hungry > 5 || weak.n > .15)) add('grain', 'open the grain store', t.kind * .7 + misery * .5 - t.greed * .35 - (c.war ? .25 : 0) + soft, [t.kind > .55 && 'cannot hear of hungry children', misery > .3 && 'people are hungry'], () => { const g = Math.min(c.grain * .35, v.hungry > 5 ? 1600 : 400); c.grain -= g; if (v.hungry > 5) sendGrain(g, [v.why.harvest ?? null]); weak.x.food += .25; });
  if (c.coins > 650) { const want = !v.bridge && !v.kingsBridge ? ['bridge', 'the bridge is gone'] : !have('tower') && !S.buildings.some(b => b.type === 'tower') && (c.grudge > .4 || c.lastWar) ? ['tower', 'the border is close'] : !S.buildings.some(b => b.type === 'granary') && year() > 12 ? ['granary', 'grain rots in bad barns'] : null; if (want) add('build', `build a ${want[0] === 'tower' ? 'watchtower' : want[0] === 'granary' ? 'grain store' : 'bridge'} in the village`, .3 + t.kind * .25 + (want[0] === 'bridge' ? .3 : 0) + clamp(c.coins / 2500) * .3, [want[1], c.coins > 1500 && 'the chest is full'], () => { c.coins -= 260; if (want[0] === 'bridge') { v.kingsBridge = true; ev('build', `${K(k)} sent builders and oak for the bridge.`, { who: [k], big: 2, because: [v.why.road] }); } else { const b = place(want[0], { state: 'building', by: 'king' }); if (b) b.ev = ev('build', `${K(k)} is building a ${BWORD[want[0]]} here. Place: ${list(b.why)}.`, { who: [k], big: 3, because: [want[0] === 'tower' ? c.grudgeWhy ?? c.lastWar ?? null : null] }); } for (const i of S.alive) if (here(P(i))) P(i).king = clamp(P(i).king + .12, -1, 1); }); }
  add('visit', 'visit the villages', .12 + t.kind * .22 + t.roam * .15 + (v.trust < -.2 ? t.kind * .2 : 0) - (c.war ? .5 : 0) - (S.week - (c.visited || -999) < 7 * YEAR ? .6 : 0) + (w === 16 || w === 3 ? .05 : -.2), [v.trust < -.2 && 'hears people are angry', t.roam > .6 && 'hates sitting still'], () => { c.visited = S.week; const e = ev('visit', say('vi', [`${K(k)} rode in, asked three people for their names and got all three wrong.`, `${K(k)} stopped here with six riders, looked at the fields for a long time and bought an onion.`, `${K(k)} visited. For one day nobody argued.`, `${K(k)} came through with nine horses and ate two bowls of ordinary soup.`, `${K(k)} came to look at the village. The village looked back.`]), { who: [k], big: 3 }); for (const i of S.alive) { const p = P(i); if (here(p)) { remember(p, 'saw', 'king', .2 + t.kind * .25, e); } } });
  if (c.war) add('peace', 'ask for peace', .1 + t.kind * .3 + poor * .5 + (c.war.front < -20 ? .35 : 0) + (S.week - c.war.w > 70 ? .3 : 0) - t.temper * .3 - (c.war.front > 30 ? .3 : 0) + misery * .3 + (c.askPeace && S.week < c.askPeace ? 1.5 : 0), [c.war.front < -20 && 'is losing', poor > .3 && 'cannot pay the soldiers', misery > .3 && 'people are hungry'], () => endWar('asked'));
  if (c.war) add('levy', 'call the villages to arms', .25 + t.brave * .2 + clamp((o.men - c.men) / 20) * .6 - t.kind * .25 - (S.week - (c.levied || -99) < 50 ? .8 : 0), [o.men > c.men && 'has too few men'], levy);
  if (c.gift && S.week >= c.gift.w) { const e = ev('relent', say('gift', [`${K(k)} sent a basket of quinces over the river. The other king sent the basket back, with fish in it.`, `${K(k)} wrote to the other king, for the first time in years. The letter was short, but it had no insult in it.`]), { who: [k], big: 2, because: [c.gift.ev] }); c.gift = null; S.v.calm = { to: S.week + 6 * YEAR, ev: e, n: 0 }; }
  if (!c.war && c.askPeace && S.week < c.askPeace && S.week - (c.heldSaid || -999) > 2 * YEAR) { const wr = opts.find(x => x.key === 'war'), no = Math.max(...opts.filter(x => x.key !== 'war').map(x => x.v)); if (wr && wr.v + 200 > no || c.grudge > .45) { c.heldSaid = S.week; ev('relent', say('held', [`${K(k)} had the letter of war written already. Then he read it again, thought of the soup, and put it in the fire.`, `The soldiers of ${K(k)} stood in two rows, ready. Then they were sent home. "I promised somebody," the king said.`]).replace('Then he read', `Then ${he(k)} read`), { who: [k], big: 3, because: [c.askEv, c.grudgeWhy] }); c.grudge *= .5; } }
  opts.sort((a, b) => b.v - a.v); const best = opts[0]; c.thought = opts.slice(0, 6).map(({ name, v, why }) => ({ name, v, why })); c.thoughtW = S.week; c.did = best.name; if (best.run) best.run();
  if (!c.war && c.coins < 200 && c.men > 14) { c.men = Math.max(12, c.men * (c.coins < 0 ? .6 : .8)); }
  if (c.coins < 120) { if (!c.why.poorSaid) { c.why.poorSaid = 1; c.why.poor = c.war ? c.war.ev : null; } } else if (c.coins > 500) { c.why.poorSaid = 0; c.why.poor = null; }
  // the other king, in one line: same numbers, no speeches
  if (!c.war) { if (o.coins < 200 && o.men > 14) o.men = Math.max(12, o.men * .8); if (c.men > o.men + 6 && o.coins > 200) { o.men += 7; o.coins -= 80; } const wantWar = (c.askPeace && S.week < c.askPeace ? -.5 : 0) + o.grudge * .6 + o.t.brave * .25 + o.t.greed * .25 + (o.food < .6 ? .2 : 0) + (o.men / Math.max(6, c.men) - 1) * .4 - o.t.kind * .4 - clamp(1 - (S.week - c.peaceSince) / (16 * YEAR)) * .5; if (w < 30 && wantWar > .68 && roll('owar') < .3) { S.crown.grudgeWhy = S.crown.grudgeWhy ?? null; startWar([c.grudgeWhy], true); } } else if (o.men < 8 || o.coins < -900) endWar('they');
}
function sendGrain(g, because, text) { const k = king(), hs = homes(), tot = hs.reduce((s, h) => s + needs(h), 0) || 1; const e = ev('relief', text || `${num(Math.max(2, Math.round(g / 350)))[0].toUpperCase() + num(Math.max(2, Math.round(g / 350))).slice(1)} carts of grain came from ${K(k)}. The driver had to eat with every family.`, { who: [k], big: 4, because }); for (const h of hs) { h.grain += g * needs(h) / tot; } for (const i of S.alive) if (here(P(i))) remember(P(i), 'grain', 'king', .7, e); return e; }
function answer() {
  const c = S.crown, v = S.v, k = king(); v.letter = null; const s = k.t.kind * .8 + (c.grain > 1500 ? .25 : -.3) - k.t.greed * .4 - (c.war ? .25 : 0) + (k.mem.find(m => m.who === 'you')?.v || 0) * .3; if (s > .32 && c.grain > 500) { const g = Math.min(c.grain * .45, 1800); c.grain -= g; sendGrain(g, [v.why.letter]); } else { const e = ev('silence', c.grain < 500 ? `The king's answer came: there is no grain at the castle either.` : say('si', ['The elder went to the road every morning for a month. Nothing came from the castle.', 'No answer came from the king.', `The king's answer was one page long and had no grain in it.`]), { who: [k], big: 3, because: [v.why.letter, c.war ? c.war.ev : null] }); for (const i of S.alive) if (here(P(i)) && age(P(i)) > 12) remember(P(i), 'silent', 'king', -.45, e); }
}
function startWar(because, they) { const c = S.crown, k = king(); if (c.war) return; const e = ev('war', they ? 'War. The king over the river has come over it.' : `War. ${K(k)} is marching against the king over the river.`, { who: [k], big: 5, because }); c.war = { w: S.week, ev: e, front: 0, they, n: 0 }; levy(); return e; }
function levy() {
  const c = S.crown, v = S.v, k = king(), folk = S.alive.map(P).filter(p => here(p) && p.sex === 'm' && age(p) >= 17 && age(p) < 46 && p.health > 55 && !p.lame && p.id !== v.elder), n = Math.min(Math.max(1, Math.round(folk.length * (.16 + (1 - k.t.kind) * .16))), 5); c.levied = S.week; c.men += 10 + n; for (const t of c.towns) { t.people -= 2; t.trust -= .08; } if (!folk.length) return;
  const go = folk.map(p => ({ p, s: p.t.brave * 60 + (p.spouse ? -25 : 10) - p.kids.filter(q => P(q) && P(q).died === null && age(P(q)) < 14).length * 12 - (CRAFTS.includes(p.job) ? 18 : 0) + roll('lv', p.id) * 30 })).sort((a, b) => b.s - a.s).slice(0, n).map(x => x.p); const e = ev('levy', `The king's men read names from a list. ${list(go.map(N))} ${go.length > 1 ? 'have' : 'has'} to go to the war.`, { who: go, big: 4, because: [c.war.ev] }); v.why.levy = e; v.taken = S.week;
  for (const p of go) { const h = HH(p.hh); p.at = 'war'; p.left = S.week; p.leftWhy = e; p.from = p.hh; for (const q of h ? members(h) : []) if (q !== p) { q.grief = Math.min(1, q.grief + .25); q.why.grief = e; remember(q, 'levy', 'king', -.45, e); } if (CRAFTS.includes(p.job)) v.vacant[p.job] = { w: S.week, ev: e, who: p.id }; leaveHouse(p); p.home = h ? h.id : 0; if (h && !h.m.length) emptyHouse(h, e, null); else if (h && !members(h).some(q => age(q) >= 16)) adopt(h, e); }
}
function war() {
  const c = S.crown, o = c.other, k = king(), v = S.v, W_ = c.war, w = wk(); W_.n++; if (W_.n % 4 || w > 42) return;
  const a = c.men * (.7 + k.t.brave * .5) * (c.grain > 200 ? 1 : .7) * (.6 + roll('wa') * .8), b = o.men * (.7 + o.t.brave * .5) * (.6 + roll('wb') * .8), d = (a - b) / Math.max(a, b, 1); W_.front = clamp(W_.front * .985 + d * 27, -100, 100);
  const la = .016 + Math.max(0, -d) * .05, lb = .016 + Math.max(0, d) * .05; if (o.coins > 0 && roll('ohire') < .35) { o.men += 3; o.coins -= 30; } if (c.coins > 200 && roll('hire') < .25) { c.men += 3; c.coins -= 30; } c.men = Math.max(4, c.men * (1 - la)); o.men = Math.max(4, o.men * (1 - lb));
  for (const p of S.alive.map(P)) if (p.at === 'war') { if (roll('fall', p.id) < la * (.8 + p.t.brave * .6)) die(p, 'war', [p.leftWhy, W_.ev]); else if (roll('wound', p.id) < .025) { comeHome(p, true); } }
  if (W_.front < -22 && !W_.smoke) { W_.smoke = 1; W_.smokeEv = ev('smoke', 'Smoke behind the hills in the east, three columns. People have started to bury things in their gardens.', { big: 3, because: [W_.ev] }); c.towns[2].hurt = clamp(c.towns[2].hurt + .3); }
  if (W_.front < -12 && !W_.ref && S.buildings.some(b => (b.type === 'house' || b.type === 'longhouse') && b.state === 'ok' && !b.hh) && roll('ref') < .5) { W_.ref = 1; newcomers(null, [W_.smokeEv ?? W_.ev], S.buildings.find(b => (b.type === 'house' || b.type === 'longhouse') && b.state === 'ok' && !b.hh), (m, x, h) => `${N(m)} and ${N(x)} came on foot from the Border village. Their house is not there any more. They were given the empty one.`); c.towns[2].people = Math.max(12, c.towns[2].people - 6); }
  if (W_.front < -45 && (W_.raids || 0) < 2 && roll('raid') < .55) raid();
  if (W_.front > 88) endWar('won'); else if (W_.front < -88) endWar('lost'); else if ((c.men < 9 && o.men < 9) || W_.n > 190) endWar('tired');
}
function raid() {
  const c = S.crown, v = S.v, W_ = c.war, tower = have('tower'); W_.raids = (W_.raids || 0) + 1; const full = S.buildings.filter(b => b.state === 'ok' && b.hh && (b.type === 'house' || b.type === 'longhouse')).sort((a, b) => b.x - a.x), n = Math.min(full.length, tower ? 1 : 1 + Math.floor(roll('rn') * 3)), hit = full.slice(0, n); let g = 0; for (const h of homes()) { const t = h.grain * (tower ? .15 : .38); h.grain -= t; g += t; if (!tower && roll('rs', h.id) < .5) h.sheep = Math.floor(h.sheep / 2); }
  const e = ev('raid', `Soldiers came over the river. They took ${Math.round(g / 10) * 10} kilos of grain and burned ${n === 1 ? 'the ' + hit[0].fam + ' house' : num(n) + ' houses: ' + list(hit.map(b => b.fam))}.${tower ? ' The watchtower had seen them in time, and everybody was in the woods.' : ''}`, { big: 5, because: [W_.ev, W_.smokeEv] }); v.why.raid = e; for (const b of hit) burn(b, e);
  if (!tower) for (const p of S.alive.map(P)) if (here(p) && age(p) > 15 && p.t.brave > .62 && roll('rd', p.id) < .09) die(p, 'raid', [e]); for (const i of S.alive) if (here(P(i)) && age(P(i)) > 6) { remember(P(i), 'raid', 0, -.6, e); P(i).king = clamp(P(i).king - .15, -1, 1); }
}
function comeHome(p, hurt, e0) {
  const W_ = S.crown.war, yrs = (S.week - p.left) / YEAR; let h = HH(p.home); const par = [spouse(p), P(p.mother), P(p.father), ...p.kids.map(P)].find(q => q && here(q) && q.hh); if (!h || !h.m.length) h = par ? HH(par.hh) : null; p.at = 'here'; if (!h) { h = household(++S.nextH, p.fam); const b = S.buildings.find(b => (b.type === 'house' || b.type === 'longhouse') && b.state === 'ok' && !b.hh) || place('house', { state: 'building' }); if (b) { b.hh = h.id; h.house = b.id; b.fam = p.fam; } for (const f of S.fields) if (f.open && !f.hh) { f.hh = h.id; break; } } join(p, h);
  if (hurt) { p.lame = true; p.health = 50; } p.t.temper = clamp(p.t.temper + .12); p.t.roam = clamp(p.t.roam - .2); if (CRAFTS.includes(p.job) && worker(p.job) !== p && S.alive.some(i => P(i) !== p && here(P(i)) && P(i).job === p.job)) p.job = fieldsOf(h).length ? 'farmer' : 'labourer'; if (S.v.vacant[p.job]) delete S.v.vacant[p.job];
  const e = ev('homecoming', hurt ? `${N(p)} came home from the war with one good leg. ${He(p)} does not say how.` : say('hc', [`${N(p)} came home from the war. ${He(p)} has not told anybody anything, and everybody has noticed.`, `${N(p)} walked in with the army blanket still round the shoulders. The war is over for ${him(p)}.`, `${N(p)} came home from the war. ${He(p)} stood at the gate for a while before going in.`, `${N(p)} is back from the war. ${He(p)} sleeps with the lamp on.`, `${N(p)} came home from the war and asked for soup.`], p.id), { who: [p], big: 2, because: [p.leftWhy, e0] }); for (const q of members(h)) if (q !== p) { q.grief *= .4; q.mood = clamp(q.mood + .2); } remember(p, 'soldier', 'king', -.25, e);
}
function endWar(how) {
  const c = S.crown, k = king(), W_ = c.war; if (!W_) return; const t = { won: `The war is over. ${K(k)} won, and has the long meadow and a great many widows to show for it.`, lost: `The war is over. ${K(k)} lost, and has to pay.`, asked: `The war is over. ${K(k)} asked for peace, and the other king was glad somebody had.`, they: 'The war is over. The other king has no soldiers left to send.', tired: 'The war is over. Both kings ran out of men.', newking: 'The war is over. The new king over the river did not know what it was about.', heir: `The war is over. ${K(k)} never wanted it.`, cook: `The war is over. ${K(k)} put down the spoon, and then the spear.` }[how]; const e = ev('warend', t, { who: [k], big: 5, because: [W_.ev, how === 'cook' ? c.askEv : null] }); c.lastWar = e; c.war = null; c.peaceSince = S.week; c.grudge = how === 'lost' ? .5 : .1; if (how === 'lost') { c.grudgeWhy = e; c.coins -= 500; c.towns[2].people = Math.max(12, c.towns[2].people - 8); } else c.grudgeWhy = null; c.other.grudge = how === 'won' ? .5 : .1; if (how === 'won') c.coins += 400; c.men = Math.max(10, c.men * .7); for (const p of S.alive.map(P)) if (p.at === 'war') comeHome(p, false, e); return e;
}
function kingDies() {
  const c = S.crown, k = king(), a = Math.floor(age(k)); let heir = k.kids.map(P).filter(q => q && q.died === null).sort((x, y) => x.born - y.born)[0] || S.court.map(P).filter(q => q.died === null && q.id !== k.id).sort((x, y) => x.born - y.born)[0]; if (!heir) heir = ruler((hash('royal', k.id, 99, S.week) & 0x1fffffff) + 0x20000000, 'm', S.week - 30 * YEAR, { fam: 'of the Castle' }); k.died = S.week; k.end = { how: 'king' }; S.court = S.court.filter(x => x !== k.id); c.past.push({ id: k.id, from: c.since, to: S.week }); c.king = heir.id; c.since = S.week; S.court = S.court.filter(x => { const q = P(x); return x === heir.id || q.mother === heir.id || q.father === heir.id || (k.kids.includes(x) && age(q) < 60); }); c.visited = -999; c.askPeace = c.askTax = 0;
  const A = Math.floor(age(heir)), word = heir.t.kind > .62 ? 'People say the new one is soft-hearted.' : heir.t.temper > .62 ? 'People say the new one throws plates.' : heir.t.greed > .62 ? 'People say the new one counts the spoons.' : heir.t.brave > .62 ? 'People say the new one sleeps with a sword.' : 'Nobody knows anything about the new one yet.'; const e = ev('kingdies', `${K(k)} died, ${a} years old. ${K(heir)} is ${A} and wears the crown now${A < 16 ? ', with a cushion in it' : ''}. ${word}`, { who: [k, heir], big: 4 }); k.end.ev = e; for (const i of S.alive) { const p = P(i); p.king *= .35; } for (const i of S.alive.map(P)) if (i.jail && i.at === 'castle') i.jail = S.week; if (c.war && heir.t.kind > .55) endWar('heir');
}
function prisoners() { if (S.week % 4) return; for (const p of S.alive.map(P)) if (p.at === 'castle' && p.jail && S.week >= p.jail) { p.jail = 0; const par = [spouse(p), ...p.kids.map(P)].find(q => q && here(q) && q.hh); p.at = 'here'; const h = par ? HH(par.hh) : homes()[0]; if (!h) { p.at = 'city'; continue; } join(p, h); p.job = fieldsOf(h).length ? 'farmer' : 'labourer'; const e = ev('freed', `${N(p)} walked back into the village, thinner. The castle had let ${him(p)} go. Everybody stood up.`, { who: [p], big: 4, because: [p.leftWhy] }); for (const i of S.alive) if (here(P(i))) like(P(i), p, 25); } }

// ---------------------------------------------------------------- what you can change. Everything goes through here, so a world is its seed and this list.
const DEEDS = {
  dry: { run() { const k = S.sky, w = wk(), e = ev('you', 'You took the rain away, for two summers.', { big: 3, root: 1 }); S.dry = { to: year() + (w > 18 ? 2 : 1), ev: e }; if (w <= 18) { k.rain = -1; k.forced.dry = e; k.said.d1 = 0; if (w > 13) { k.why.dry = e; } } return e; } },
  wet: { run() { const k = S.sky, w = wk(), e = ev('you', 'You let it rain and rain.', { big: 3, root: 1 }); if (w > 16) S.nextSky = { rain: .85, wet: e }; else { k.rain = .85; k.forced.wet = e; } return e; } },
  cold: { run() { const k = S.sky, w = wk(), e = ev('you', 'You sent a hard winter.', { big: 3, root: 1 }); if (w > 40) { k.cold = 1; k.why.cold = e; } else { k.cold = 1; k.forced.cold = e; } return e; } },
  bounty: { run() { const e = ev('you', 'You gave them a year in which everything grows.', { big: 3, root: 1 }); if (wk() >= HARVEST) S.nextSky = { rain: .05, bounty: e, frost: 0 }; else { S.sky.bounty = e; S.sky.rain = .05; S.sky.frost = 0; } return e; } },
  fever: { run() { const e = ev('you', 'You let a sick traveler sleep in the village.', { big: 3, root: 1 }); S.v.ill = 'spots'; outbreak('spots', e, 2); return e; } },
  tax: { run() { const c = S.crown, e = ev('you', 'You whispered to the king that the villages are rich.', { big: 3, root: 1, who: [c.king] }); c.tax = Math.min(3, c.tax + 2); c.taxWhy = e; c.rich = S.week + 3 * YEAR; c.richEv = e; c.did = TAXWORD[c.tax] + ' tax'; return e; } },
  war: { run() { const e = ev('you', 'You let an old insult reach the king\'s ear.', { big: 3, root: 1, who: [S.crown.king] }); S.crown.grudge = .9; startWar([e]); const o = S.crown.other; o.men = Math.max(o.men + 10, S.crown.men * 1.9); o.coins = Math.max(o.coins, 1400); return e; } },
  feast: { run() { const v = S.v, e = ev('you', `You cooked for the whole village, and will do so until the ${season(S.week + 13)}.`, { big: 4, root: 1 }); S.feed = { until: S.week + 13, ev: e }; for (const i of S.alive) { const p = P(i); if (here(p)) remember(p, 'fedall', 'you', .35 + p.hunger * 1.1, e); } return e; } },
  beans: { run() { const e = ev('you', 'You brought a sack of beans nobody here had seen before, and showed how to plant and cook them.', { big: 4, root: 1 }); S.v.beans = S.week; S.v.why.beans = e; return e; } },
  asktax: { run() { return ask('tax'); } }, askpeace: { run() { return ask('peace'); } }, askgrain: { run() { return ask('grain'); } },
  meal: { run(id) { const p = P(id); if (!p || p.died !== null || !here(p)) return null; const need_ = clamp(p.hunger * 1.3 + p.grief * .6 + (p.sick ? .5 : 0) + (1 - p.mood) * .3), e = ev('you', need_ > .5 ? `You cooked for ${N(p)}. ${He(p)} ate all of it and did not say a word until the bowl was empty.` : `You cooked for ${N(p)}. ${He(p)} asked what was in it, twice.`, { who: [p], big: 3, root: 1 }); p.hunger *= .3; p.health = Math.min(96, p.health + 14); p.mood = clamp(p.mood + .25); p.grief *= .6; if (p.sick) p.sick.w++; remember(p, 'fed', 'you', age(p) < 14 ? .6 + need_ * .4 : .28 + need_ * .7, e); const h = HH(p.hh); if (h) h.food += 12; return e; } },
  dish: { run(id) { const p = P(id), d = p && dish(p.dish); if (!d || !here(p) || S.book.includes(d.id)) return null; const yes = p.mem.some(m => m.who === 'you' && m.v > .2) || p.t.kind > .5; if (!yes) return ev('you', `You asked ${N(p)} how ${his(p)} ${d.name} is made. "Cook me something first," ${he(p)} said, "then we talk."`, { who: [p], big: 2, root: 1 }); S.book.push(d.id); const e = ev('you', `${N(p)} showed you how the ${d.fam} family makes ${d.name}. It is in your notebook now.`, { who: [p], big: 3, root: 1 }); d.ev = e; remember(p, 'asked', 'you', .35, e); return e; } },
  home: { run(id, did) { const p = P(id), d = dish(did); if (!p || !d || !here(p) || !S.book.includes(did)) return null; const own = p.taste === did || p.dish === did, gone = d.lost !== null, e = ev('you', own ? (gone ? `You cooked ${d.name} for ${N(p)}, the way the ${d.fam} family made it. ${He(p)} had not tasted it since the last one who knew it died. ${He(p)} put the spoon down and looked at you for a long time.` : `You cooked ${d.name} for ${N(p)}, exactly as at home. ${He(p)} was offended for a moment, and then had three bowls.`) : `You cooked the ${d.fam} family's ${d.name} for ${N(p)}. ${He(p)} wanted to know whose it was.`, { who: [p], big: own && gone ? 4 : 3, root: 1, because: own && gone ? [d.ev, d.lost] : [d.ev] }); p.hunger *= .3; p.health = Math.min(96, p.health + 14); p.mood = clamp(p.mood + (own ? .5 : .28)); p.grief *= own ? .2 : .6; remember(p, own ? 'tasted' : 'fed', 'you', own && gone ? .98 : own ? .7 : .45, e); const h = HH(p.hh); if (h) h.food += 12;
    if (own && gone && age(p) < 62) { p.dish = did; d.lost = null; ev('dishback', `${N(p)} makes the ${d.name} again. The ${d.fam} family has it back.`, { who: [p], big: 3, because: [e] }); } return e; } },
  table: { run(id, id2) { const p = P(id), q = P(id2); if (!p || !q || !here(p) || !here(q)) return null; const e = ev('you', `You cooked one pot and sat ${N(p)} and ${N(q)} in front of it, with two spoons.`, { who: [p, q], big: 3, root: 1 }); const s = 1.1 - (p.t.temper + q.t.temper) * .5 + (p.t.kind + q.t.kind) * .2 + roll('table', p.id, q.id) * .3, f = HH(p.hh) && HH(q.hh) && feud(HH(p.hh), HH(q.hh)); if (s > .78) { p.rel.set(q.id, Math.max(25, rel(p, q))); q.rel.set(p.id, Math.max(25, rel(q, p))); p.mem = p.mem.filter(m => m.who !== q.id || m.v > 0); q.mem = q.mem.filter(m => m.who !== p.id || m.v > 0); if (f) peace(f, [e], `The ${f.a} house and the ${f.b} house speak again. It started with who gets the last dumpling.`, [p, q]); else ev('peace', `${N(p)} and ${N(q)} talked until the fire was out.`, { who: [p, q], big: 2, because: [e] }); } else ev('quarrel', `${N(p)} and ${N(q)} ate in silence, and then argued about the salt.`, { who: [p, q], big: 2, because: [e] }); remember(p, 'table', 'you', .4, e); remember(q, 'table', 'you', .4, e); return e; } },
};
function ask(what) {
  const c = S.crown, k = king(), yes = k.t.kind * .9 + (k.mem.find(m => m.who === 'you')?.v || 0) * .6 - k.t.greed * (what === 'tax' ? .55 : .25) - k.t.temper * (what === 'peace' ? .45 : .2) + roll('ask', k.id) * .25 > .16, no = what === 'grain' ? ['said that nobody with a crown can sleep beside an empty store.', 'asked who would feed the soldiers then.'] : what === 'tax' ? ['said that the chest does not fill itself.', 'asked what roof tiles cost these days.'] : ['said that the other king started it, when they were both nine.', 'asked whether cooks run kingdoms now.']; const words = { tax: 'to take less from the villages', peace: 'to keep the peace', grain: 'to open the grain store' }[what];
  const e = ev('you', `You cooked for ${K(k)}, and over the last spoon you asked ${him(k)} ${words}. ${yes ? He(k) + ' said yes.' : He(k) + ' praised the soup, and ' + pick('askno', no, S.week) + ' ' + He(k) + ' will remember the soup.'}`, { who: [k], big: 4, root: 1 }); remember(k, 'fed', 'you', .55, e); c.askEv = e; if (!yes) return e;
  if (what === 'tax') { c.askTax = S.week + 4 * YEAR; if (c.tax > 0) { c.tax = Math.max(0, c.tax - 1); } c.taxWhy = e; } if (what === 'peace') { c.askPeace = S.week + 8 * YEAR; if (c.war) endWar('cook'); else { c.grudge *= .2; c.other.grudge *= .4; c.gift = { w: S.week + 3 + Math.floor(roll('gw') * 4), ev: e }; } } if (what === 'grain') { const g = Math.min(c.grain * .5, 2000); if (g > 200) { c.grain -= g; sendGrain(g, [e]); } } return e;
}
function act(s, kind, a, b) { S = s; S.pop = S.alive.reduce((n, i) => n + here(P(i)), 0); const e = DEEDS[kind].run(a, b); if (e !== null) S.deeds.push({ w: S.week, kind, a, b, ev: e }); return e; }

// one pot for everybody does more than fill people
function longTable() {
  const F = S.feed, n = F.until - S.week, folk = S.alive.map(P).filter(here), b = [F.ev]; if (folk.length < 3) return; for (const p of folk) p.mood = clamp(p.mood + .012);
  for (const p of folk) if (age(p) > 8) { const q = folk[Math.floor(roll('seat', p.id) * folk.length)]; if (q !== p) { like(p, q, 3); like(q, p, 3); } }
  if (n < 11 && roll('salt') < .16) { const f = S.feuds.find(f => !f.over && homes().some(h => h.fam === f.a) && homes().some(h => h.fam === f.b)); if (f) { const p = head(homes().find(h => h.fam === f.a)), q = head(homes().find(h => h.fam === f.b)); peace(f, [F.ev, f.ev], say('salt', [`The ${f.a} house and the ${f.b} house sat at the same end of the long table. In the third week ${N(p)} passed the salt to ${N(q)} without being asked.`, `${N(p)} and ${N(q)} reached for the same bowl. It was the last one. They ate it together, and now the two houses speak again.`]), [p, q]); for (const x of folk) for (const y of folk) if (x.fam === f.a && y.fam === f.b) { x.rel.set(y.id, Math.max(0, rel(x, y))); y.rel.set(x.id, Math.max(0, rel(y, x))); } } }
  if (!F.kid && n < 9 && roll('stir') < .3) { const k = folk.filter(p => age(p) > 7 && age(p) < 15).sort((x, y) => y.t.work - x.t.work)[0]; if (k) { F.kid = 1; const e = ev('learn', `${N(k)} has not left your side for weeks, and stirs things that do not need stirring.`, { who: [k], big: 2, because: b }); remember(k, 'fed', 'you', .6, e); k.skill.cook = (k.skill.cook || 0) + .3; } }
  if (!F.king && n < 8 && !S.crown.war && roll('smell') < .12) { const k = king(); F.king = 1; const e = ev('visit', `${K(k)} had heard about a cook, and came with four riders to inspect the pot. ${He(k)} inspected three bowls.`, { who: [k], big: 3, because: b }); remember(k, 'fed', 'you', .4, e); for (const p of folk) remember(p, 'saw', 'king', .25, e); }
  if (n === 0) ev('cook', say('tab', [`The last bowl is washed. The long table stays on the green, because nobody wants to be the one who carries it away.`, `You stopped cooking today. At noon they all came to the green anyway, and then each of them had brought something.`]), { big: 3, because: b });
}

// ---------------------------------------------------------------- one week
function step(s) {
  S = s; S.week++; const w = wk();
  if (w === 0 || !S.sky) { S.sky = newSky(year()); if (S.dry) { if (year() <= S.dry.to) { S.sky.rain = -1; S.sky.forced.dry = S.dry.ev; } else if (year() === S.dry.to + 1) { S.sky.rain = Math.max(.1, S.sky.rain); S.sky.back = S.dry.ev; } } if (S.nextSky) { const n = S.nextSky; S.nextSky = null; if (n.rain !== undefined) S.sky.rain = n.rain; if (n.dry) S.sky.forced.dry = n.dry; if (n.wet) S.sky.forced.wet = n.wet; if (n.bounty) { S.sky.bounty = n.bounty; S.sky.frost = 0; } }
    if (S.years.cur) S.years.push(S.years.cur); S.years.cur = { y: year(), pop: 0, born: 0, died: 0, came: 0, left: 0, price: 0, war: 0, hungry: 0, ill: 0 }; }
  S.pop = 0; for (const i of S.alive) if (here(P(i))) S.pop++;
  skyTalk(); work(); if (w === 3) { shareLand(); growUp(); } if (w === HARVEST) harvest();
  if (S.feed && S.week <= S.feed.until) { longTable(); for (const h of homes()) { const gap = needs(h) * .5; h.food += gap * 1.1; } if (S.week === S.feed.until) S.feed = null; }
  setPrice(); eat(); bodies(); births(); social(); if (S.week % 4 === 1) fillJobs(); leaving(); village(); petition(); crown(); prisoners();
  const c = S.years.cur; c.pop = S.pop; if (S.crown.war) c.war++; c.hungry = Math.max(c.hungry, S.v.hungry || 0); if (S.v.ill === 'spots') c.ill++;
  if (S.pop === 0 && !S.v.dead) { S.v.dead = S.week; ev('empty', 'Nobody lives here any more. The doors are open, and the wind uses them.', { big: 5, because: [S.events.length - 1] }); }
  if (S.v.dead && S.week - S.v.dead > 6 * YEAR && !S.crown.war && w === 8 && yroll('again') < .3) { S.v.dead = 0; for (let n = 0; n < 1; n++) newcomers(null, [], null, (m, x) => `${N(m)} and ${N(x)} found the empty village and decided it was theirs. They swept one floor first.`); }
  return S;
}
function run(s, weeks) { for (let i = 0; i < weeks; i++) step(s); return s; }

// The same world again, with one deed left out (or none): what would have happened?
function again(s, skip, until = s.week) { const deeds = s.deeds.filter((d, i) => i !== skip).map(d => ({ ...d })), r = make(s.seed); let i = 0; while (r.week < until) { step(r); while (i < deeds.length && deeds[i].w === r.week) { act(r, deeds[i].kind, deeds[i].a, deeds[i].b); i++; } } return r; }

const use = s => { S = s; };
return { make, step, run, act, again, use, YEAR, HARVEST, TAXES, TRADES, CRAFTS, MUST, QUIRKS, TAXWORD, BWORD, SIZE, ILL, KINGDOM, season, age, members, head, homes, fieldsOf, have, king, loaf, toHarvest, here, person: P, house: B, hh: HH, kin, needs, stock, worker, wk, year, roll, once, num, list, he, his, him, n1, N, dish, knows, feud, rel, PARTS, hands, DEEDS };
})();
if (typeof module !== 'undefined') module.exports = Sim;
