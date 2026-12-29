import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

self.createImageBitmap = undefined;               // pictures then load as plain images, which every host allows
const $ = i => document.getElementById(i);
const canvas = $('c');
const q = new URLSearchParams(location.search);
const touch = matchMedia('(pointer:coarse)').matches;
const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, preserveDrawingBuffer: q.has('shot') });
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;
renderer.toneMapping = THREE.NoToneMapping;       // the last pass does it
renderer.outputColorSpace = THREE.LinearSRGBColorSpace;
renderer.autoClear = false;

const scene = new THREE.Scene();
const cam = new THREE.PerspectiveCamera(38, 1, .05, 80);
const orbit = new OrbitControls(cam, canvas);
orbit.enableDamping = true;
orbit.minDistance = .35;
orbit.maxDistance = 24;
orbit.maxPolarAngle = 1.62;

// ------------------------------------------------------------ light
const sun = new THREE.DirectionalLight(0xffffff, 3);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -4, right: 4, top: 4, bottom: -4, near: 1, far: 22 });
sun.shadow.bias = -.0006;
sun.shadow.normalBias = .012;
const sky = new THREE.HemisphereLight(0xffffff, 0x554433, 1);
const back = new THREE.DirectionalLight(0xffffff, .8);
back.position.set(4, 4, -6);
scene.add(sun, sky, back);
const lamps = [];
for (const [x, z] of [[-.78, .63], [.78, .63], [-.78, -.63], [.78, -.63]]) {
  const l = new THREE.PointLight(0xffcb92, 0, 6, 1.5);
  l.position.set(x, 2.1, z);
  l.name = 'lamp';
  if (x * z > 0) {                               // two lanterns across from each other throw the shadows at night
    l.castShadow = true;
    l.shadow.mapSize.set(1024, 1024);
    l.shadow.camera.near = .16;                  // starts outside the lantern's own frame
    l.shadow.bias = -.002;
    l.shadow.normalBias = .02;
  }
  lamps.push(l);
  scene.add(l);
}
const fire = new THREE.PointLight(0xff8138, 0, 1.12, 1.6);      // short reach: it must not shine through the counter onto the ground
fire.position.set(.98, 1.09, .55);
const fire2 = fire.clone();
fire2.position.z = -.55;
scene.add(fire, fire2);
const camp = new THREE.PointLight(0xff8f45, 0, 14, 1.3);         // the campfire in front of the cart, as in the game
camp.position.set(2.2, 1.5, 4.8);
scene.add(camp);

const MOOD = {
  day: { top: 0x8fb4bd, low: 0xe9dcb8, ground: 0x7d6b4a, sun: 0xfff0d6, si: 3.0, from: [-5, 7.5, 6], sky: 0xbfd6dc, gr: 0x7a6242, hi: 1.25, back: 0xffe9c8, bi: .9, lamp: .35, fire: .22, camp: 0, glow: 1.5, ex: 1.0, ink: [.085, .045, .04] },
  night: { top: 0x14262b, low: 0x2a4045, ground: 0x4a3c30, sun: 0x8fb6c2, si: 1.0, from: [-5, 4.4, 7.5], sky: 0x8a9698, gr: 0x5a4634, hi: .95, back: 0x7f9fc0, bi: .45, lamp: 2.0, lamp2: .8, fire: .55, camp: 9, glow: 1.0, ex: 1.25, ink: [.022, .016, .018] },
};
// sky dome and ground share one small shader so the horizon melts away
const domeU = { top: { value: new THREE.Color() }, low: { value: new THREE.Color() } };
const dome = new THREE.Mesh(new THREE.SphereGeometry(40, 32, 16), new THREE.ShaderMaterial({
  side: THREE.BackSide, depthWrite: false, uniforms: domeU,
  vertexShader: 'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 top,low;varying vec3 p;void main(){float h=clamp(normalize(p).y*1.6+.02,0.,1.);gl_FragColor=vec4(mix(low,top,pow(h,.7)),1.);}',
}));
scene.add(dome);

