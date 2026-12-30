shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled, skip_vertex_transform;
#include "res://dolma/wrap.gdshaderinc"
#include "res://cooking/browning.gdshaderinc"

uniform sampler2D leaf : source_color, filter_nearest, repeat_disable;
uniform float lit = 0.0;

varying flat vec4 state;
varying flat float mine;
varying flat float shell;           // of a boiled onion
varying float inner;
varying float round_;            // how far round the roll, radians
varying float along;
varying flat float tucked;

void vertex() {
	vec3 n;
	float over;
	float s = INSTANCE_CUSTOM.x;
	mine = fract(INSTANCE_CUSTOM.z);
	shell = step(1.99, INSTANCE_CUSTOM.z);
	vec3 p = wrapped(vec2(VERTEX.x * WIDE, (0.5 - VERTEX.z) * LONG), s, INSTANCE_CUSTOM.y, mine, shell, n, over);
	inner = over;
	round_ = (clamp(s, 0.0, 1.0) * LONG - (0.5 - VERTEX.z) * LONG) / girth(INSTANCE_CUSTOM.y, s);
	along = p.x / HALF;
	tucked = smoothstep(0.4, 0.8, s);
	float lies = INSTANCE_CUSTOM.w;
	vec3 at = vec3(p.x, p.z, -p.y);
	float far = max(p.y - 0.035, 0.0) / LONG;              // it hangs down in front of the fingers and at its sides
	at.y -= (1.0 - lies) * (0.075 * pow(far, 1.5) + 3.2 * p.x * p.x);
	at.z += (1.0 - lies) * 0.030 * far * far;
	vec3 nn = vec3(n.x, n.z, -n.y);
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(nn, 0.0)).xyz);
	UV = vec2((UV.x + floor(INSTANCE_CUSTOM.z)) * 0.25, UV.y);
	state = COLOR;
}

void fragment() {
	vec4 c = texture(leaf, UV);
	if (c.a < 0.5) {
		discard;
	}
	float spot = fract(sin(dot(floor(UV * vec2(128.0, 32.0)), vec2(12.99, 78.23)) + mine * 40.0) * 43758.5);
	if (state.b > 0.02) {                                  // torn open along its back: one sees what is in it
		float px = floor(along * 26.0);
		float rough = fract(sin(px * 12.99 + mine * 91.0) * 43758.5);
		float bend = 0.16 * sin(along * 2.2 + mine * 20.0);
		float off = abs(mod(round_ - 3.14159 - (mine - 0.5) * 1.1 - bend + 3.14159, 6.28318) - 3.14159);
		float wide = state.b * (0.30 + 0.62 * (1.0 - along * along)) * (0.88 + 0.24 * rough) - 0.05;
		if (off < wide && abs(along) < 0.35 + 0.65 * state.b) {
			discard;
		}
	}
	vec3 leafy = c.rgb * mix(0.90, 1.12, mine);
	float deep = smoothstep(0.80, 1.0, abs(along)) * (0.62 + 0.38 * sin(round_ * 5.0 + mine * 30.0 + sin(round_ * 2.0)));       // the tucks at its ends
	leafy *= 1.0 - 0.55 * deep * tucked * (1.0 - 0.6 * shell);
	// in the pot a leaf goes dark and its veins sink into it; an onion gets glassy, and what is in it shines through
	vec3 dark = mix(leafy, vec3(0.100, 0.100, 0.022) * (0.8 + 0.4 * mine), 0.42) * vec3(0.90, 0.86, 0.60);
	float blot = sin(along * 5.0 + mine * 40.0) * sin(round_ * 2.3 + mine * 11.0) + 0.6 * sin(along * 13.0 + round_ * 3.0 + mine * 70.0) + 0.15 * (spot - 0.5);
	vec3 glassy = mix(mix(leafy, vec3(0.62, 0.43, 0.20), 0.55), vec3(0.44, 0.15, 0.06), smoothstep(-0.7, 1.4, blot) * 0.60);
	leafy = mix(leafy, mix(dark, glassy, shell), state.r);
	leafy = mix(leafy, leafy * mix(vec3(1.18, 0.80, 0.50), vec3(1.02, 0.50, 0.30), shell) + vec3(0.016, 0.0, 0.0), state.a * mix(0.55, 0.75, shell));     // onions drink the red
	ALBEDO = browned(leafy, state.g, spot) * (1.0 + 0.35 * lit);
	ROUGHNESS = mix(0.75, 0.30, state.a);
	SPECULAR = mix(0.2, 0.55, state.a);
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
}
