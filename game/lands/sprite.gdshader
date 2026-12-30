// Trees a long way off: two triangles each that always face the eye, with a picture that says which stuff is where and which way it faces
// (tools/art/lands/sprites.py). r: how much of the second stuff, g and b: which way it faces across and up, a: there.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "light.gdshaderinc"
uniform sampler2D sheet : filter_nearest_mipmap, repeat_disable;
uniform vec2 cells = vec2(4.0, 2.0);
uniform vec3 first = vec3(0.1, 0.14, 0.1);
uniform vec3 second = vec3(0.8);
uniform vec3 third = vec3(0.2);
uniform float level = -1e6;
uniform vec3 calm = vec3(0.0, 200.0, 800.0);                 // far away the second stuff is only a share of the whole (x) and no longer single dots: from y to z metres
varying vec3 at;
varying flat vec3 right;
varying flat vec2 luck;
varying float up;

void vertex() {
	vec3 foot = (MODEL_MATRIX[3].xyz - land_at);
	vec3 to = (CAMERA_POSITION_WORLD - land_at) - foot;
	right = normalize(vec3(to.z, 0.0, -to.x));
	float s = length(MODEL_MATRIX[1].xyz);
	at = foot + right * VERTEX.x * s + vec3(0.0, VERTEX.y * s, 0.0);
	up = VERTEX.y * s;
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
	UV = (UV + vec2(floor(INSTANCE_CUSTOM.z * 255.0 + 0.5), floor(INSTANCE_CUSTOM.w * 255.0 + 0.5))) / cells;
	luck = INSTANCE_CUSTOM.xy;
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
	float white = mix(smoothstep(0.35, 0.65, c.r), calm.x, smoothstep(calm.y, calm.z, distance(at, eye)) * step(0.001, calm.x) * 0.8);
	vec3 col = mix(mix(first, third, luck.x), second, white) * (0.82 + 0.36 * luck.y);
	float free = sun_free(at + face * 0.5, up + 1.2);
	float sky = leafy(at, up);
	col *= from_sky(face) * under_leaves(sky) * mix(0.7, 1.0, clamp(up * 0.3, 0.0, 1.0)) + from_sun(face, free);
	ALBEDO = through_leaves(col, at, eye, sky);
}
