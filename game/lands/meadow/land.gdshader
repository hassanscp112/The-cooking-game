// The ground of the farm meadow: what grows on each field, and over it by a second map the way's bare earth, the brook's stones, mud and old leaves.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "../light.gdshaderinc"
#include "../stuff.gdshaderinc"
#include "fields.gdshaderinc"
#include "breeze.gdshaderinc"
uniform sampler2D lies : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float wide = 512.0;
uniform float over_tile[4];
uniform vec3 over_tint[4];
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (not_mine(at.xz)) {
		discard;
	}
	vec2 uv = on_faces(at.xz, wide);
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	float along = max(dot(-look, face), 0.05);
	vec2 torn = (textureLod(grit, at.xz * 0.31, 0.0).rg - 0.25) * (wide > 1000.0 ? 2.4 : 1.1);      // no field has an edge like a ruler
	vec2 field = field_at(own_xz(at.xz + torn), wide);
	int id = crop_of(field.x);
	vec2 lay = at.xz;
	float bare = 0.0;
	if (wide < 1000.0 && far < 60.0) {                       // the bank of the brook: painted from its side, or its blades would be long smears; earth shows between them
		vec3 real = abs(normalize(cross(dFdx(at), dFdy(at))));
		if (real.y < 0.66) {
			lay = vec2(real.x > real.z ? at.z : at.x, -at.y);
			along = max(along, 0.5);
			bare = smoothstep(0.20, 0.34, textureLod(grit, lay * vec2(0.23, 0.45), 0.0).g);
		}
	}
	vec3 col = crop_colour(field, lay, far, along);
	if (bare > 0.0) {
		col = mix(col, stuff(2.0, lay, far, along) * vec3(0.88, 1.05, 0.98), bare);
	}
	float bite = clamp(dot(col, GREY) - dot(crop_tint[id], GREY) * 0.30, -0.12, 0.12) * 1.6;
	float wave = 0.0;
	if (far < 700.0) {
		wave = gust(at.xz) * crop_rows[id].w * smoothstep(700.0, 200.0, far);
	}
	col *= 1.0 + 0.34 * breeze.z * (wave - 0.35 * crop_rows[id].w);
	if (wide < 1000.0) {
		vec4 m = with_way(texture(lies, lying(at.xz, uv)), at.xz);
		for (int i = 0; i < 4; i++) {
			if (m[i] > 0.02) {
				vec3 b = stuff(over_tile[i], at.xz, far, along) * over_tint[i];
				col = mix(col, b, smoothstep(0.44, 0.56, m[i] - bite * min(m[i] * 6.0, 1.0)));
			}
		}
	}
	col = mix(col, vec3(0.42), plain);
	float free = sun_free(at, 0.0);
	vec3 light = from_sky(face) * f.b + from_sun(face, free) + from_fire(at, face);
	ALBEDO = through_air(col * light, at, eye);
}
