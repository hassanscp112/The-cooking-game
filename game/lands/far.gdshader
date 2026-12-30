// The far land round all squares (lands/country.gd): what lies where is already mixed in a picture of colours, a dot every few metres. The tiles only give it
// their grain, so that any number of lands fits into one picture. Colour picture: root of the colour, and how much of it is wood.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "light.gdshaderinc"
#include "stuff.gdshaderinc"
uniform float level = -1e6;
uniform sampler2D colours : filter_linear, repeat_disable;
uniform sampler2D faces : filter_linear, repeat_disable;
uniform float which[3];                                       // whose grain: flat ground, wood, steep rock
uniform vec3 tint[3];
uniform vec3 means;                                           // how light each of the three is by itself (Land.mat works it out)
uniform vec2 usual = vec2(0.42, 0.10);
uniform vec2 steep = vec2(0.80, 0.60);
varying vec3 at;

void vertex() {
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if ((CAMERA_POSITION_WORLD.y - land_at.y) < level && at.y < level) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	float far = distance(at, eye);
	vec3 look = (at - eye) / far;
	vec2 uv = in_far(at.xz);
	vec3 f = texture(faces, uv).rgb;
	vec3 face = vec3(f.r * 2.0 - 1.0, 0.0, f.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.0025));
	face = normalize(face);
	float along = max(dot(-look, face), 0.05);
	float stone = smoothstep(steep.x, steep.y, face.y);
	float grain = dot(stuff(which[0], at.xz, far, along), GREY) / means.x;
	vec2 bite = vec2(grain - 1.0, dot(stuff(which[0], at.zx + 71.0, far, along), GREY) / means.x - 1.0);
	vec4 c = texture(colours, uv + clamp(bite * 3.0, -1.0, 1.0) * 5.0 / far_at.z);      // its dots are metres wide: their edges get ragged by the grain
	if (c.a > 0.02) {
		grain = mix(grain, dot(stuff(which[1], at.xz, far, along), GREY) / means.y, smoothstep(0.4, 0.6, c.a));
	}
	if (stone > 0.02) {
		grain = mix(grain, dot(stuff(which[2], side_of(at, face), far, 0.8), GREY) / means.z, stone);
	}
	vec3 col = c.rgb * c.rgb * mix(1.0, grain, 0.9);
	float free = sun_free(at, 0.0);
	col *= from_sky(face) * f.b + from_sun(face, free);
	ALBEDO = through_air(col, at, eye);
}
