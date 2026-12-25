// Dough: soft skin, light that sinks in a little, and finger marks that move with it.
// UV: its picture, which stretches and folds with it (alpha: how high its lumps stand). UV2: the finger marks. COLOR.r: how thick it is there.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D marks : filter_linear, repeat_disable;
uniform vec3 held_at = vec3(0.0);
uniform float sag = 0.0;
uniform float hang = 1.3;
uniform float kneaded = 0.0;            // 0 rough and shaggy .. 1 smooth and springy
uniform float flour = 0.35;             // how much dry flour sticks to it

uniform float swap = 0.0;               // how far its picture, laid on anew, has taken over

varying vec2 anew;

void vertex() {
	anew = CUSTOM0.xy;
	float d = distance(VERTEX.xz, held_at.xz);
	VERTEX.y -= sag * d * d * hang;           // lifted by its edge, the rest hangs down
}

vec4 skin(vec2 a, vec2 b) {
	vec4 p = texture(paint, a);
	if (swap > 0.0) {
		p = mix(p, texture(paint, b), swap);
	}
	return p;
}

void fragment() {
	vec4 p = skin(UV, anew);
	float rough = 1.0 - kneaded;
	const float w = 3.0 / 256.0;
	float lx = skin(UV + vec2(w, 0.0), anew + vec2(w, 0.0)).a - skin(UV - vec2(w, 0.0), anew - vec2(w, 0.0)).a;
	float ly = skin(UV + vec2(0.0, w), anew + vec2(0.0, w)).a - skin(UV - vec2(0.0, w), anew - vec2(0.0, w)).a;
	const float e = 1.0 / 72.0;
	float m = texture(marks, UV2).r;
	float mx = texture(marks, UV2 + vec2(e, 0.0)).r - texture(marks, UV2 - vec2(e, 0.0)).r;
	float my = texture(marks, UV2 + vec2(0.0, e)).r - texture(marks, UV2 - vec2(0.0, e)).r;
	vec3 c = p.rgb;
	c = mix(c, vec3(dot(c, vec3(0.333))) * vec3(1.13, 1.0, 0.78), 0.35 * kneaded);                  // worked dough is paler and even
	c *= 1.0 - 0.30 * rough * (1.0 - smoothstep(0.10, 0.55, p.a));                                  // clefts between the lumps
	c = mix(c, vec3(0.80, 0.755, 0.66), flour * smoothstep(0.50, 0.72, p.a) * (0.35 + 0.35 * smoothstep(0.0, 0.6, NORMAL.y)));
	c = mix(c, c * vec3(0.72, 0.60, 0.48), smoothstep(0.05, 0.9, m) * 0.75);
	c *= mix(0.86, 1.0, COLOR.r);             // a thin sheet lets the wood show through
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.12 + 0.18 * kneaded;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(mx, 0.0, my, 0.0)).xyz * 2.2 - (VIEW_MATRIX * MODEL_MATRIX * vec4(lx, 0.0, ly, 0.0)).xyz * (0.25 + 1.5 * rough));
}