function paintGround() {
  const n = 2048, c = document.createElement('canvas');
  c.width = c.height = n;
  const x = c.getContext('2d');
  let s = 9;
  const r = () => (s = (s * 16807) % 2147483647) / 2147483647;
  x.fillStyle = '#8a7350';
  x.fillRect(0, 0, n, n);
  for (let i = 0; i < 5200; i++) {
    x.fillStyle = ['#7a6443', '#9a8259', '#6e5a3b', '#a48d63', '#83704b'][i % 5];
    x.globalAlpha = .22;
    x.beginPath();
    x.ellipse(r() * n, r() * n, 6 + r() * 40, 3 + r() * 12, r() * .5 - .25, 0, 7);
    x.fill();
  }
  x.globalAlpha = 1;
  for (let i = 0; i < 1100; i++) {               // pebbles
    const a = r() * n, b = r() * n, w = 2 + r() * 5;
    x.fillStyle = '#4c3d2a';
    x.beginPath(); x.ellipse(a, b + 1.5, w, w * .7, 0, 0, 7); x.fill();
    x.fillStyle = ['#a5967a', '#8f8269', '#b8a98a'][i % 3];
    x.beginPath(); x.ellipse(a, b, w * .9, w * .6, 0, 0, 7); x.fill();
  }
  for (let i = 0; i < 9000; i++) {              // grass, thicker away from the cart
    const a = r() * n, b = r() * n, d = Math.hypot(a - n / 2, b - n / 2) / n;
    if (r() > (d - .13) * 4) continue;
    for (let k = 0; k < 9; k++) {
      x.strokeStyle = ['#4f5f2c', '#66763a', '#7d8a46', '#3e4c25'][(i + k) % 4];
      x.lineWidth = 1.6;
      const u = a + r() * 16 - 8, v = b + r() * 10 - 5;
      x.beginPath(); x.moveTo(u, v); x.lineTo(u + r() * 8 - 4, v - 6 - r() * 9); x.stroke();
    }
  }
  return c;
}
const gcan = paintGround();
const tex = src => {
  const t = new THREE.CanvasTexture(src);
  t.colorSpace = THREE.SRGBColorSpace;
  t.magFilter = t.minFilter = THREE.NearestFilter;
  t.generateMipmaps = false;
  return t;
};
const shrink = (src, n) => {
  const c = document.createElement('canvas');
  c.width = c.height = n;
  const x = c.getContext('2d');
  x.imageSmoothingQuality = 'high';
  x.drawImage(src, 0, 0, n, n);
  return c;
};
const fade = m => {                                // ground melts into the horizon colour
  m.onBeforeCompile = s => {
    s.uniforms.low = domeU.low;
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 gp;').replace('#include <begin_vertex>', '#include <begin_vertex>\ngp=(modelMatrix*vec4(position,1.)).xyz;');
    s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 gp;uniform vec3 low;').replace('#include <opaque_fragment>', '#include <opaque_fragment>\ngl_FragColor.rgb=mix(gl_FragColor.rgb,low,smoothstep(3.4,11.,length(gp.xz)));');
  };
  return m;
};
const ground = new THREE.Mesh(new THREE.CircleGeometry(12, 48).rotateX(-Math.PI / 2), fade(new THREE.MeshLambertMaterial({ map: tex(shrink(gcan, 512)) })));
{
  const uv = ground.geometry.attributes.uv;
  for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) * 1, uv.getY(i) * 1);
}
ground.receiveShadow = true;
scene.add(ground);

