// A hen, bent by numbers. INSTANCE_CUSTOM.x: how its legs stand (-1 to 1: one before the other; 2 to 3: it scratches with one; 9: it sits on them),
// y how far down its head is, z which way it looks, w how far its wings are open. COLOR of each hen: its feathers; a: 0 plain, 1 barred, 2 laced, and after the point how pale its mop is.
// The shape comes from tools/art/village/hay_hen.py, UV2.x: part * 100 + light * 100, y: how much of the movement a corner shares * 100. UV in metres.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float lamp_power = 0.0;
uniform vec3 lantern = vec3(0.0);
uniform vec3 around = vec3(0.0);                                // the middle of the barn. Under its roof there is less sky
varying vec3 at;
varying flat vec4 coat;
varying flat float part;
varying float light;

vec3 turn_x(vec3 v, vec3 m, float a) {                       // forward and down
	v -= m;
	return m + vec3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a));
}

vec3 bend(vec3 v, vec4 how, float share) {
	float side = part == 2.0 || part == 4.0 ? -1.0 : 1.0;
	float sits = step(5.0, how.x);
	if (part == 2.0 || part == 3.0) {
		float a = sits > 0.5 ? 0.0 : how.x > 1.5 ? (side > 0.0 ? 0.0 : (how.x - 2.5) * 1.7) : how.x * side * 0.62;
		v = turn_x(v, vec3(side * 0.05, 0.17, -0.01), -a);
		v.y = mix(v.y, 0.118 + v.y * 0.25, sits);
		return v;
	}
	if (part == 1.0 || part == 6.0) {
		float a = how.z * share;
		v.z += (0.018 - 0.036 * how.x * how.x) * share * step(0.02, abs(how.x)) * step(how.x, 1.5);      // it holds its head still and then pushes it on
		vec3 p = v - vec3(0.0, 0.0, 0.12);
		v = vec3(p.x * cos(a) + p.z * sin(a), p.y, p.z * cos(a) - p.x * sin(a)) + vec3(0.0, 0.0, 0.12);
		v = turn_x(v, vec3(0.0, 0.26, 0.10), how.y * 1.95 * share);
		v = turn_x(v, vec3(0.0, 0.30, 0.10), -sits * 0.25 * share);
		v.y -= sits * 0.03 * share;
	}
	if (part == 4.0 || part == 5.0) {
		float a = how.w * 1.75;
		vec2 p = v.xy - vec2(side * 0.09, 0.285);
		p *= 1.0 + 0.9 * how.w;
		p = vec2(p.x * cos(a) - p.y * sin(a) * side, p.y * cos(a) + p.x * sin(a) * side);
		v.xy = p + vec2(side * 0.09, 0.285);
	}
	return turn_x(v, vec3(0.0, 0.17, 0.0), max(how.y, 0.0) * 0.50);
}

void vertex() {
	part = floor(UV2.x / 100.0 + 0.001);
	light = fract(UV2.x / 100.0 + 0.001) / 0.99;
	coat = COLOR;
	vec3 v = bend(VERTEX, INSTANCE_CUSTOM, UV2.y / 100.0);
	NORMAL = normalize(bend(VERTEX + NORMAL * 0.004, INSTANCE_CUSTOM, UV2.y / 100.0) - v);
	VERTEX = v;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_n = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	NORMAL = normalize(mix(flat_n, normalize(NORMAL), 0.8));
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec2 dot_ = floor(UV * 190.0);                               // as coarse as every photo here
	float grain = dot(texture(tiles, vec3(UV * 1.7, 20.0)).rgb, vec3(0.3, 0.59, 0.11)) / 0.46;      // the curly fleece: no two feathers alike
	vec2 q = (dot_ + 0.5) / 190.0 * vec2(36.0, 40.0);            // feathers lie over each other like straw on a roof, but not in lines
	q.y += 0.75 * grain + 0.35 * sin(UV.x * 31.0);
	float row = floor(q.y);
	vec2 in_ = vec2(fract(q.x + 0.5 * mod(row, 2.0)) - 0.5, fract(q.y));
	float rim = smoothstep(0.50, 1.0, in_.y + in_.x * in_.x * 1.8);
	float one = hash(vec2(floor(q.x + 0.5 * mod(row, 2.0)), row));
	float pale = fract(coat.a), kind = floor(coat.a);
	vec3 col = coat.rgb * (0.80 + 0.30 * one);
	if (kind == 1.0) {
		col *= mix(1.0, 0.55, smoothstep(0.35, 0.65, abs(fract(q.y * 0.5) * 2.0 - 1.0)));
	} else if (kind == 2.0) {
		col *= 1.0 - 0.58 * rim;
	} else {
		col *= 1.0 - 0.26 * rim;
	}
	if (part == 6.0) {                                          // the mop is made of thin long feathers
		col = mix(coat.rgb, vec3(0.40, 0.33, 0.235), pale) * (0.74 + 0.42 * hash(vec2(floor(UV.x * 150.0), 3.0)));
	} else if (part == 7.0) {
		col = mix(col, coat.rgb * 0.32, 0.65);
	} else if (part == 1.0) {                                   // the collar too
		float lock = floor(UV.x * 120.0), down = fract(UV.y * 17.0 + hash(vec2(lock, 5.0)));      // narrow feathers, each begins somewhere else and is dark at its tip
		col = coat.rgb * (0.66 + 0.44 * hash(vec2(lock, floor(UV.y * 17.0 + hash(vec2(lock, 5.0)))))) * (1.12 - 0.42 * smoothstep(0.55, 1.0, down));
	}
	col *= mix(1.0, grain, 0.75);
	if ((part == 2.0 || part == 3.0) && UV.y > 0.085) {
		col = vec3(0.30, 0.235, 0.14) * (0.8 + 0.3 * hash(dot_));
	}
	vec3 left = past_people(at);
	vec3 p = at - around;
	float sky = light * mix(0.50, 1.0, smoothstep(3.0, 5.5, length(p.xz * vec2(0.62, 1.0))));
	vec3 to = lantern - at;
	float warm = lamp_power * (0.35 + 0.65 * max(dot(face, normalize(to)), 0.0)) / (1.0 + dot(to, to) / 5.0);
	EMISSION = col * (sky * left.x * from_sky(face) + mix(0.35, 1.0, light) * left.y * from_sun(at, face) + vec3(1.0, 0.60, 0.28) * 2.6 * light * warm);
	ALBEDO = col * light;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
