shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled, cull_back, shadows_disabled;
#include "res://grey.gdshaderinc"
#include "res://wood.gdshaderinc"
uniform float kind;
varying vec3 tree;                                // luck, how much wood round it, how high up in it
varying highp vec3 at;
varying float there;

void vertex() {
	tree = vec3(INSTANCE_CUSTOM.xy, VERTEX.y);
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float d = distance(foot.xz, g_eye.xz) + (INSTANCE_CUSTOM.x - 0.5) * 12.0;
	there = (1.0 - smoothstep(RING_IN, RING_OUT, d)) * g_trees;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = w - vec3(0.0, drop(foot.xz - g_eye.xz), 0.0);
	VERTEX.y -= drop(foot.xz - g_eye.xz) / MODEL_MATRIX[1].y;
	if (there <= 0.0) VERTEX = vec3(0.0);
}

void fragment() {
	if (there < 1.0 && dotted(FRAGCOORD.xy, there, false)) discard;
	float low = tree.y * (1.0 - smoothstep(0.35, 0.75, tree.z));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 col = vec3(tree_tone(kind, tree.x));
	vec4 f = haze(at);
	EMISSION = mix(col * tree_sky(n, UV.x, low), f.rgb, f.a);
	ALBEDO = col * tree_sun(UV.x, low) * (1.0 - f.a);
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += g_sun_col * clamp(dot(NORMAL, LIGHT) * 0.85 + 0.15, 0.0, 1.0);
	else DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0);
}
