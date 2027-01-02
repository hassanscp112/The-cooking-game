shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://look/as_written.gdshaderinc"
#include "stuff.gdshaderinc"
// Takes the pictures: what colour (ways false) or which way it faces, seen from the camera (ways true)
uniform bool ways = false;
uniform bool from_top = false;
uniform vec4 crown;                                            // the sun makes dark hollows between the outer leaves. A picture can't, so what lies deeper in the crown is darker in it
varying vec3 n_;
varying float up;
varying flat float luck_;
varying float deep;

void vertex() {
	n_ = mat3(MODEL_MATRIX) * NORMAL;
	up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	luck_ = INSTANCE_CUSTOM.z;
	deep = length((VERTEX - vec3(0.0, crown.x, 0.0)) / crown.yzy);
}

void fragment() {
	vec4 c = stuff(UV, 0.0);
	if (c.a < 0.42) {
		discard;
	}
	c.rgb *= leaves ? mix(0.42, 1.06, smoothstep(0.50, 0.92, deep)) : 0.7;
	vec3 n = normalize(n_);
	n = from_top ? vec3(n.x, n.z, n.y) : (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ALBEDO = as_written(ways ? n * 0.5 + 0.5 : clamp(c.rgb * (from_top ? shady(up) * smoothstep(2.0, 16.0, up) * (1.0 + (luck_ - 0.5) * 0.5) : shady(up)), 0.0, 1.0));
}
