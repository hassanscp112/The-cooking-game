// Morning mist: torn low banks that lie on the water before the sun is high, and slowly go with the wind.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float level = -1e6;
uniform float much = 0.5;
varying vec3 at;
varying flat float luck;

void vertex() {
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at);
	vec2 to = (CAMERA_POSITION_WORLD.xz - land_at.xz) - mid.xz;
	vec3 right = normalize(vec3(to.y, 0.0, -to.x));
	luck = INSTANCE_CUSTOM.x;
	at = mid + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, (VERTEX.y + 0.5) * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	if (eye.y < level) {
		discard;
	}
	float far = distance(at, eye);
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float t = TIME * 0.006;
	float n = textureLod(drifting, vec2(UV.x * 0.55 + luck * 7.0 + t, y * 0.10 + luck * 3.0), 0.0).r * 0.65 + textureLod(drifting, vec2(UV.x * 1.7 + luck * 13.0 + t * 1.8, y * 0.35 - t), 0.0).r * 0.35;
	float top = smoothstep(0.32, 0.72, n) * (1.0 - x * x);
	float a = smoothstep(top, top * 0.25, y) * smoothstep(0.0, 0.25, top) * much;
	a *= smoothstep(8.0, 40.0, far) * smoothstep(0.0, 0.34, y);       // thin at the water, or it ends there in a hard line
	a = floor(a * 6.0 + rnd(FRAGCOORD.xy)) / 6.0 * 0.80;       // its edge is grainy like everything here, never a soft smear
	if (a < 0.02) {
		discard;
	}
	vec3 look = (at - eye) / far;
	vec3 col = mix(air, sky_up, 0.35) + air_glow * pow(max(dot(look, sun_to), 0.0), 4.0) + sun_light * sun_free(at, 3.0) * 0.10;
	ALBEDO = through_air(min(col, vec3(0.95)), at, eye);
	ALPHA = a;
}
