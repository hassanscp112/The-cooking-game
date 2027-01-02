#include "tree.gdshaderinc"
#include "../trees/under.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_way : filter_linear_mipmap, repeat_enable;
uniform sampler2D coat : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D fine : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;      // what bark shows from an arm's length: red beech, green oak, blue lichen
uniform float oak = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float lies = 0.0;                                    // 1: a fallen trunk, it lies as it was put. 0: the arms of what stands follow the slope
varying vec3 here;
varying vec3 at;
varying vec3 face;
uniform float slim = 0.0;                                     // metres: what throws the shade is thinner than what is seen, or it would stand out of it
varying float gate;
varying flat mat3 stands;
varying flat float foot_;
uniform vec2 stem = vec2(1e3);                                // how far from the middle of its foot the trunk reaches, up to 2.5 m and above that (trees.gd, STEMS)

bool is_bough() {
#ifdef AFTER_INK
	return here.y > 0.3;                                       // nothing in it is thicker than an arm
#else
	return here.y > 0.6 && length(here.xz) > (here.y < 2.5 ? stem.x : stem.y);
#endif
}

void vertex() {
	here = VERTEX;
	face = NORMAL;
	stands = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX - NORMAL * slim * smoothstep(13.0, 9.0, VERTEX.y), 0.0)).xyz;
	at = foot + v + blown(foot, v, COLOR.a, 0.0);
	float low = smoothstep(1.3, 0.1, v.y);
	if (low > 0.0 && lies < 0.5) {                                           // its arms lie on the slope it stands on
		at.y += low * clamp(bed_at(at.xz).r - bed_at(foot.xz).r, -1.2, 1.2);
	}
	foot_ = foot.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	level_ = level_of(foot, INSTANCE_CUSTOM, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
#ifndef SHADOW_PASS
	if (elsewhere(FRAGCOORD.xy, level_) || (is_bough() && brushes(FRAGCOORD.xy, at, CAMERA_POSITION_WORLD))) {
		discard;
	}
#endif
	vec4 c = texture(skin, UV);
	vec3 n = normalize(face);
	vec3 round_ = normalize(cross(n, abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec2 k = texture(skin_way, UV).xy * 2.0 - 1.0;
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 m = texture(coat, here.zy / 0.55) * w.x + texture(coat, here.xz / 0.55 + 0.3) * w.y + texture(coat, here.xy / 0.55 + 0.6) * w.z;
	vec4 broad = texture(coat, here.zy / 1.9) * w.x + texture(coat, here.xz / 1.9 + 0.3) * w.y + texture(coat, here.xy / 1.9 + 0.6) * w.z;
	m = vec4(m.rgb * (0.55 + 0.9 * broad.a), m.a * 0.55 + broad.a * 0.45);
	vec3 thin = texture(fine, here.zy / 0.7).rgb * w.x + texture(fine, here.xz / 0.7 + 0.3).rgb * w.y + texture(fine, here.xy / 0.7 + 0.6).rgb * w.z;
	c.rgb *= pow(2.0 * mix(thin.r, thin.g, oak), 1.2);
	float crust = thin.b * smoothstep(0.42, 0.70, broad.a + 0.25 * (c.a - 0.5)) * (1.0 - 0.7 * oak);      // lichen sits in patches, flat on the bark
	c.rgb = mix(c.rgb, vec3(0.235, 0.265, 0.205) * (0.5 + thin.r), crust * 0.42);
	// north is where the sun never comes: algae colour that side, moss climbs it (as in great/trees/wood.gdshader)
	vec3 wn = normalize(stands * n);
	float north = 0.5 - 0.5 * wn.z / max(length(wn.xz), 0.25);
	float rag = (c.a - 0.5) * 2.4;
	float moss = smoothstep(-0.16, 0.20, -0.42 + 1.60 * pow(north, 1.2) + rag * 0.55 - here.y);
	moss = max(moss, smoothstep(0.55, 0.95, rag * 1.3 + 0.5 * north) * smoothstep(3.6, 0.9, here.y) * smoothstep(0.25, 0.7, north) * 0.9);
	moss = max(moss, top_moss * smoothstep(-0.25, 0.75, n.y + rag * 0.4));      // on stumps and fallen trunks it comes from above
	float film = clamp(north * 1.05 - 0.42 + rag * 0.75, 0.0, 1.0) * mix(0.75, 0.35, smoothstep(2.0, 14.0, here.y));
	c.rgb = mix(c.rgb, vec3(0.085, 0.108, 0.040) * (0.35 + 3.6 * c.g), film * 0.62);
	float edge = moss + (m.a - 0.5) * 0.9 + 0.15 * n.y;
	float grows = smoothstep(0.47, 0.57, edge);
	c.rgb *= 1.0 - 0.5 * smoothstep(0.28, 0.47, edge);           // it stands off the bark and darkens it at its edge
	c.rgb = under(c.rgb * tint, COLOR.g, UV, here, w, rag, grows);
	n = normalize(n + (cross(round_, n) * k.y - round_ * k.x) * (1.0 - grows) * 0.6);
	vec3 col = mix(wetted(c.rgb, 0.8), m.rgb * (1.0 + 0.55 * step(0.01, top_moss)) * mix(vec3(1.0, 0.98, 0.88), vec3(0.80, 0.94, 0.58), wood_wet.x), grows);      // low wood lies in the shade of everything, without that it is a black lump
	float bare = COLOR.b;                                       // broken, or the bark has fallen: wood with its grain up and down
	if (bare > 0.01) {
		float grain = texture(skin_way, vec2(UV.x * 5.0, UV.y * 0.35)).x - 0.5 + (texture(skin, vec2(UV.x * 3.0, UV.y * 0.22)).a - 0.5) * 0.8;
		vec3 timber = mix(vec3(0.150, 0.118, 0.082), vec3(0.160, 0.148, 0.128), smoothstep(-0.2, 0.2, grain)) * (1.0 + 1.3 * grain) * (1.0 - 0.4 * wood_wet.x);
		col = mix(col * mix(1.0, 0.45, smoothstep(0.25, 0.42, bare + 0.25 * grain)), timber, smoothstep(0.42, 0.50, bare + 0.25 * grain) * (1.0 - 0.8 * grows));
	}
	float h = at.y - foot_;
	float free = mix(0.68, 1.0, smoothstep(-0.05, 0.45, h));
	col = by_dark(col);
	ALBEDO = col;
#ifdef AFTER_INK
	ALPHA = 1.0;
#endif
	n = normalize(stands * n);
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	gate = under_crowns_up(at, CAMERA_POSITION_WORLD) * mix(0.7, 1.0, free);
	EMISSION = col * from_sky(n, sky_at(at)) * free;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * gate * wood_sun;
}