// a small warm room for the shine on copper, glaze and soup
// ------------------------------------------------------- the pixel look
const mats = {};
const inkM = new THREE.ShaderMaterial({            // normals and depth, for the drawn outlines
  vertexShader: 'varying vec3 n;varying float d;void main(){n=normalMatrix*normal;vec4 p=modelViewMatrix*vec4(position,1.);d=-p.z;gl_Position=projectionMatrix*p;}',
  fragmentShader: 'varying vec3 n;varying float d;void main(){gl_FragColor=vec4(normalize(n)*.5+.5,d);}',
});
const RT = (w, h) => new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter });
let rt = {};
const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({
  depthTest: false, depthWrite: false,
  uniforms: { img: { value: null }, ink: { value: null }, px: { value: new THREE.Vector2() }, ex: { value: 1 }, line: { value: new THREE.Vector3() } },
  vertexShader: 'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}',
  fragmentShader: `varying vec2 v;uniform sampler2D img,ink;uniform vec2 px;uniform float ex;uniform vec3 line;
  vec3 aces(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
  float edge(vec2 u){
    vec4 c=texture2D(ink,u);float e=0.;
    vec2 o[4];o[0]=vec2(1.,0.);o[1]=vec2(-1.,0.);o[2]=vec2(0.,1.);o[3]=vec2(0.,-1.);
    vec3 cn=normalize(c.xyz*2.-1.+1e-4);
    for(int i=0;i<4;i++){
      vec4 s=texture2D(ink,u+o[i]*px);
      float dd=(s.w-c.w)/max(c.w,.1);
      float slope=.018/max(cn.z,.12);
      e=max(e,smoothstep(slope,slope*2.2+.004,dd)*step(.05,c.w));
      vec3 sn=normalize(s.xyz*2.-1.+1e-4);
      float turn=smoothstep(.30,.95,1.-dot(cn,sn));
      vec3 on=normalize(texture2D(ink,u-o[i]*px).xyz*2.-1.+1e-4);     // from afar, thin gaps between boards would turn into dots
      turn*=mix(1.,smoothstep(.12,.45,1.-dot(on,sn)),smoothstep(.7,1.7,c.w));
      e=max(e,.55*turn*step(abs(dd),.05)*step(.05,s.w)*step(.05,c.w));
    }
    return e*(1.-smoothstep(7.,16.,c.w)*.6);
  }
  float b2(vec2 a){a=floor(a);return fract(a.x/2.+a.y*a.y*.75);}
  float bayer(vec2 p){return b2(.5*p)*.25+b2(p);}
  void main(){
    vec2 u=(floor(v/px)+.5)*px;
    vec3 c=texture2D(img,u).rgb*ex;
    c=aces(c*.92);c=pow(c,vec3(1./2.2));
    c=mix(c,line,edge(u)*.9);
    float g=dot(c,vec3(.3,.59,.11));c=mix(vec3(g),c,1.06);
    c=floor(c*36.+.5+(bayer(v/px)-.47)*.8)/36.;
    gl_FragColor=vec4(c,1.);}`,
}));
const flatCam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
const quadScene = new THREE.Scene();
quadScene.add(quad);
quad.frustumCulled = false;

const S = { mood: 'night' };                      // the game is always dark, so the cart is judged in the dark
let W = 0, H = 0, dpr = 1;
function size() {
  const w = innerWidth, h = innerHeight;
  dpr = Math.min(devicePixelRatio || 1, touch ? 1.5 : 2);
  renderer.setPixelRatio(1);
  W = Math.round(w * dpr); H = Math.round(h * dpr);
  renderer.setSize(W, H, false);
  cam.aspect = w / h;
  cam.updateProjectionMatrix();
  for (const k in rt) rt[k].dispose();
  const ah = Math.round(360 * Math.max(1, h / w)), aw = Math.round(ah * w / h);
  rt = { img: RT(aw, ah), ink: RT(aw, ah) };
}
function ink(target) {
  const bg = scene.background;
  ground.visible = dome.visible = false;
  scene.overrideMaterial = inkM;
  renderer.setRenderTarget(target);
  renderer.setClearColor(0x000000, 0);
  renderer.clear();
  renderer.render(scene, cam);
  scene.overrideMaterial = null;
  scene.background = bg;
  ground.visible = dome.visible = true;
}
function draw() {
  sky.intensity = MOOD[S.mood].hi * 1.25;
  renderer.setRenderTarget(rt.img);
  renderer.setClearColor(0x000000, 1);
  renderer.clear();
  renderer.render(scene, cam);
  ink(rt.ink);
  const u = quad.material.uniforms;
  u.img.value = rt.img.texture;
  u.ink.value = rt.ink.texture;
  u.px.value.set(1 / rt.img.width, 1 / rt.img.height);
  u.ex.value = MOOD[S.mood].ex;
  u.line.value.set(...MOOD[S.mood].ink);
  renderer.setRenderTarget(null);
  renderer.setViewport(0, 0, W, H);
  renderer.render(quadScene, flatCam);
}
let dirty = 3;
const poke = () => { dirty = 3; };
function mood(m) {
  S.mood = m;
  const o = MOOD[m];
  domeU.top.value.set(o.top); domeU.low.value.set(o.low);
  sun.position.set(...o.from); sun.color.set(o.sun); sun.intensity = o.si;
  sky.color.set(o.sky); sky.groundColor.set(o.gr);
  back.color.set(o.back); back.intensity = o.bi;
  lamps.forEach((l, i) => { l.intensity = (l.castShadow ? o.lamp : o.lamp2 ?? o.lamp) * (on['Lantern_' + (i + 1)] === false ? 0 : 1); });
  fire.intensity = fire2.intensity = on.Stove === false || !node.Stove ? 0 : o.fire;
  camp.intensity = o.camp;
  for (const k in mats) if (k.endsWith('_Glow')) mats[k].emissiveIntensity = o.glow;
  poke();
}

