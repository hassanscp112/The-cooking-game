// Window glass in lead. One looks through it: at night into the lit room, from inside at the land. Each small pane sits a little crooked and is a little wavy, so each one shows another bit of sky.
// Panes are round, scales, bricks, upright or combs: seams end at each other, no two ever cross (tools/art/village/craft.py: glass).
// UV: metres from the middle of the window. UV2: half its width and height. COLOR: r the kind / 8, g its own number, b how green the glass is, a how much lamplight it catches in the evening.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

#include "res://look/evening.gdshaderinc"
uniform float lamp_power = 0.0;
uniform float rooms = 1.0;
varying vec3 at;
varying flat vec4 own;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// x: metres to the next lead. yz: which pane. w: how thick the glass is here, 0 to 1
vec4 panes(int kind, vec2 p, out vec2 mid) {
	if (kind == 0) {                                           // round ones, blown and spun, as they lie closest
		const float D = 0.135;
		vec2 s = vec2(D, D * 0.866);
		float r0 = floor(p.y / s.y + 0.5);
		float best = 9.0;
		vec2 id = vec2(0.0);
		for (float k = -1.0; k < 1.5; k += 1.0) {
			float r = r0 + k;
			float x = floor(p.x / s.x - 0.5 * mod(r, 2.0) + 0.5) + 0.5 * mod(r, 2.0);
			float d = length(p - vec2(x, r) * s);
			if (d < best) {
				best = d;
				id = vec2(x, r);
			}
		}
		const float R = 0.0625;
		mid = id * s;
		float bull = 0.8 * smoothstep(0.014, 0.007, best) + 0.30 * smoothstep(0.008, 0.0, abs(best - 0.022 - 0.012 * hash(id + 3.0)));
		return best > R ? vec4(best - R, id * 2.0 + 0.5, 0.35) : vec4(R - best, id, bull);
	} else if (kind == 1) {                                    // like bricks
		const vec2 S = vec2(0.17, 0.125);
		float r = floor(p.y / S.y);
		vec2 q = vec2(p.x + 0.5 * S.x * mod(r, 2.0), p.y);
		vec2 id = floor(q / S);
		vec2 f = (fract(q / S) - 0.5) * S;
		mid = p - f;
		vec2 e = 0.5 * S - abs(f);
		return vec4(min(e.x, e.y), id, 0.0);
	} else if (kind == 2) {                                    // scales, the round end down
		const float W = 0.15;
		vec2 q = p / W;
		float r = floor(q.y / 0.5);
		for (float k = 0.0; k < 2.5; k += 1.0) {
			float j = r + k;
			float x = floor(q.x - 0.5 * mod(j, 2.0) + 0.5) + 0.5 * mod(j, 2.0);
			vec2 c = vec2(x, j * 0.5 + 0.5);
			float d = length(q - c);
			if (d < 0.5) {
				mid = c * W;
				return vec4((0.5 - d) * W, vec2(x, j), 0.0);
			}
		}
		mid = p;
		return vec4(0.02, vec2(r), 0.0);
	} else if (kind == 3) {                                    // tall ones side by side
		const float W = 0.16;
		float i = floor(p.x / W + 0.5);
		mid = vec2(i * W, 0.0);
		return vec4(0.5 * W - abs(p.x - i * W), vec2(i, 3.0), 0.0);
	}
	if (kind == 5) {                                           // one pane without lead
		mid = vec2(0.0);
		return vec4(1.0, 7.0, 3.0, 0.0);
	}
	const vec2 S = vec2(0.15, 0.2598);                         // a comb
	vec2 a = (fract(p / S) - 0.5) * S;
	vec2 b = (fract(p / S - 0.5) - 0.5) * S;
	vec2 f = dot(a, a) < dot(b, b) ? a : b;
	mid = p - f;
	vec2 g = abs(f);
	return vec4(0.5 * S.x - max(g.x, dot(g, vec2(0.5, 0.866))), floor(mid / S * 2.0 + 0.5), 0.0);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = COLOR;
}

void fragment() {
	int kind = int(own.r * 8.0 + 0.5);
	float dot_ = max(length(dFdx(UV)), length(dFdy(UV)));        // how many metres of the window one dot of the picture is
	vec2 mid;
	vec4 p = panes(kind, UV, mid);
	float luck = hash(p.yz + own.g * 91.0);
	float luck2 = hash(p.zy + own.g * 37.0 + 5.0);
	float thick = max(0.0048, dot_ * 0.36);
	float lead = step(p.x, thick);
	lead = mix(lead, kind == 5 ? 0.0 : 0.30, smoothstep(0.022, 0.055, dot_));     // from far away it is only a little darker
	vec3 out_ = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	out_ = mat3(INV_VIEW_MATRIX) * (out_.z < 0.0 ? -out_ : out_);      // towards the eye
	vec3 to = normalize(at - CAMERA_POSITION_WORLD);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), out_));
	vec2 q = UV - mid;
	vec2 bend = (vec2(luck, luck2) - 0.5) * 0.20 + q * (kind == 0 ? 3.2 : 0.7) + 0.030 * vec2(sin(UV.y * 61.0 + luck * 9.0), sin(UV.x * 47.0 + luck2 * 9.0));
	vec3 n = normalize(out_ + side * bend.x + vec3(0.0, 1.0, 0.0) * bend.y);
	vec3 back = reflect(to, n);
	float slant = 1.0 - clamp(-dot(to, n), 0.0, 1.0);
	float shine = 0.06 + 0.84 * pow(slant, 3.5);
	float inside = FRONT_FACING ? 0.0 : 1.0;
	float day = clamp(dot(sky_up, vec3(0.45)), 0.0, 1.0);
	vec3 sky = from_sky(normalize(vec3(back.x, back.y * 1.6 + 0.25, back.z))) * mix(1.0, 0.25, inside);
	float sun = pow(max(dot(back, sun_to), 0.0), 60.0) * (1.0 - inside);
	vec3 green = mix(vec3(0.50, 0.52, 0.40), vec3(0.34, 0.50, 0.36), own.b) * (0.85 + 0.3 * luck);
	vec3 warm = vec3(1.0, 0.60, 0.28);
	float lamp = lamp_power * rooms * own.a;
	float dirt = smoothstep(0.020, 0.0, p.x) * 0.22;
	float body = 0.13 + 0.10 * luck + dirt + 0.30 * p.w;         // how much of the glass itself one sees
	vec3 light = from_sky(out_) * 0.75;
	vec3 glass = green * light * 0.8 + warm * lamp * (0.62 + 0.35 * p.w + 0.30 * luck) * mix(1.0, 0.35, inside);
	float much = clamp(body + shine * 0.75 + sun, 0.0, 0.95);
	vec3 col = mix(glass, sky * 0.9 + sun_light * sun * 1.5, clamp((shine * 0.75 + sun) / much, 0.0, 1.0));
	vec3 metal = vec3(0.075, 0.075, 0.080) * (0.35 + light * 1.4) + warm * lamp * 0.05;
	ALBEDO = mix(col, metal, lead);
	ALPHA = mix(much, 1.0, lead);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
