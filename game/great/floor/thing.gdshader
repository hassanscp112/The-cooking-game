// Bark, dead wood and stone. Moss lies on them where COLOR.g says so, in cushions with torn edges; its leaves are another coat (moss.gdshader).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;
#include "light.gdshaderinc"
uniform sampler2D skin : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D coat : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec2 repeats = vec2(1.0);
uniform float all_round = 0.0;                                 // 1: laid on from three sides (stone)
uniform float crowd = 0.0;                                     // 1: many of a kind, INSTANCE_CUSTOM.x how bright, .y 1: an oak
uniform sampler2D other : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float deep = 1.0;
uniform float follows = 0.0;                                   // 1: made for level ground, each corner goes along with the ground under it
uniform vec2 ends = vec2(1e6, 2e6);                            // a crowd goes dot by dot between these distances
uniform vec2 starts = vec2(-2.0, -1.0);                        // and comes between these
varying float far_;
varying vec3 at;
varying vec3 side;
varying vec4 own;
varying float gate;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(mat3(MODEL_MATRIX) * NORMAL);
	own = crowd > 0.5 ? INSTANCE_CUSTOM : vec4(1.0, 0.0, 0.0, 0.0);
	far_ = away_from(crowd > 0.5 ? MODEL_MATRIX[3].xyz : at, MAIN_CAM_INV_VIEW_MATRIX);
	if (follows > 0.5) {
		at.y += bed_at(at.xz).r - bed_at(MODEL_MATRIX[3].xz).r - 0.22 * smoothstep(0.15, 0.5, textureLod(spot, in_spot(at.xz), 0.0).b);      // a road was laid over them
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (crowd > 0.5 && (far_ > ends.y || far_ < starts.x)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (gone(FRAGCOORD.xy, far_, starts, ends)) {
		discard;
	}
	vec3 face = normalize(side);
	vec3 col;
	vec3 n;
	float h;
	vec3 wb = pow(abs(face), vec3(6.0));
	wb /= wb.x + wb.y + wb.z;
	if (all_round > 0.5) {
		vec2 uv = wb.y > max(wb.x, wb.z) ? at.xz : wb.x > wb.z ? at.zy : at.xy;
		vec4 c = textureGrad(skin, uv * repeats, dFdx(at.xz + at.yy) * repeats, dFdy(at.xz + at.yy) * repeats);
		col = c.rgb;
		h = c.a;
		n = vec3(0.5, 0.5, 1.0);
		col *= 0.75 + 0.5 * h;
	} else {
		vec2 uv = UV * repeats;
		vec4 c = own.y > 0.5 ? texture(other, uv) : texture(skin, uv);
		col = c.rgb;
		h = c.a;
		n = texture(skin_n, uv).rgb;
	}
	vec3 v = normalize(mat3(VIEW_MATRIX) * face);
	if (all_round < 0.5) {
		vec3 t = normalize(dFdx(VERTEX) * dFdy(UV).y - dFdy(VERTEX) * dFdx(UV).y + vec3(1e-6));
		vec3 b = normalize(cross(v, t));
		v = normalize(v + (t * (n.x * 2.0 - 1.0) + b * (n.y * 2.0 - 1.0)) * deep * 0.8);
	}
	// moss: torn edges, a dark rim under the cushion
	vec3 gb = abs(normalize(cross(dFdx(at), dFdy(at)) + vec3(1e-9)));
	vec2 mu = (gb.y > max(gb.x, gb.z) * 0.9 ? at.xz : gb.x > gb.z ? at.zy : at.xy) / 1.5;
	vec4 m = textureGrad(coat, mu, dFdx(at.xz + at.yy) / 1.5, dFdy(at.xz + at.yy) / 1.5);
	vec2 bed = bed_at(at.xz);
	if (follows > 0.5) {                                       // a root that just looks out of the ground is brown of earth, only its back gets the grey of the bark
		col *= mix(vec3(0.34, 0.27, 0.20), vec3(0.72, 0.66, 0.58), smoothstep(0.015, 0.10, at.y - bed.r));
	}
	float grows = COLOR.g * smoothstep(0.05, 0.13, at.y - bed.r + bed.g);      // none under water
	float k = grows + (m.a - 0.5) * 0.7 * step(0.02, grows) - h * 0.25;
	float green = step(0.34, k);
	col *= mix(1.0, 0.55, smoothstep(0.16, 0.34, k) * (1.0 - green));
	col = mix(wetted(col, 0.9), m.rgb * mix(vec3(1.0), vec3(0.95, 1.25, 0.9), wood_wet.x), green) * own.x;
	// in the brook: wet, dark, a line of slime where the water stands
	float wet = smoothstep(0.20, 0.0, bed.g) * smoothstep(0.13, 0.03, at.y - bed.r + bed.g);
	col *= mix(vec3(1.0), vec3(0.46, 0.47, 0.43), wet);
	NORMAL = v;
	vec3 f = mat3(INV_VIEW_MATRIX) * v;
	float free = COLOR.r;
	gate = under_crowns(at, CAMERA_POSITION_WORLD) * mix(1.0, free, 0.4);
	ALBEDO = col;
	float open = sky_at(at);
	EMISSION = col * free * from_sky(f, open * (0.5 + 0.5 * free));
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * leaked(ATTENUATION, gate) * wood_sun;
}
