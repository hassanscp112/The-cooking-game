// The hollow of the tasting spoon: first what was scooped up, then your own dark hood in it and what it thinks of that.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform sampler2D hoods : source_color, filter_nearest, repeat_disable;     // four cooks side by side
uniform sampler2D faces : source_color, filter_nearest, repeat_disable;     // see travelers/face.gd
uniform vec2 sheet = vec2(2.0, 15.0);
uniform vec2 which = vec2(0.0);
uniform vec2 size = vec2(0.05);          // of this mesh, metres
uniform vec2 up = vec2(0.0, 1.0);        // which way is up for whoever looks into it
uniform vec3 colour : source_color = vec3(0.5, 0.3, 0.1);
uniform float seat = 0.0;
uniform float seen = 0.0;                // 0 soup, 1 the hood
uniform float lit = 0.0;                 // how many dots of the face are there

const float PICTURE = 0.0765;             // metres one hood is wide in here
const float FACE = 0.0280;               // and the face in it
const vec2 MIDDLE = vec2(0.5, 0.575);    // of the face, on the picture

float rnd(vec2 p) {
	return fract(52.9829189 * fract(dot(p + 7.0, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	if (length(p / (size * 0.5)) > 1.0) {
		discard;
	}
	vec2 q = vec2(dot(p, vec2(-up.y, up.x)), -dot(p, up));               // to the right and down, as you see it
	vec2 dots = floor((q / FACE + 0.5) * 22.0);
	vec2 h = MIDDLE + q / PICTURE;
	vec3 hood = vec3(0.012, 0.010, 0.014);
	if (h.x > 0.0 && h.x < 1.0 && h.y > 0.0 && h.y < 1.0) {
		vec4 c = textureLod(hoods, vec2((seat + h.x) * 0.25, h.y), 0.0);
		hood = mix(hood, c.rgb, c.a);
	}
	vec3 face = vec3(0.0);
	if (dots.x >= 0.0 && dots.x < 22.0 && dots.y >= 0.0 && dots.y < 22.0 && rnd(dots) * 0.98 < lit) {
		face = textureLod(faces, (which * 22.0 + dots + 0.5) / (sheet * 22.0), 0.0).rgb;
	}
	bool there = rnd(floor(p * 700.0)) * 0.98 < seen;                    // it comes up dot by dot, like the faces
	ALBEDO = there ? hood * 0.7 : colour;
	EMISSION = there ? hood * hood * 0.9 + hood * 0.25 + face : vec3(0.0);
	ROUGHNESS = there ? 0.8 : 0.25;
	SPECULAR = there ? 0.1 : 0.5;
}
