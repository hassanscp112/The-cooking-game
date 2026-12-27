// Zucchini, aubergine, pepper, tomato, a rib, a boiled onion, and the corer: one net for all of them, so that a whole pot is one picture call.
// Where the net lies comes out of a small table (VegView.SHAPES); x is the long way, the closed end is at the minus.
//
// INSTANCE_CUSTOM: x where the cap is, 0 on it .. 1 lying behind it; y how full it is, 1 to the rim, less than 0 not opened yet;
// z which kind and a number of its own; w how far the filling is done (of the piece that is cut out: whose it is)
// COLOR (of the instance): r cooked, g burnt, b the filling climbs out, a shiny with sauce
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled, skip_vertex_transform;
#include "res://dolma/stuffing.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D shapes : filter_nearest, repeat_disable;
uniform sampler2D paint : source_color, filter_nearest, repeat_disable;
uniform float lit = 0.0;

const int CAP = 14;               // the rows of the net, see VegView
const int STALK = 20;
const int FILL = 23;
const int WAYS = 23;              // columns of the table after the net's rows: lobes, their strength, flatness, bend
const int DONE = 24;              // the colour it gets
const int HOLE = 25;              // the hole's floor, its rim, how wide down there and at the rim
const float TILE = 0.125;

varying flat vec4 state;
varying flat float mine;
varying flat vec3 done;
varying flat float ripe;
varying flat float tile;
varying float part;
varying vec2 disc;

void vertex() {
	int k = int(floor(INSTANCE_CUSTOM.z));
	mine = fract(INSTANCE_CUSTOM.z);
	int row = int(UV2.x + 0.5);
	int first = int(UV2.y + 0.5) & 31;
	int last = int(UV2.y + 0.5) >> 5;
	float a = UV.x * 6.28318;
	vec4 ways = texelFetch(shapes, ivec2(WAYS, k), 0);
	vec4 hole = texelFetch(shapes, ivec2(HOLE, k), 0);
	done = texelFetch(shapes, ivec2(DONE, k), 0).rgb;
	float full = max(INSTANCE_CUSTOM.y, 0.0) * (1.0 + 0.30 * COLOR.b);
	float rise = (0.10 + 0.42 * smoothstep(0.75, 1.5, full)) * hole.w;
	float lift = max(0.0, mix(hole.x, hole.y, min(full, 1.0)) + rise - hole.y) * 0.80;
	vec2 at;
	vec2 go;
	part = 0.0;
	if (row >= FILL) {                                     // the filling, a little hill between the walls
		part = 4.0;
		float q = float(row - FILL) / 3.0;
		float h = mix(hole.x, hole.y, min(full, 1.0));
		float r = mix(hole.z, hole.w, min(full, 1.0)) * (1.0 - q);
		at = vec2(h + rise * (1.0 - (1.0 - q) * (1.0 - q)), r * (1.0 + 0.12 * smoothstep(1.0, 1.5, full)));
		at.x += (sin(a * 3.0 + mine * 20.0) * 0.0012 + sin(a * 5.0 + mine * 50.0) * 0.0008) * step(0.1, q) * step(q, 0.9);
		go = vec2(max(1.0 - q, 0.05) * rise * 2.0 + 0.0001, -hole.w);
		if (full < 0.03) {
			at = vec2(hole.x, 0.0);
		}
	} else {
		at = texelFetch(shapes, ivec2(row, k), 0).xy;
		vec2 b = texelFetch(shapes, ivec2(max(row - 1, first), k), 0).xy;
		vec2 c = texelFetch(shapes, ivec2(min(row + 1, last), k), 0).xy;
		go = c - b + vec2(0.0, 0.00001);
		part = row >= STALK ? 3.0 : row >= CAP ? 2.0 : row >= 9 ? 1.0 : 0.0;
	}
	vec2 n2 = normalize(vec2(-go.y, go.x));
	float n = ways.x;
	float deep = ways.y * (part == 3.0 ? 0.0 : part == 4.0 ? 0.8 : 1.0);
	float wave = cos(a * n + mine * 0.6);
	float soft = k < 4 && part == 0.0 ? COLOR.r : 0.0;     // boiled, it gets slack: dents, and wrinkles along it
	float dent = soft * (0.040 * sin(a * 2.0 + at.x * 70.0 + mine * 30.0) + 0.016 * sin(a * 7.0 + mine * 50.0 + at.x * 25.0));
	float r = at.y * (1.0 + deep * wave + dent);
	float slope = -deep * n * sin(a * n + mine * 0.6) + soft * 0.16 * cos(a * 7.0 + mine * 50.0 + at.x * 25.0);
	if (k == 1 && part == 2.0 && row <= CAP + 1) {         // an aubergine's cap ends in five points
		at.x -= 0.0045 * (0.4 + cos(a * 5.0)) * (row == CAP ? 1.0 : 0.3);
	}
	vec2 out_ = vec2(cos(a), sin(a));
	if (k == 4) {                                          // a chop has two flat sides and a blunt edge
		ways.z = part == 0.0 ? ways.z : 0.8;
		out_ = part == 0.0 ? sign(out_) * pow(abs(out_), vec2(0.45, 0.75)) : out_;
		slope = 0.0;
	}
	vec2 side = vec2(-out_.y, out_.x);
	vec2 across = normalize(out_ - side * slope);
	vec3 p = vec3(at.x, out_ * r);
	vec3 nn = normalize(vec3(n2.x, across * n2.y));
	p.y *= ways.z;
	p.z /= ways.z;
	nn.y /= ways.z;
	nn.z *= ways.z;
	disc = out_ * at.y / max(max(ways.w, hole.w), 0.02);
	if (part == 2.0 || part == 3.0) {                      // the cap flies off, turns over in the air and lies down behind
		float off = INSTANCE_CUSTOM.x;
		float base = texelFetch(shapes, ivec2(CAP, k), 0).x;
		p.x += lift * 0.45 * (1.0 - off) * step(0.0, INSTANCE_CUSTOM.y);
		if (off < 0.001 && full > 0.8) {                   // and the rice pushes it up at one side
			float t = 0.75 * smoothstep(0.85, 1.6, full);
			vec2 to = vec2(cos(mine * 40.0), sin(mine * 40.0));
			float h = dot(p.yz, to) + hole.w;
			float x = p.x - hole.y;
			vec2 q = vec2(x * cos(t) + h * sin(t), -x * sin(t) + h * cos(t));
			p.x = q.x + hole.y;
			p.yz += to * (q.y - h);
			vec2 m = vec2(nn.x, dot(nn.yz, to));
			vec2 m2 = vec2(m.x * cos(t) + m.y * sin(t), -m.x * sin(t) + m.y * cos(t));
			nn.x = m2.x;
			nn.yz += to * (m2.y - m.y);
		}
		if (off > 0.001) {
			float t = off * 6.28318;
			float low = texelFetch(shapes, ivec2(0, k), 0).x;
			vec2 q = vec2(p.x - base, p.z);
			q = vec2(q.x * cos(t) - q.y * sin(t), q.x * sin(t) + q.y * cos(t));
			p.x = q.x + mix(base, low + 0.001, off) + sin(off * 3.14159) * 0.075;
			p.z = q.y - 0.078 * off;
			nn.xz = vec2(nn.x * cos(t) - nn.z * sin(t), nn.x * sin(t) + nn.z * cos(t));
		}
	}
	float bend = texelFetch(shapes, ivec2(DONE, k), 0).a * (0.6 + 0.8 * mine);
	p.z += bend * (p.x * p.x - 0.0008) * step(INSTANCE_CUSTOM.x, 0.001);
	VERTEX = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(nn, 0.0)).xyz);
	UV = vec2(UV.x, float(row - first) / float(max(last - first, 1)));
	tile = k == 7 ? floor(INSTANCE_CUSTOM.w + 0.5) : float(k);
	ripe = k == 7 ? 0.0 : INSTANCE_CUSTOM.w;
	if (k == 7) {
		part = 1.0;
	}
	state = COLOR;
}

