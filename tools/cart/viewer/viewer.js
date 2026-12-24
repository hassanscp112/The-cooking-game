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
renderer.toneMapping = THREE.NoToneMapping;       // the last pass does it, the same for both looks
renderer.outputColorSpace = THREE.LinearSRGBColorSpace;
renderer.autoClear = false;

const scene = new THREE.Scene();
const cam = new THREE.PerspectiveCamera(38, 1, .05, 80);
const orbit = new OrbitControls(cam, canvas);
orbit.enableDamping = true;
orbit.minDistance = .35;
orbit.maxDistance = 14;
orbit.maxPolarAngle = 1.62;

// ------------------------------------------------------------ light
const sun = new THREE.DirectionalLight(0xffffff, 3);
sun.position.set(-5, 7.5, 6);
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
  lamps.push(l);
  scene.add(l);
}
const fire = new THREE.PointLight(0xff6a20, 0, 2.2, 1.8);
fire.position.set(.98, 1.09, .55);
const fire2 = fire.clone();
fire2.position.z = -.55;
scene.add(fire, fire2);

const MOOD = {
  day: { top: 0x8fb4bd, low: 0xe9dcb8, ground: 0x7d6b4a, sun: 0xfff0d6, si: 3.0, sky: 0xbfd6dc, gr: 0x7a6242, hi: 1.25, back: 0xffe9c8, bi: .9, lamp: .35, fire: .22, glow: 1.5, env: .55, ex: 1.0 },
  eve: { top: 0x1b2a3a, low: 0x5a4a52, ground: 0x4a4238, sun: 0x8fa9d8, si: .85, sky: 0x5d7391, gr: 0x3a2c22, hi: .55, back: 0xff9a5a, bi: .45, lamp: 1.9, fire: .45, glow: 1.9, env: .30, ex: 1.15 },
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
const tex = (src, near) => {
  const t = new THREE.CanvasTexture(src);
  t.colorSpace = THREE.SRGBColorSpace;
  if (near) { t.magFilter = t.minFilter = THREE.NearestFilter; t.generateMipmaps = false; } else t.anisotropy = 8;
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
const groundM = { A: fade(new THREE.MeshLambertMaterial({ map: tex(shrink(gcan, 512), true) })), B: fade(new THREE.MeshStandardMaterial({ map: tex(gcan), roughness: 1 })) };
const ground = new THREE.Mesh(new THREE.CircleGeometry(12, 48).rotateX(-Math.PI / 2), groundM.B);
{
  const uv = ground.geometry.attributes.uv;
  for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) * 1, uv.getY(i) * 1);
}
ground.receiveShadow = true;
scene.add(ground);

// a small warm room for the shine on copper, glaze and soup
function envMap(mood) {
  const s = new THREE.Scene();
  const m = MOOD[mood];
  s.background = new THREE.Color(m.top).multiplyScalar(.55);
  const box = (c, k, w, h, x, y, z) => {
    const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, .1), new THREE.MeshBasicMaterial({ color: new THREE.Color(c).multiplyScalar(k), side: THREE.DoubleSide }));
    b.position.set(x, y, z); b.lookAt(0, 0, 0); s.add(b);
  };
  if (mood === 'day') { box(0xfff0d0, 9, 4, 3, -5, 6, 5); box(0xd8e8ee, 2.2, 7, 4, 5, 4, 4); box(0xfff0d8, 3, 6, 2, 2, 4, -7); }
  else { for (const [x, z] of [[-3, 3], [3, 3], [-3, -3], [3, -3]]) box(0xffa548, 9, 1, 1.3, x, 3.2, z); box(0x8fa9d8, 1.6, 6, 4, -5, 6, 5); }
  box(m.ground, .5, 12, 12, 0, -4, .01);
  const p = new THREE.PMREMGenerator(renderer);
  const t = p.fromScene(s, .03).texture;
  p.dispose();
  return t;
}
const env = { day: envMap('day'), eve: envMap('eve') };

