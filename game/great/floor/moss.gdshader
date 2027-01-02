// The leaves of the moss: the same cushion drawn LAYERS times, each a little further out with fewer and fewer tips left. So its edge against the
// light is soft and deep and one can look into it, as into fur. What is farther than some metres has fewer of them and ends dot by dot.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "light.gdshaderinc"
uniform sampler2D coat : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float layers = 9.0;
uniform float high = 0.026;
uniform vec2 ends = vec2(5.0, 9.0);
uniform vec2 starts = vec2(-2.0, -1.0);
uniform float crowd = 0.0;                                     // 1: on many stones or roots, each of them drawn `layers` times one after the other
uniform float follows = 0.0;                                   // 1: on roots that go along with the ground
uniform float floor_ = 0.0;                                    // 1: on the ground itself, as this tile's tables say
uniform sampler2D lay : filter_linear, repeat_disable;
uniform sampler2D more_ : filter_linear, repeat_disable;
uniform sampler2D high_ : filter_linear, repeat_disable;
uniform vec4 tile;
varying float mossy;
varying float free_;
varying vec3 at;
varying vec3 side;
varying float up;
varying vec3 root;
varying float gate;

void vertex() {
	root = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = NORMAL;
	mossy = COLOR.g;
	free_ = COLOR.r;
	if (floor_ > 0.5) {
		vec2 t = ((root.xz - tile.xy) / 32.0 * (tile.w - 2.0) + 1.0) / tile.w;
		vec2 c = vec2(1.0 / tile.w, 0.0);
		root.y = textureLod(high_, t, 0.0).r + tile.z;
		n = normalize(vec3(textureLod(high_, t - c.xy, 0.0).r - textureLod(high_, t + c.xy, 0.0).r, 64.0 / (tile.w - 2.0), textureLod(high_, t - c.yx, 0.0).r - textureLod(high_, t + c.yx, 0.0).r));
		vec4 l = textureLod(lay, t, 0.0);
		mossy = l.b * (1.0 - 0.6 * clamp(l.r, 0.0, 1.0));
		free_ = textureLod(more_, t, 0.0).b;
	} else {
		n = normalize(mat3(MODEL_MATRIX) * n);
		if (follows > 0.5) {
			root.y += bed_at(root.xz).r - bed_at(MODEL_MATRIX[3].xz).r;
			root.y -= 0.22 * smoothstep(0.15, 0.5, spot_at(root.xz).b);
		}
		vec2 bed = bed_at(root.xz);
		mossy *= smoothstep(0.05, 0.13, root.y - bed.r + bed.g);
	}
	side = n;
	up = (mod(float(INSTANCE_ID), layers) + 1.0) / layers;
	float much = smoothstep(0.15, 0.9, mossy);
	float d = length(root - CAMERA_POSITION_WORLD);
	at = root + (n * up * high * (0.35 + 0.65 * much) + vec3(0.0, -0.25, 0.0) * up * up * high * (1.0 - abs(n.y))) * step(0.001, much);
	VERTEX = d > ends.y * 1.15 ? vec3(0.0) : (inverse(MODEL_MATRIX) * vec4(at - vec3(0.0, drop(at.xz - CAMERA_POSITION_WORLD.xz), 0.0), 1.0)).xyz;
}

float star(vec2 p) {
	// each tip stands on its own place, leaning a little
	vec2 c = floor(p);
	float best = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 q = c + vec2(float(x), float(y));
			vec2 r = fract(sin(vec2(dot(q, vec2(127.1, 311.7)), dot(q, vec2(269.5, 183.3)))) * 43758.5453);
			vec2 o = q + 0.15 + 0.7 * r - p + (r.yx - 0.5) * 0.8 * up;
			best = min(best, length(o) / (0.55 + 0.45 * r.x));
		}
	}
	return best;
}

void fragment() {
	vec3 face = normalize(side);
	vec3 wb = abs(normalize(cross(dFdx(root), dFdy(root)) + vec3(1e-9)));
	vec2 uv = wb.y > max(wb.x, wb.z) * 0.9 ? root.xz : wb.x > wb.z ? root.zy : root.xy;
	vec4 m = textureGrad(coat, uv / 1.5, dFdx(root.xz + root.yy) / 1.5, dFdy(root.xz + root.yy) / 1.5);
	float k = mossy + (m.a - 0.5) * 0.7;
	float d = length(at - CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(ends.x, ends.y, d);
	float dotted = noise_dot(FRAGCOORD.xy);
	if (k < 0.40 + 0.25 * up || star(uv * 165.0) > (0.86 - 0.66 * up * up) * mix(0.5, 1.0, m.a + 0.25) * mix(1.0, 1.35, step(layers, 5.0)) || dotted < 1.0 - fade || dotted >= smoothstep(starts.x, starts.y, d)) {
		discard;
	}
	float bright = wood_wet.x;
	vec3 col = mix(m.rgb * 0.52, m.rgb * vec3(1.16, 1.14, 1.05) + vec3(0.012, 0.014, 0.004), up);
	col *= mix(vec3(1.0), vec3(0.78, 0.95, 0.60), bright);      // wet moss is a deeper green, not a lighter one
	float free = mix(0.35, 1.0, free_);
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(face + vec3(0.0, 0.3, 0.0)));
	gate = under_crowns(at, CAMERA_POSITION_WORLD) * mix(0.35, 1.0, up);
	col = by_dark(col);
	ALBEDO = col;
	EMISSION = col * free * from_sky(face, sky_at(at));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	float l = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += clamp(l * 0.75 + 0.25, 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
