#include "air.gdshaderinc"
#include "haze.gdshaderinc"
#include "level.gdshaderinc"
#include "under.gdshaderinc"
// Trunks, roots and boughs (wood.gdshader, wood_thin.gdshader). The skin is one picture for the whole trunk; its fourth channel makes the rims of moss ragged, and the moss is a stuff of its own laid on from three sides.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_way : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap, repeat_enable;
uniform float moss_much = 1.0;                                // 0 none, 1 as painted
uniform float wet = 0.0;                                      // 1: it rains, bark gets dark and moss bright
uniform vec3 tint : source_color = vec3(1.0);
uniform float slim = 0.0;                                     // metres: the plain shape that throws the shade is drawn in by so much at the trunk, or it stands out of the fine one and shades it
varying vec3 at;
varying vec3 face;
varying vec3 seen_at;
varying flat vec3 ax;                                        // the tree's own axes: in fragment() a tree of a crowd doesn't know how it stands
varying flat vec3 ay;
varying flat vec3 az;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	at = VERTEX;
	face = NORMAL;
	ax = MODEL_NORMAL_MATRIX[0];
	ay = MODEL_NORMAL_MATRIX[1];
	az = MODEL_NORMAL_MATRIX[2];
	vec3 o = blown(foot, v, COLOR.a, 0.0);
	seen_at = foot + v + o;
	VERTEX -= NORMAL * slim * smoothstep(13.0, 9.0, VERTEX.y);
	VERTEX += (vec4(o, 0.0) * MODEL_MATRIX).xyz / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	level_ = level_of(foot, INSTANCE_CUSTOM, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	VERTEX = on_planet(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
}

vec4 mossy(vec3 p, vec3 w) {
	return texture(moss, p.zy * 1.1) * w.x + texture(moss, p.xz * 1.1 + 0.3) * w.y + texture(moss, p.xy * 1.1 + 0.6) * w.z;
}

void fragment() {
#ifndef SHADOW_PASS
	if (elsewhere(FRAGCOORD.xy, level_)) {
		discard;
	}
#endif
	vec4 c = texture(skin, UV);
	vec3 n = normalize(face);
	vec3 round_ = normalize(cross(n, abs(n.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(round_, n);
	vec2 k = texture(skin_way, UV).xy * 2.0 - 1.0;
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 m = mossy(at, w);
	// north is where the sun never comes: algae colour that side, moss climbs it
	mat3 stands = mat3(ax, ay, az);
	vec3 wn = normalize(stands * n);
	float north = 0.5 - 0.5 * wn.z / max(length(wn.xz), 0.25);
	float rag = (c.a - 0.5) * 2.4;
	float coat = smoothstep(-0.16, 0.20, -0.42 + 1.50 * pow(north, 1.2) + rag - at.y);
	coat = max(coat, smoothstep(0.55, 0.95, rag * 1.3 + 0.5 * north) * smoothstep(3.6, 0.9, at.y) * smoothstep(0.25, 0.7, north) * 0.9);
	coat = max(coat, top_moss * smoothstep(-0.25, 0.75, n.y + rag * 0.5));
	float grows = smoothstep(0.42, 0.62, coat * moss_much + (m.a - 0.5) * 0.7 + 0.15 * n.y);
	float film = clamp(north * 1.05 - 0.42 + rag * 0.75, 0.0, 1.0) * mix(0.75, 0.35, smoothstep(2.0, 14.0, at.y));
	c.rgb = mix(c.rgb, vec3(0.085, 0.108, 0.040) * (0.35 + 3.6 * c.g), film * 0.62);
	n = normalize(n - round_ * k.x * (1.0 - grows) * 0.6 + up * k.y * (1.0 - grows) * 0.6);
	c.rgb = under(c.rgb, COLOR.g, UV, at, w, rag, grows);
	vec3 col = mix(c.rgb * tint * (1.0 - 0.45 * wet), m.rgb * (1.0 + 0.5 * wet), grows);
	col *= mix(1.0, 0.72, grows * smoothstep(0.62, 0.40, m.a));
	float bare = COLOR.b;                                       // broken, or the bark has fallen: grey-brown wood with its grain up and down
	if (bare > 0.01) {
		float grain = texture(skin_way, vec2(UV.x * 5.0, UV.y * 0.35)).x - 0.5 + (texture(skin, vec2(UV.x * 3.0, UV.y * 0.22)).a - 0.5) * 0.8;
		vec3 timber = mix(vec3(0.150, 0.118, 0.082), vec3(0.160, 0.148, 0.128), smoothstep(-0.2, 0.2, grain)) * (1.0 + 1.3 * grain) * (1.0 - 0.4 * wet);
		float gone = smoothstep(0.42, 0.50, bare + 0.25 * grain);
		col = mix(col * mix(1.0, 0.45, smoothstep(0.25, 0.42, bare + 0.25 * grain) * (1.0 - grows)), timber, gone * (1.0 - 0.8 * grows));
	}
	ALBEDO = col;
#ifdef AFTER_INK
	ALPHA = 1.0;                                               // only so that it is drawn late
#endif
	wn = normalize(stands * n);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = col * from_sky(wn, COLOR.r) * 1.25;              // pale bark throws much of it on to the next trunk
	ROUGHNESS = 1.0;
	FOG = hazy(seen_at, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