// ------------------------------------------------------- the two looks
const mats = {};                                  // name -> {A, B}
const meshes = [];
const inkM = new THREE.ShaderMaterial({            // normals and depth, for the drawn outlines
  vertexShader: 'varying vec3 n;varying float d;void main(){n=normalMatrix*normal;vec4 p=modelViewMatrix*vec4(position,1.);d=-p.z;gl_Position=projectionMatrix*p;}',
  fragmentShader: 'varying vec3 n;varying float d;void main(){gl_FragColor=vec4(normalize(n)*.5+.5,d);}',
});
const RT = (w, h, s, near) => new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples: s, minFilter: near ? THREE.NearestFilter : THREE.LinearFilter, magFilter: near ? THREE.NearestFilter : THREE.LinearFilter });
let rt = {};
const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({
  depthTest: false, depthWrite: false,
  uniforms: { img: { value: null }, ink: { value: null }, px: { value: new THREE.Vector2() }, A: { value: 0 }, ex: { value: 1 }, w: { value: 1 } },
  vertexShader: 'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}',
  fragmentShader: `varying vec2 v;uniform sampler2D img,ink;uniform vec2 px;uniform float A,ex,w;
  vec3 aces(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
  float edge(vec2 u,float k){
    vec4 c=texture2D(ink,u);float e=0.;
    vec2 o[4];o[0]=vec2(1.,0.);o[1]=vec2(-1.,0.);o[2]=vec2(0.,1.);o[3]=vec2(0.,-1.);
    vec3 cn=normalize(c.xyz*2.-1.+1e-4);
    for(int i=0;i<4;i++){
      vec4 s=texture2D(ink,u+o[i]*px*k);
      float dd=(s.w-c.w)/max(c.w,.1);
      float slope=.018/max(cn.z,.12);
      e=max(e,smoothstep(slope,slope*2.2+.004,dd)*step(.05,c.w));
      vec3 sn=normalize(s.xyz*2.-1.+1e-4);
      float turn=smoothstep(.30,.95,1.-dot(cn,sn));
      if(A>.5){                                       // from afar, thin gaps between boards would turn into dots
        vec3 on=normalize(texture2D(ink,u-o[i]*px*k).xyz*2.-1.+1e-4);
        turn*=mix(1.,smoothstep(.12,.45,1.-dot(on,sn)),smoothstep(1.6,3.2,c.w));
      }
      e=max(e,(A>.5?.55:.62)*turn*step(abs(dd),.05)*step(.05,s.w)*step(.05,c.w));
    }
    return e*(1.-smoothstep(7.,16.,c.w)*.6);
  }
  float b2(vec2 a){a=floor(a);return fract(a.x/2.+a.y*a.y*.75);}
  float bayer(vec2 p){return b2(.5*p)*.25+b2(p);}
  void main(){
    vec2 u=v;
    if(A>.5)u=(floor(v/px)+.5)*px;
    vec3 c=texture2D(img,u).rgb*ex;
    c=aces(c*.92);c=pow(c,vec3(1./2.2));
    if(A>.5){c=mix(c,vec3(.085,.045,.04),edge(u,1.)*.9);
      float g=dot(c,vec3(.3,.59,.11));c=mix(vec3(g),c,1.06);
      c=floor(c*36.+.5+(bayer(v/px)-.47)*.8)/36.;}
    else{vec2 j=px*.38;float e=(edge(u+j,w)+edge(u-j,w)+edge(u+vec2(j.x,-j.y),w)+edge(u+vec2(-j.x,j.y),w))*.25;c=mix(c,vec3(.075,.04,.035),e*.82);
      float g=dot(c,vec3(.3,.59,.11));c=mix(vec3(g),c,1.02);
      vec2 q=v-.5;c*=1.-dot(q,q)*.28;}
    gl_FragColor=vec4(c,1.);}`,
}));
const flatCam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
const quadScene = new THREE.Scene();
quadScene.add(quad);
quad.frustumCulled = false;

