// The yolk: a drop that holds itself together, wobbles, and shines. It gets paler and duller as it sets. Broken, it runs out flat
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;
#include "res://pan/egg.gdshaderinc"
#include "res://liquid/wet.gdshaderinc"
uniform vec2 sway = vec2(0.0);           // how far its top leans, metres
uniform float squash = 0.0;              // and how much flatter it is right now
uniform float veil = 0.0;                // a skin of white over it, after a lid or a turn
uniform float gone = 0.0;
uniform vec3 warmth = vec3(0.52, 0.35, 0.15);
varying vec3 at;
varying vec3 up;
varying vec2 p;
varying float y;

vec3 place(vec3 u) {
	float a = atan(u.z, u.x);
	float run = yolk.w;
	float r = yolk.x * (1.0 + run * (0.16 * sin(a * 3.0 + 1.0) + 0.11 * sin(a * 5.0 + 4.0) + 0.07 * sin(a * 8.0))) * (1.0 + 0.10 * squash);
	vec2 q = u.xz * r;
	vec4 k = egg_ray(fract(atan(yolk_at.y + q.y, yolk_at.x + q.x) / TAU + 1.0));
	vec2 w = yolk_at + q;
	float far = length(w);
	w *= min(1.0, k.x * 0.90 / max(far, 0.0001));            // it stays in its white
	float h = yolk.y * (1.0 - 0.30 * squash) * mix(1.0, 0.45, over);
	float up_ = pow(max(u.y, 0.0), mix(1.0, 0.45, run));
	w += sway * u.y * u.y;
	return vec3(w.x, high * 0.55 + h * up_, w.y);
}

void vertex() {
	vec3 u = VERTEX;
	vec3 t = normalize(abs(u.y) > 0.95 ? cross(u, vec3(1.0, 0.0, 0.0)) : cross(u, vec3(0.0, 1.0, 0.0)));
	vec3 s = cross(u, t);
	vec3 v = place(u);
	vec3 n = normalize(cross(place(normalize(u + s * 0.12)) - v, place(normalize(u + t * 0.12)) - v));
	n = dot(n, u) < 0.0 ? -n : n;
	p = v.xz;
	y = u.y;
	VERTEX = v;
	NORMAL = n;
	at = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	up = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
}

void fragment() {
	if (gone > 0.0 && p.x + 0.006 * sin(p.y * 260.0) + 0.004 * sin(p.y * 610.0) > mix(0.075, -0.075, gone)) {
		discard;
	}
	float firm = yolk.z;
	vec3 raw = mix(vec3(0.86, 0.335, 0.012), vec3(1.0, 0.56, 0.040), smoothstep(0.05, 0.95, y));
	raw = mix(raw, vec3(0.90, 0.72, 0.42), (1.0 - smoothstep(0.02, 0.20, y + (egg_noise(p * 210.0) - 0.5) * 0.14)) * smoothstep(0.35, 0.9, mid) * (1.0 - yolk.w) * 0.65);      // where the white climbs up on it
	vec3 hard = vec3(0.86, 0.58, 0.17) * (0.90 + 0.16 * egg_noise(p * 330.0));
	vec3 c = mix(raw, hard, smoothstep(0.15, 1.0, firm));
	c = mix(c, vec3(0.80, 0.68, 0.50), veil * (0.45 + 0.25 * egg_noise(p * 210.0)));
	vec4 m = mirror(normalize(up), normalize(CAMERA_POSITION_WORLD - at), 1.0);
	float shine = 1.0 - 0.75 * smoothstep(0.2, 1.0, firm);
	ALBEDO = c;
	SPECULAR = 0.5 * shine;
	ROUGHNESS = mix(0.22, 0.6, firm);
	EMISSION = vec3(1.0, 0.84, 0.60) * (m.x * 0.50 + m.y * m.y * 0.04) * shine;
	IRRADIANCE = vec4(warmth, 1.0);
}