// ------------------------------------------------------------- parts
const PARTS = [
  ['Brick stove', ['Stove', 'Stove_Fire'], 'Counter_Top_Right'],
  ['Soup cauldron', ['Cauldron', 'Cauldron_Soup', 'Ladle']],
  ['Copper pot', ['Copper_Pot', 'Copper_Pot_Lid']],
  ['Board and knife', ['Cutting_Board', 'Kitchen_Knife']],
  ['Mortar', ['Mortar', 'Pestle']],
  ['Spice box', ['Spice_Box']],
  ['Bread basket', ['Bread_Basket', 'Bread_Loaf_1', 'Bread_Loaf_2', 'Bread_Loaf_3', 'Bread_Loaf_4']],
  ['Soup bowls', ['Soup_Bowl_1', 'Soup_Bowl_2', 'Soup_Bowl_3', 'Soup_Bowl_4', 'Soup_Bowl_5']],
  ['Jug', ['Clay_Jug']],
  ['Hanging tools', ['Hanging_Rail_Right', 'Skillet', 'Skimmer']],
  ['Herbs and garlic', ['Hanging_Rail_Left', 'Garlic_String', 'Herb_Bundle_Green', 'Herb_Bundle_Dried']],
  ['Lanterns', ['Lantern_1', 'Lantern_2', 'Lantern_3', 'Lantern_4']],
  ['Shop sign', ['Shop_Sign']],
  ['Firewood', ['Firewood']],
  ['Water bucket', ['Water_Bucket']],
];
const on = {}, node = {};
let boxes = [];
function show(i, v) {
  const [, names, swap] = PARTS[i];
  for (const n of names) { on[n] = v; if (node[n]) node[n].visible = v; }
  if (swap && node[swap]) node[swap].visible = !v || !node[names[0]];
  if (i === 0 && !v) for (const k of [1, 2]) { boxes[k].checked = false; show(k, false); }   // pots need the stove
  if ((i === 1 || i === 2) && v && on.Stove === false) { boxes[0].checked = true; show(0, true); }
  mood(S.mood);
}
$('parts').innerHTML = PARTS.map((p, i) => `<label><input type="checkbox" id="p${i}" checked>${p[0]}</label>`).join('');
boxes = PARTS.map((_, i) => $('p' + i));
boxes.forEach((b, i) => b.addEventListener('change', () => show(i, b.checked)));
const every = v => { boxes.forEach((b, i) => { b.checked = v; show(i, v); }); };
$('flat').addEventListener('click', () => every(false));
$('all').addEventListener('click', () => every(true));

// ------------------------------------------------------------- views
const VIEWS = {
  Front: [[-3.7, 2.0, 6.25], [.12, 1.55, 0], 38],
  'Cook’s side': [[4.2, 2.35, -6.4], [0, 1.6, 0], 38],
  'Cook’s eyes': [[.42, 1.66, -1.38], [.42, 1.13, .35], 66],
  Stove: [[.28, 1.78, -1.05], [.98, 1.2, -.1], 42],
  Wheel: [[1.9, .9, 2.2], [.86, .5, .5], 36],
  'Under the roof': [[.4, 1.62, -1.0], [-.5, 2.6, .7], 70],
  Roof: [[-3.4, 4.1, 4.6], [-.2, 2.45, 0], 36],
  Counter: [[-1.75, 1.75, 1.9], [-.55, 1.0, -.05], 40],
};
function view(n) {
  const [p, t, f] = VIEWS[n];
  const k = f < 50 ? Math.max(1, 1.1 / cam.aspect) : 1;
  orbit.maxPolarAngle = t[1] > p[1] ? 2.8 : 1.62;      // only the view from under the roof looks up
  orbit.target.set(...t);
  cam.position.set(...p).sub(orbit.target).multiplyScalar(k).add(orbit.target);
  cam.fov = f;
  cam.updateProjectionMatrix();
  orbit.update();
  document.querySelectorAll('#views [data-v]').forEach(b => b.setAttribute('aria-pressed', b.dataset.v === n));
  poke();
}
$('views').innerHTML = Object.keys(VIEWS).map(n => `<button data-v="${n}">${n}</button>`).join('') + '<button id="mood" aria-pressed="false">Daylight</button>';
$('views').addEventListener('click', e => {
  const b = e.target.closest('button');
  if (!b) return;
  if (b.id === 'mood') { const day = S.mood !== 'day'; mood(day ? 'day' : 'night'); b.setAttribute('aria-pressed', day); } else view(b.dataset.v);
});
orbit.addEventListener('change', poke);
addEventListener('resize', () => { size(); poke(); });
if (innerWidth < 900) $('panel').open = false;