const S = { look: 'A', mood: 'day', cut: .5 };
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
  rt = { A: RT(aw, ah, 0, true), Ai: RT(aw, ah, 0, true), B: RT(W, H, touch ? 2 : 4, false), Bi: RT(W, H, touch ? 2 : 4, false) };
}
function wear(look) {
  for (const m of meshes) m.material = mats[m.userData.m][look];
  ground.material = groundM[look];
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
function pass(look, x0, x1) {
  wear(look);
  scene.environment = look === 'B' ? env[S.mood] : null;
  scene.environmentIntensity = MOOD[S.mood].env;
  sky.intensity = MOOD[S.mood].hi * (look === 'A' ? 1.25 : .8);
  renderer.shadowMap.enabled = true;
  renderer.setRenderTarget(rt[look]);
  renderer.setClearColor(0x000000, 1);
  renderer.clear();
  renderer.render(scene, cam);
  ink(rt[look + 'i']);
  const u = quad.material.uniforms, t = rt[look];
  u.img.value = t.texture;
  u.ink.value = rt[look + 'i'].texture;
  u.px.value.set(1 / t.width, 1 / t.height);
  u.A.value = look === 'A' ? 1 : 0;
  u.ex.value = MOOD[S.mood].ex;
  u.w.value = Math.max(1, H / 900);
  renderer.setRenderTarget(null);
  renderer.setViewport(0, 0, W, H);
  renderer.setScissorTest(true);
  renderer.setScissor(Math.round(x0 * W), 0, Math.round((x1 - x0) * W), H);
  renderer.render(quadScene, flatCam);
  renderer.setScissorTest(false);
}
let dirty = 3;
const poke = () => { dirty = 3; };
function draw() {
  if (S.look === 'A') pass('A', 0, 1);
  else if (S.look === 'B') pass('B', 0, 1);
  else { pass('A', 0, S.cut); pass('B', S.cut, 1); }
}
function mood(m) {
  S.mood = m;
  const o = MOOD[m];
  domeU.top.value.set(o.top); domeU.low.value.set(o.low);
  sun.color.set(o.sun); sun.intensity = o.si;
  sky.color.set(o.sky); sky.groundColor.set(o.gr);
  back.color.set(o.back); back.intensity = o.bi;
  lamps.forEach((l, i) => { l.intensity = o.lamp * (on['Lantern_' + (i + 1)] === false ? 0 : 1); });
  fire.intensity = fire2.intensity = on.Stove === false ? 0 : o.fire;
  for (const k in mats) if (k.endsWith('_Glow')) { mats[k].A.emissiveIntensity = o.glow; mats[k].B.emissiveIntensity = o.glow; }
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
  ['Hanging tools', ['Hanging_Rail_Right', 'Skillet', 'Skimmer', 'Ladle_Spare']],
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
  if (swap && node[swap]) node[swap].visible = !v;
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
  Front: [[-3.9, 2.1, 6.6], [.12, 1.42, 0], 38],
  'Cook’s side': [[4.0, 2.3, -5.8], [0, 1.4, 0], 38],
  'Cook’s eyes': [[.42, 1.66, -1.38], [.42, 1.13, .35], 66],
  Stove: [[.28, 1.78, -1.05], [.98, 1.2, -.1], 42],
  Wheel: [[1.9, .9, 2.2], [.86, .5, .5], 36],
  Painting: [[-.75, .95, 2.6], [-.12, .66, .4], 36],
  Canopy: [[-3.4, 4.1, 4.6], [-.2, 2.45, 0], 36],
  Counter: [[-1.75, 1.75, 1.9], [-.55, 1.0, -.05], 40],
};
function view(n) {
  const [p, t, f] = VIEWS[n];
  const k = cam.aspect < 1.45 && f < 50 ? 1.45 / cam.aspect : 1;
  orbit.target.set(...t);
  cam.position.set(...p).sub(orbit.target).multiplyScalar(k).add(orbit.target);
  cam.fov = f;
  cam.updateProjectionMatrix();
  orbit.update();
  document.querySelectorAll('#views [data-v]').forEach(b => b.setAttribute('aria-pressed', b.dataset.v === n));
  poke();
}
$('views').innerHTML = Object.keys(VIEWS).map(n => `<button data-v="${n}">${n}</button>`).join('') + '<button id="mood" aria-pressed="false">Evening</button>';
$('views').addEventListener('click', e => {
  const b = e.target.closest('button');
  if (!b) return;
  if (b.id === 'mood') { const eve = S.mood === 'day'; mood(eve ? 'eve' : 'day'); b.setAttribute('aria-pressed', eve); } else view(b.dataset.v);
});
function look(l) {
  S.look = l;
  document.querySelectorAll('#looks button').forEach(b => b.setAttribute('aria-pressed', b.dataset.look === l));
  const two = l === 'AB';
  $('split').style.display = two ? 'block' : 'none';
  $('ta').style.display = $('tb').style.display = two ? 'block' : 'none';
  cut(S.cut);
}
function cut(x) {
  S.cut = Math.min(.96, Math.max(.04, x));
  $('split').style.left = S.cut * 100 + '%';
  $('split').setAttribute('aria-valuenow', Math.round(S.cut * 100));
  $('ta').style.right = `calc(${100 - S.cut * 100}% + 26px)`;
  $('tb').style.left = `calc(${S.cut * 100}% + 26px)`;
  poke();
}
$('looks').addEventListener('click', e => { const b = e.target.closest('button'); if (b) look(b.dataset.look); });
$('split').addEventListener('pointerdown', e => { $('split').setPointerCapture(e.pointerId); e.preventDefault(); });
$('split').addEventListener('pointermove', e => { if ($('split').hasPointerCapture(e.pointerId)) cut(e.clientX / innerWidth); });
$('split').addEventListener('keydown', e => { const d = { ArrowLeft: -.03, ArrowRight: .03 }[e.key]; if (d) { cut(S.cut + d); e.preventDefault(); } });
orbit.addEventListener('change', poke);
addEventListener('resize', () => { size(); poke(); });
if (innerWidth < 900) $('panel').open = false;

// -------------------------------------------------------------- load
// two builds of the same cart: the full one, and the light one for phones
const FILES = { full: ['cart.glb', 11e6], phone: ['phone.glb', 5e6], far: ['far.glb', 5e5] };
const models = {};
let shown = '';
function dressUp(g, kind) {
  const list = [], nodes = {};
  g.scene.traverse(o => {
    if (!o.isMesh) return;
    const src = o.material, soup = o.name.startsWith('Cauldron_Soup') || o.parent.name === 'Cauldron_Soup', nm = kind + src.name + (soup ? '~soup' : '');
    if (!mats[nm]) {
      const glow = src.name.endsWith('_Glow');
      src.map.anisotropy = 8;
      const low = src.map.userData.low || (src.map.userData.low = tex(shrink(src.map.image, kind === 'full' ? 512 : 1024), true));
      low.flipY = false;
      const A = new THREE.MeshLambertMaterial({ map: low });
      let B = src;
      if (glow) { A.emissive = new THREE.Color(0xffffff); A.emissiveMap = low; src.emissive = new THREE.Color(0xffffff); src.emissiveMap = src.map; }
      if (src.normalScale) src.normalScale.set(1, 1);
      if (soup) {                                 // broth keeps its colour when seen from the side
        B = new THREE.MeshPhysicalMaterial({ map: src.map, normalMap: src.normalMap, roughnessMap: src.roughnessMap, metalnessMap: src.metalnessMap, metalness: 1, roughness: 1, specularIntensity: .42 });
      }
      mats[nm] = { A, B };
    }
    o.userData.m = nm;
    o.castShadow = o.receiveShadow = true;
    if (nm.endsWith('_Glow')) o.castShadow = false;
    list.push(o);
  });
  g.scene.traverse(o => { if (o.name) nodes[o.name] = o; });
  models[kind] = { root: g.scene, list, nodes };
}
function use(kind) {
  if (shown) scene.remove(models[shown].root);
  shown = kind;
  const m = models[kind];
  scene.add(m.root);
  meshes.length = 0;
  meshes.push(...m.list);
  for (const k in node) delete node[k];
  Object.assign(node, m.nodes);
  document.querySelectorAll('[data-m]').forEach(b => b.setAttribute('aria-pressed', b.dataset.m === kind));
  boxes.forEach((b, i) => show(i, b.checked));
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
load(q.get('m') || (touch ? 'phone' : 'full')).then(() => {
  look(S.look);
  if (q.has('shot')) window.shot = async o => {
    if (o.m) await load(o.m);
    if (o.mood) mood(o.mood);
    if (o.look) look(o.look);
    if (o.cut) cut(o.cut);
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
