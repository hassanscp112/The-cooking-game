// The small pictures in the steam over the tasting spoon, see savour.gd. They always look at whoever looks at them.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float lines = 13.0;
uniform vec2 which = vec2(-1.0);         // its lines in the sheet; the second -1: only one picture
uniform float here = 0.0;                // 0 only steam, 1 the pictures stand there
uniform float gone = 0.0;                // 1 all of it has blown away
uniform float t = 0.0;
uniform vec2 field = vec2(36.0, 30.0);   // dots of this mesh

float rnd(vec2 p) {
	return fract(52.9829189 * fract(dot(p + 7.0, vec2(0.06711056, 0.00583715))));
}

vec4 dot_of(vec2 d) {                   // d: dots, x from the middle, y up from the foot of the pictures
	d.y += gone * 3.0;
	d.x += sin(d.y * 0.55 - t * 3.0) * (1.6 * (1.0 - here) + 1.2 * gone);
	bool two = which.y > -0.5;
	float line = which.x;
	float x = d.x + 6.5;
	if (two) {
		line = d.x < 0.0 ? which.x : which.y;
		x = d.x < 0.0 ? d.x + 15.0 : d.x - 2.0;
	}
	vec2 c = floor(vec2(x, 13.0 - d.y));
	if (line < -0.5 || c.x < 0.0 || c.x > 12.0 || c.y < 0.0 || c.y > 12.0) {
		return vec4(0.0);
	}
	float turn = mod(floor(t * 2.6), 2.0);
	return textureLod(sheet, (vec2(turn * 13.0, line * 13.0) + c + 0.5) / vec2(26.0, lines * 13.0), 0.0);
}

vec4 seen(vec2 p) {
	vec2 d = floor(p);
	float r = rnd(d);
	return dot_of(d - vec2(0.0, field.y - 15.0)) * step(r, here * 1.02 - 0.01) * step(gone * 1.02 - 0.01, r);
}

void vertex() {
	mat4 m = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * field.x, (1.0 - UV.y) * field.y);
	vec4 v = seen(p);
	if (v.a < 0.1) {                     // a thin dark line around it, or nobody could read it over a pale soup
		float edge = 0.0;
		for (int i = 0; i < 8; i++) {
			edge = max(edge, seen(p + 0.36 * vec2(cos(float(i) * 0.785398), sin(float(i) * 0.785398))).a);
		}
		if (edge < 0.1) {
			discard;
		}
	}
	ALBEDO = v.a < 0.1 ? vec3(0.03, 0.022, 0.018) : v.rgb;
}
