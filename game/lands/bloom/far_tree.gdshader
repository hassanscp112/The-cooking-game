// The trees of the flower hills a long way off: two triangles that face the eye, with a picture that says how open each spot lies (r) and which way it faces (g, b).
// Cells 0 to 2 are trees in blossom, 3, 4 and 7 oaks, 5 a thorn, 6 a hawthorn in flower: each has its own tone. After lands/meadow/far_tree.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "../light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 2.0);
uniform vec3 dark[4];                                        // blossom, oak, thorn, hawthorn in flower: in the shade
uniform vec3 light[4];                                       // and in the light
uniform vec3 stem = vec3(0.150, 0.125, 0.105);
varying vec3 at;
varying flat vec3 right;
varying flat vec3 luck;
varying flat float high;
varying float up;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	high = length(MODEL_MATRIX[1].xyz);
	at = foot + right * VERTEX.x * high + vec3(0.0, VERTEX.y * high, 0.0);
	up = VERTEX.y;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	vec2 cell = vec2(floor(INSTANCE_CUSTOM.z * 255.0 + 0.5), floor(INSTANCE_CUSTOM.w * 255.0 + 0.5));
	UV = (UV + cell) / cells;
	float n = cell.x + cell.y * cells.x;
	luck = vec3(INSTANCE_CUSTOM.xy, n < 2.5 ? 0.0 : (n < 4.5 || n > 6.5 ? 1.0 : (n < 5.5 ? 2.0 : 3.0)));
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.45) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec2 f = c.gb * 2.0 - 1.0;
	vec3 out_ = normalize(vec3(eye.x - at.x, 0.0, eye.z - at.z));
	vec3 face = normalize(right * f.x + vec3(0.0, f.y, 0.0) + out_ * sqrt(max(1.0 - dot(f, f), 0.02)));
	int k = int(luck.z + 0.5);
	vec3 a = dark[k];
	vec3 b = light[k] * mix(vec3(1.0), vec3(1.12, 1.0, 0.86), luck.x);
	vec3 col = mix(mix(a, b, 0.35), b, smoothstep(0.15, 0.75, c.r)) * (0.82 + 0.36 * luck.y);
	col = mix(col, stem, step(c.r, 0.06) * step(up, 0.45));
	float free = sun_free(at, up * high * 0.4 + high * 0.75);
	float lit = clamp(dot(face, sun_to) * 0.75 + 0.25, 0.0, 1.0);
	float through = pow(max(dot(-out_, sun_to), 0.0), 3.0) * c.r * 0.5;
	col *= from_sky(face) * mix(0.55, 1.0, c.r) + sun_light * (lit * mix(0.5, 1.0, c.r) + through) * free;
	ALBEDO = through_air(col, at, eye);
}
