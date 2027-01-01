// Whatever floats or swims: lit like the land, wet and dark where the sea has just been. COLOR: r how open it lies, g the second stuff or paint, b weed under the waterline, a: 0 rope, 0.5 the glass of a lamp.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_back;
stencil_mode write, 2;                                         // no water here: see below.gdshader

#include "../light.gdshaderinc"
uniform sampler2D stuff : filter_nearest_mipmap, repeat_enable, hint_default_white;      // wood, or a skin
uniform sampler2D second : filter_nearest_mipmap, repeat_enable, hint_default_white;     // rope
uniform sampler2D weeds : filter_nearest_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform vec3 paint = vec3(0.30, 0.42, 0.44);                  // on the upper strake
uniform vec3 weed_tint = vec3(0.55, 0.62, 0.38);
uniform float shines = 0.25;                                  // how wet it always is
uniform float wets_to = 0.10;                                 // so high over its own waterline it stays wet
uniform vec3 lamp = vec3(0.0);                                // the light behind the glass
uniform float arch = 0.0;                                     // something that swims lifts its tail so high (m) out of the water
uniform float beat = 0.0;                                     // and moves it so far, up and down
uniform float clock = 0.0;
varying vec3 at;
varying vec3 own;
varying vec3 face;

void vertex() {
	own = VERTEX;
	float back = clamp((-2.0 - VERTEX.x) / 7.5, 0.0, 1.4);
	VERTEX.y += arch * back * back + beat * sin(clock * 1.5 + VERTEX.x * 0.16) * back * back;
	VERTEX.x += arch * back * back * 0.28;
	at = (homely(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - land_at;
	vec3 look = normalize(at - eye);
	vec3 col = texture(stuff, UV).rgb * tint;
	if (COLOR.a < 0.25) {
		col = texture(second, UV * 3.0).rgb;
	}
	float worn = texture(weeds, UV * 0.7 + 0.3).g;
	col = mix(col, paint * (0.55 + 1.1 * dot(col, vec3(0.4))), step(0.5, COLOR.g) * step(worn, 0.46) * COLOR.a);
	col = mix(col, texture(weeds, UV * 1.3).rgb * weed_tint, step(0.45, COLOR.b + (worn - 0.4) * 0.5) * COLOR.a);
	float wet = clamp(max(shines, smoothstep(wets_to + 0.12, wets_to - 0.05, own.y + (worn - 0.4) * 0.3)), 0.0, 1.0);
	col *= mix(1.0, 0.62, wet);
	float free = sun_free(at, 3.0);
	vec3 light = from_sky(face) * COLOR.r + from_sun(face, free) * mix(0.5, 1.0, COLOR.r) + from_fire(at, face);
	vec3 c = col * light;
	vec3 half_ = normalize(sun_to - look);
	float graze = pow(1.0 - max(dot(-look, face), 0.0), 4.0);
	c += wet * COLOR.r * (sky_up * 0.35 * graze + sun_light * free * pow(max(dot(face, half_), 0.0), 40.0) * 0.5);
	if (COLOR.a > 0.25 && COLOR.a < 0.75) {
		c = mix(sky_up * 0.25, lamp, step(0.01, lamp.r)) * (0.75 + 0.5 * smoothstep(0.10, -0.05, abs(own.y + 0.16)));
	}
	ALBEDO = through_air(c, at, eye);
}
