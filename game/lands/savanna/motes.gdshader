// Dust and seeds over the dry grass: a box of them goes along with the eye. One only sees them against a low sun.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://lands/light.gdshaderinc"
uniform float much = 0.5;
uniform vec3 box = vec3(22.0, 4.5, 22.0);
varying vec3 at;
varying float shine;

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 mid = eye + vec3(ahead.x * box.x * 0.42, 0.35, ahead.z * box.z * 0.42);
	vec3 p = VERTEX * box;
	float l = UV2.x;
	p.xz += vec2(0.92, 0.39) * TIME * (0.35 + 0.5 * l) + 0.5 * vec2(sin(TIME * (0.5 + l) + l * 40.0), cos(TIME * (0.4 + l) + l * 70.0));
	p.y += TIME * 0.05 * (l - 0.4) + 0.35 * sin(TIME * (0.6 + 0.5 * l) + l * 90.0);
	at = mid + mod(p - mid + box * 0.5, box) - box * 0.5;
	float d = distance(at, eye);
	vec2 e = abs(at.xz - mid.xz) / (box.xz * 0.5);
	vec3 look = (at - eye) / d;
	float against = pow(max(dot(look, sun_to), 0.0), 3.0);
	shine = (0.10 + 0.90 * against) * smoothstep(0.62, 0.25, sun_to.y) * sun_free(at, 1.5) * smoothstep(1.0, 0.75, max(e.x, e.y)) * smoothstep(0.6, 2.0, d) * step(UV2.y, much);
	float size = max(0.008, d * 0.0017) * step(0.03, shine);
	VERTEX = at + (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * size;
}

void fragment() {
	ALBEDO = min(sun_light * vec3(0.95, 0.85, 0.66) + sky_up * 0.25, vec3(1.0));
	ALPHA = shine * 0.62;
}
