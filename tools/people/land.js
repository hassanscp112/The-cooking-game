// The land of the test village, in map pixels (640 x 400). Shared by the rules
// (where may a house stand?) and the picture. Nothing here crosses at a right angle:
// a road over a brook, seen from above, would read as a plus.
'use strict';
const Land = (() => {
  const W = 640, H = 400;
  const river = [[455,-12],[440,40],[456,86],[496,130],[514,186],[492,244],[500,300],[540,350],[556,414]];
  const roads = [
    { name: 'main road', w: 9, pts: [[-12,264],[70,252],[150,234],[225,229],[300,216],[362,196],[402,158],[440,112],[456,104],[508,120],[556,112],[596,84],[652,66]] },
    { name: 'north lane', w: 6, pts: [[238,228],[230,184],[250,134],[240,88],[266,44],[258,16]] },
    { name: 'south lane', w: 6, pts: [[334,206],[344,252],[326,302],[342,352],[322,412]] },
    { name: 'mill lane', w: 5, pts: [[344,256],[400,276],[446,262],[474,240]] },
    { name: 'far lane', w: 5, pts: [[548,113],[572,160],[566,212],[590,262]] },
  ];
  const bridge = { a: [452,102], b: [510,121] };
  const green = { x: 292, y: 250, r: 20 };
  // Fields: x, y, w, h, how good the ground is, how wet it gets when the river rises, from the start or cleared later
  const fields = [
    [22,282,62,44,1.02,0], [90,280,60,46,1.0,0], [156,276,60,48,.96,0], [222,284,62,44,1.05,0],
    [44,334,62,50,.92,0], [112,334,60,50,.98,0], [178,332,60,52,1.08,0], [244,336,62,50,.95,0],
    [362,296,54,44,1.12,.5], [424,292,54,46,1.18,1], [352,347,50,45,1.05,.5], [409,349,62,44,1.15,1],
    [24,176,60,48,.84,0], [92,170,58,48,.86,0], [520,210,38,48,1.1,.8], [596,150,40,60,.8,0],
    [530,270,52,44,1.02,.6], [590,276,44,50,.88,0], [586,334,48,46,.84,0], [158,158,48,44,.82,0],
  ].map((f, i) => ({ i, x: f[0], y: f[1], w: f[2], h: f[3], soil: f[4], wet: f[5] }));
  // (the rows are shifted against each other like bricks, so the paths between them never meet as a plus)
  const FIRST_FIELDS = 13;
  const oak = { x: 188, y: 212 };                            // where the village buries its dead
  const hill = { x: 352, y: 74, rx: 74, ry: 46 };            // the sheep's pasture
  const wells = [[272,246]];

  const d2seg = (px, py, a, b) => {
    const vx = b[0]-a[0], vy = b[1]-a[1], t = Math.max(0, Math.min(1, ((px-a[0])*vx+(py-a[1])*vy)/(vx*vx+vy*vy)));
    return Math.hypot(px-a[0]-t*vx, py-a[1]-t*vy);
  };
  const toLine = (x, y, pts) => { let m = 1e9; for (let i = 1; i < pts.length; i++) m = Math.min(m, d2seg(x, y, pts[i-1], pts[i])); return m; };
  const toRiver = (x, y) => toLine(x, y, river);
  const toRoad = (x, y) => Math.min(...roads.map(r => toLine(x, y, r.pts) - r.w/2));
  const inField = (x, y, m = 0) => fields.some(f => x > f.x-m && x < f.x+f.w+m && y > f.y-m && y < f.y+f.h+m);

  // Every place along a road where a building could stand, worked out once.
  const spots = [];
  for (const r of roads) for (let i = 1; i < r.pts.length; i++) {
    const a = r.pts[i-1], b = r.pts[i], L = Math.hypot(b[0]-a[0], b[1]-a[1]), n = Math.floor(L/8);
    for (let k = 0; k <= n; k++) for (const side of [-1, 1]) for (const off of [20, 27]) {
      const t = k/Math.max(1,n), x = Math.round(a[0]+(b[0]-a[0])*t - (b[1]-a[1])/L*side*off), y = Math.round(a[1]+(b[1]-a[1])*t + (b[0]-a[0])/L*side*off);
      if (x < 22 || x > W-22 || y < 30 || y > H-16) continue;
      if (toRoad(x, y) < 11 || inField(x, y, 11) || toRiver(x, y) < 17) continue;
      if (Math.hypot(x-green.x, y-green.y) < green.r+15) continue;
      if (Math.hypot((x-wells[0][0])*.8, y-wells[0][1]) < 24 || Math.hypot(x-oak.x, y-oak.y+6) < 30) continue;
      spots.push({ x, y, road: r.name, river: Math.round(toRiver(x, y)), dry: toRiver(x, y) > 46, mid: Math.round(Math.hypot(x-green.x, y-green.y)), wood: y < 70 || x < 40 || x > 600 });
    }
  }
  return { W, H, river, roads, bridge, green, fields, FIRST_FIELDS, oak, hill, wells, spots, toRiver, toRoad, toLine, inField };
})();
if (typeof module !== 'undefined') module.exports = Land;