// -------------------------------------------------------------- load
// the light carts as the game uses them: the long, slim one of 29 December, and the first, wide one with its own gear
const FILES = { thin: ['thin.glb', 5e6], straw: ['straw.glb', 6e6] };
const models = {};
let shown = '';
function dressUp(g, kind) {
  const nodes = {};
  g.scene.traverse(o => {
    if (!o.isMesh) return;
    const src = o.material, nm = kind + src.name;
    if (!mats[nm]) {
      const low = tex(shrink(src.map.image, kind === 'full' ? 512 : 1024));
      low.flipY = false;
      const m = mats[nm] = new THREE.MeshLambertMaterial({ map: low });
      if (src.name.endsWith('_Glow')) { m.emissive = new THREE.Color(0xffffff); m.emissiveMap = low; }
    }
    o.material = mats[nm];
    o.castShadow = o.receiveShadow = true;
    if (nm.endsWith('_Glow')) o.castShadow = false;
  });
  g.scene.traverse(o => { if (o.name) nodes[o.name] = o; });
  models[kind] = { root: g.scene, nodes };
}
function use(kind) {
  if (shown) scene.remove(models[shown].root);
  shown = kind;
  const m = models[kind];
  scene.add(m.root);
  for (const k in node) delete node[k];
  Object.assign(node, m.nodes);
  document.querySelectorAll('[data-m]').forEach(b => b.setAttribute('aria-pressed', b.dataset.m === kind));
  boxes.forEach((b, i) => { b.parentElement.hidden = !PARTS[i][1].some(n => node[n]); show(i, b.checked); });
  $('gear').hidden = !node.Stove;
  const stove = document.querySelector('#views [data-v=Stove]');
  stove.hidden = !node.Stove;
  if (!node.Stove && stove.getAttribute('aria-pressed') === 'true') view('Front');
  lamps.forEach((l, i) => { const n = node['Lantern_' + (i + 1)]; if (n) l.position.set(n.position.x, n.position.y - .26, n.position.z); });
  poke();
}
function load(kind) {
  if (models[kind]) { use(kind); return Promise.resolve(); }
  const [file, size_] = FILES[kind];
  $('load').hidden = false;
  document.querySelector('#load b').style.width = 0;
  return new Promise(done => new GLTFLoader().load(file, g => {
    dressUp(g, kind);
    use(kind);
    $('load').hidden = true;
    done();
  }, e => { document.querySelector('#load b').style.width = Math.min(100, e.loaded / (e.total || size_) * 100) + '%'; },
  e => { $('load').textContent = 'The cart did not load. Reload the page to try again.'; console.error(e); }));
}
document.querySelectorAll('[data-m]').forEach(b => b.addEventListener('click', () => load(b.dataset.m)));
size();
view('Front');
load(q.get('m') || 'thin').then(() => {
  mood(S.mood);
  if (q.has('shot')) window.shot = async o => {
    if (o.m) await load(o.m);
    if (o.mood) mood(o.mood);
    if (o.view) view(o.view);
    if (o.cam) { VIEWS.x = o.cam; view('x'); }
    if (o.flat !== undefined) every(!o.flat);
    draw();
    return renderer.info.render.triangles;
  };
  window.ready = true;
});
renderer.setAnimationLoop(() => {
  orbit.update();
  if (dirty > 0 && window.ready && !q.has('shot')) { dirty--; draw(); }
});
