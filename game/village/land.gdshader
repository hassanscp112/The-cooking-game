// The ground round the village and the hills behind it. One reads what grows here out of a picture, so an edge between a way and the grass is ragged and soft and never follows the
// triangles, and the light runs smoothly over the hills. Near the eye it lies in the shade under the grass (carpet.gdshader), far off it has the grass's own colour.
// Corner: r how much sky (hills only), a the light of lanterns.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "res://look/evening.gdshaderinc"
#include "fields.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float lamp_power = 0.0;
uniform float deep = 0.74;                                    // how dark the ground is under the grass near the eye
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float d = distance(at, CAMERA_POSITION_WORLD);
	vec3 n1 = vec3(texture(gusts, p * 0.13).r, texture(gusts, p * 0.13 + 0.43).r, texture(gusts, p * 0.61 + 0.2).r) - 0.5;
	vec2 g = (p - near_at.xy) * near_at.z;
	vec2 wide = vec2(textureSize(near_map, 0));
	vec2 e = min(g, wide - g);
	float in_near = smoothstep(2.0, 14.0, min(e.x, e.y));
	vec2 bend = n1.xy * 1.7;
	vec4 f = vec4(0.0);
	vec4 m = vec4(0.0);
	if (in_near > 0.0) {
		f = field(near_map, g - 0.0 + bend * 1.6);
		m = textureLod(near_soft, (g + 0.5) / wide, 0.0);
	}
	if (in_near < 1.0) {
		vec2 gf = (p - far_at.xy) * far_at.z;
		vec2 wf = vec2(textureSize(far_map, 0));
		vec4 b = textureLod(far_soft, (gf + 0.5) / wf, 0.0);
		vec4 c = field(far_map, gf + bend * 1.2);
		c.rgb *= mix(0.42, 1.0, b.g);
		f = mix(c, f, in_near);
		m = mix(vec4(0.0, COLOR.r, b.ba), m, in_near);
	}
	vec3 grit = texture(tiles, vec3(p * 0.5, 7.0)).rgb;                    // grass
	vec3 earth = texture(tiles, vec3(p.yx * 0.5, 6.0)).rgb;
	vec2 lean = m.ba * 2.0 - 1.0076;
	vec3 face = normalize(vec3(lean.x, sqrt(max(1.0 - dot(lean, lean), 0.05)), lean.y));
	float bite = dot(grit, vec3(0.3, 0.59, 0.11));
	float green = smoothstep(0.30, 0.62, f.a + n1.z * 0.55 + (bite - 0.20) * 1.1);
	earth *= mix(vec3(1.0), vec3(0.72, 0.70, 0.68), smoothstep(0.80, 0.62, face.y));      // where it is steep it is bare and dark
	vec3 turf = f.rgb * mix(0.45 + bite * 2.7, 1.0, 0.25 + smoothstep(10.0, 40.0, d) * 0.45);
	turf *= 1.0 + n1.x * 0.34;
	turf *= mix(deep, 1.0, smoothstep(6.0, 34.0, d));
	vec3 col = mix(earth * (0.92 + n1.y * 0.3), turf, green);
	NORMAL = normalize((VIEW_MATRIX * vec4(face, 0.0)).xyz);
	vec3 left = past_people(at);
	vec3 warm = vec3(1.0, 0.60, 0.28) * (2.6 * COLOR.a * lamp_power);
	EMISSION = col * (m.g * left.x * from_sky(face) + mix(0.35, 1.0, m.g) * left.y * from_sun(at, face) + warm);
	ALBEDO = col * m.g;
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
