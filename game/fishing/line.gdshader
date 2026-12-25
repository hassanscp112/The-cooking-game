// The fishing line: a ribbon as thin as one dot of the picture, laid through the points FishLine gives it.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;

uniform vec3 pts[12];
uniform vec3 tint : source_color = vec3(0.66, 0.60, 0.46);
uniform float last = 11.0;                                    // the string is drawn up to here

vec3 on(float x) {
	x = clamp(x, 0.0, last);
	int i = int(min(floor(x), 10.0));
	float t = x - float(i);
	vec3 a = pts[max(i - 1, 0)];
	vec3 b = pts[i];
	vec3 c = pts[i + 1];
	vec3 d = pts[min(i + 2, 11)];
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}

void vertex() {
	vec3 p = on(UV.x);
	vec3 way = on(UV.x + 0.2) - on(UV.x - 0.2);
	vec3 to = CAMERA_POSITION_WORLD - p;
	vec3 side = cross(way, to);
	side = length(side) > 1e-6 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	VERTEX = p + side * UV.y * max(0.0016, length(to) * 0.0021);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = tint;
}