void fragment() {
	vec3 c;
	float spot = fract(sin(dot(floor(UV * vec2(96.0, 48.0)), vec2(12.99, 78.23)) + mine * 40.0) * 43758.5);
	spot = 0.35 * spot + 0.325 + 0.2 * sin(UV.x * 18.85 + mine * 30.0) * sin(UV.y * 9.0 + mine * 17.0) + 0.12 * sin(UV.x * 43.98 + UV.y * 21.0);      // in patches, not like a chessboard
	if (part > 3.5) {
		c = stuffed(disc * 0.30 + vec2(mine * 7.0, mine * 3.0), vec4(ripe, ripe, max(state.r - 1.0, 0.0), state.a));
	} else {
		vec2 uv;
		if (part < 0.5) {
			uv = vec2(fract(UV.x + (tile > 3.5 && tile < 4.5 ? 0.0 : mine)) * 0.5, tile * TILE + (0.985 - 0.97 * UV.y) * TILE);
		} else if (part > 2.5) {
			uv = vec2(UV.x * 0.5, 7.0 * TILE + (0.9 - 0.8 * UV.y) * TILE);
		} else {
			uv = vec2((part < 1.5 ? 0.5 : 0.75) + (clamp(disc * 0.5, vec2(-0.48), vec2(0.48)).x + 0.5) * 0.25, tile * TILE + (clamp(disc * 0.5, vec2(-0.48), vec2(0.48)).y + 0.5) * TILE);
		}
		c = texture(paint, uv).rgb;
		c *= part > 0.5 && part < 1.5 ? 1.0 : mix(0.86, 1.14, mine);
		vec3 end = c * done + vec3(0.010, 0.006, 0.0);
		if (tile > 3.5 && tile < 4.5) {                    // meat turns brown, its fat and the bone stay pale
			end = dot(c, vec3(0.45, 0.35, 0.20)) * vec3(1.42, 0.86, 0.50) + vec3(0.020, 0.006, 0.0);
		}
		c = mix(c, end, clamp(state.r, 0.0, 1.0));
		c = mix(c, c * vec3(1.10, 0.66, 0.45) + vec3(0.022, 0.001, 0.0), state.a * 0.35);
	}
	ALBEDO = browned(c, state.g, spot) * (1.0 + 0.35 * lit);
	float shine = part < 0.5 || part > 1.5 && part < 2.5 ? 0.45 : 0.15;
	ROUGHNESS = mix(0.62 - 0.2 * shine, 0.30, state.a);
	SPECULAR = mix(shine, 0.6, state.a);
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
}
