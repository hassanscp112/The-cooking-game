// A cliff hundreds of metres high, seen from hundreds of metres away. Its triangles only know the big ribs and ledges; for every half metre
// a picture says which way the rock faces along the wall and up (r, g), how much sky it sees (b), and where grass has found a ledge (a).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "light.gdshaderinc"
#include "stuff.gdshaderinc"
uniform float level = -1e6;
uniform sampler2DArray reliefs : filter_linear, repeat_disable;
uniform float which[3];
uniform vec3 tint[3];
uniform vec2 usual = vec2(0.42, 0.10);
uniform float layered = 0.25;
uniform float wet = 0.35;                                    // dark streaks where water runs down
uniform float plain = 0.0;
varying vec3 at;
varying vec3 out_;
varying flat float piece;
varying float up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = NORMAL;
	piece = floor(COLOR.r * 255.0 + 0.5);
	up = COLOR.a * 400.0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	if (eye.y < level && at.y < level) {
		discard;
	}
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec4 r = texture(reliefs, vec3(UV, piece));
	vec3 o = normalize(out_);
	vec3 along_ = normalize(cross(vec3(0.0, 1.0, 0.0), o));
	vec2 f = r.rg * 2.0 - 1.0;
	vec3 face = normalize(along_ * f.x + vec3(0.0, 1.0, 0.0) * f.y + o * sqrt(max(1.0 - dot(f, f), 0.01)));
	vec2 p = vec2(dot(at, along_), -at.y);
	vec3 a = stuff(which[0], p, far, 0.8) * tint[0];
	float bite = clamp((sqrt(dot(a, GREY)) - usual.x) / usual.y * 0.13, -0.4, 0.4);
	vec3 b = stuff(which[1], p.yx, far, 0.8) * tint[1];
	float patches = textureLod(drifting, p * 0.0045, 0.0).r * 0.7 + textureLod(drifting, p * 0.019, 0.0).r * 0.3;
	vec3 col = mix(a, b, step(0.5, smoothstep(0.42, 0.62, patches) - bite));
	float y = at.y + textureLod(drifting, vec2(p.x * 0.004, 0.2), 0.0).r * 16.0;
	float band = textureLod(drifting, vec2(y * 0.0093, 0.31), 0.0).r + 0.6 * textureLod(drifting, vec2(y * 0.041, 0.77), 0.0).r;
	col *= 1.0 + layered * (floor((band - 0.80) * 7.0 + 0.5) / 7.0) * 2.0;
	float streak = textureLod(drifting, vec2(p.x * 0.021, p.y * 0.0012), 0.0).r * 0.6 + textureLod(drifting, vec2(p.x * 0.083, p.y * 0.003 + 0.4), 0.0).r * 0.4;
	col *= 1.0 - wet * step(0.56, streak + bite * 0.12);
	vec3 g = stuff(which[2], at.xz + at.y, far, 0.8) * tint[2];
	float green = step(0.5, r.a - bite);
	col = mix(col, g, green);
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at + o * 9.0, up);
	ALBEDO = through_air(col * (from_sky(face) * r.b + from_sun(face, free * smoothstep(0.1, 0.5, r.b))), at, eye);
}
