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

void vertex() {
	vec3 n;
	float over;
	float s = INSTANCE_CUSTOM.x;
	mine = fract(INSTANCE_CUSTOM.z);
	vec3 p = wrapped(vec2(VERTEX.x * WIDE, (0.5 - VERTEX.z) * LONG), s, INSTANCE_CUSTOM.y, mine, n, over);
	inner = over;
	round_ = (clamp(s, 0.0, 1.0) * LONG - (0.5 - VERTEX.z) * LONG) / girth(INSTANCE_CUSTOM.y, s);
	along = p.x / HALF;
	float lies = INSTANCE_CUSTOM.w;
	vec3 at = vec3(p.x, p.z, -p.y);
	at.y += (1.0 - lies) * (0.05 + 0.9 * abs(p.x) * (1.0 - lies));      // it sails down
	vec3 nn = vec3(n.x, n.z, -n.y);
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(nn, 0.0)).xyz);
	shell = step(1.99, INSTANCE_CUSTOM.z);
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
		float bend = 0.22 * sin(along * 3.1 + mine * 20.0) + 0.10 * sin(along * 9.0 + mine * 50.0);
		float off = abs(mod(round_ - 3.14159 - (mine - 0.5) * 1.1 - bend + 3.14159, 6.28318) - 3.14159);
		float wide = state.b * (0.30 + 0.62 * (1.0 - along * along)) * (0.72 + 0.5 * rough) - 0.05;
		if (off < wide && abs(along) < 0.35 + 0.65 * state.b) {
			discard;
		}
	}
	vec3 leafy = c.rgb * mix(0.90, 1.12, mine);
	vec3 done = mix(leafy * vec3(0.86, 0.80, 0.58) + vec3(0.012, 0.006, 0.0), leafy * vec3(0.93, 0.85, 0.64), shell);
	leafy = mix(leafy, done, state.r);
	leafy = mix(leafy, leafy * mix(vec3(1.15, 0.62, 0.42), vec3(1.10, 0.58, 0.48), shell) + vec3(0.02, 0.0, 0.0), state.a * mix(0.45, 0.62, shell));     // onions drink the red
	ALBEDO = browned(leafy, state.g, spot) * (1.0 + 0.35 * lit);
	ROUGHNESS = mix(0.75, 0.32, state.a);
	SPECULAR = mix(0.2, 0.6, state.a);
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
}
