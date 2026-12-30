// Bushes and small trees that hold on to the towers: pictures that face the eye. The table of shade knows nothing of a wall, so each brings its own:
// the first lucky number holds its tone (0 to 15) and how much sky it sees (16 steps), the second one bit for each of the eight hours in which the sun reaches it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 2.0);
uniform vec3 first = vec3(0.1, 0.14, 0.1);
uniform vec3 second = vec3(0.3);
uniform vec3 third = vec3(0.2);
uniform float level = -1e6;
varying vec3 at;
varying flat vec3 right;
varying flat vec4 mine;                                       // tone, sky, sun, how high its foot
varying float up;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	at = foot + right * VERTEX.x * s + vec3(0.0, VERTEX.y * s, 0.0);
	up = VERTEX.y;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	UV = (UV + vec2(floor(INSTANCE_CUSTOM.z * 255.0 + 0.5), floor(INSTANCE_CUSTOM.w * 255.0 + 0.5))) / cells;
	int a = int(INSTANCE_CUSTOM.x + 0.5);
	int b = int(INSTANCE_CUSTOM.y + 0.5);
	float sun = 0.0;
	for (int i = 0; i < 4; i++) {
		sun += hours_a[i] * float((b >> i) & 1) + hours_b[i] * float((b >> (i + 4)) & 1);
	}
	mine = vec4(float(a & 15) / 15.0, float(a >> 4) / 15.0, sun, foot.y);
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.45 || ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level)) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec2 f = c.gb * 2.0 - 1.0;
	vec3 out_ = normalize(vec3(eye.x - at.x, 0.0, eye.z - at.z));
	vec3 face = normalize(right * f.x + vec3(0.0, f.y, 0.0) + out_ * sqrt(max(1.0 - dot(f, f), 0.02)));
	vec3 col = mix(mix(first, third, mine.x), second, smoothstep(0.30, 0.75, c.r)) * (0.80 + 0.36 * fract(mine.x * 7.3));
	float sun = mine.z;
	if (clouds.x > 0.0) {
		vec2 q = (at.xz - sun_to.xz / max(sun_to.y, 0.2) * at.y) * clouds.y + clouds.zw;
		sun *= 1.0 - clouds.x * smoothstep(0.42, 0.62, textureLod(drifting, q, 0.0).r);
	}
	col *= from_sky(face) * mix(0.35, 1.0, mine.y) * mix(0.62, 1.0, smoothstep(0.0, 0.7, up)) + from_sun(face, sun);
	ALBEDO = through_air(col, at, eye);
}
