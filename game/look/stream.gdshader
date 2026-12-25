// Running water, faked in one skin: what lies on the bed where one looks down, the pale evening, the trunks, the fire and the lanterns
// where one looks along it, white dots where it falls. Corner colour: shade (r), depth (g), foam (b), seen by the fire (a).
// UV is across and along the stream in metres, so everything on it runs downhill.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

#include "evening.gdshaderinc"
uniform sampler2D bed : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float lamp_power = 1.0;                              // 0 while the lanterns are out
uniform vec3 lamps[2];
uniform vec4 rings[8];
uniform vec4 pond;                                                    // middle x and z, half width and length
uniform float pond_level = -99.0;
uniform sampler2D shore : filter_nearest, repeat_enable;              // the trees round the pond: how dark each direction is
uniform float plain = 0.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// a small light far off, drawn long by the waves
float streak_of(vec3 back, vec3 to, float thin) {
	float d = length(to);
	float off = 1.0 - dot(normalize(back.xz + 1e-4), normalize(to.xz));
	return exp(-off * thin) * exp(-pow((back.y - to.y / d) * 3.2, 2.0)) * 4.0 / (4.0 + d * d * 0.5);
}

void fragment() {
	float deep = COLOR.g;
	float foam = COLOR.b;
	float calm = smoothstep(0.35, 0.9, deep);                        // the pool lies still, the shallow stream hurries
	vec2 f = floor(UV * 40.0) / 40.0;                                 // big dots, like everything here
	float wide = step(at.y, pond_level + 0.03);                      // the pond: hardly a breath on it, and it mirrors its own shore
	float n1 = texture(grit, vec2(f.x * 0.85, f.y * 0.30 - TIME * mix(0.16, 0.025, wide))).g;
	float n2 = texture(grit, vec2(f.x * 0.40 + 0.37, f.y * 0.17 - TIME * mix(0.07, 0.012, wide))).g;
	vec2 wave = (vec2(n1, n2) - 0.22) * mix(mix(0.55, 0.16, calm), 0.10, wide);
	float crest = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 to = at.xz - rings[i].xy;
		float d = length(to) + 1e-3;
		float run = rings[i].z * 0.42;
		float w = sin((d - run) * 46.0 + n2 * 5.0) * exp(-abs(d - run + 0.06) * 8.0) * rings[i].w * max(1.0 - rings[i].z / 2.6, 0.0);
		wave += to / d * w * 0.30;
		crest += max(w, 0.0);
	}
	vec3 up = normalize(vec3(wave.x, 1.0, wave.y));
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	vec3 back = reflect(look, up);
	back.y = abs(back.y);
	// what stands above the water: mist low down, dark leaves overhead, trunks in between
	float way = atan(back.x, back.z);
	float trunk = step(0.52, sin(way * 13.0) * 0.5 + 0.5 + (n1 - 0.2) * 0.5) * smoothstep(0.9, 0.3, back.y);
	if (wide > 0.5) {                                                // where the mirrored look meets the ring of trees round the pond
		vec2 o = (at.xz - pond.xy) / pond.zw;
		vec2 d = back.xz / pond.zw;
		float a = dot(d, d) + 1e-5;
		float b = dot(o, d);
		vec2 hit = o + d * ((-b + sqrt(max(b * b - a * (dot(o, o) - 1.0), 0.0))) / a);
		trunk = texture(shore, vec2(atan(hit.y, hit.x) / 6.2831853 + (n1 - 0.24) * 0.012, 0.5)).r * smoothstep(0.70, 0.15, back.y);
		trunk *= smoothstep(38.0, 12.0, distance(hit * pond.zw + pond.xy, CAMERA_POSITION_WORLD.xz));      // the mist swallows them in the mirror too
	}
	vec3 shine = (air * mix(1.45, 0.78, smoothstep(0.10, 0.90, back.y)) + air_glow * pow(max(dot(back, sun_to), 0.0), 5.0) * mix(0.6, 1.0, wide)) * mix(1.0, 0.60, trunk);
	shine += fire_light * vec3(0.10, 0.09, 0.055) * streak_of(back, fire_at - at, 26.0) * COLOR.a;
	for (int i = 0; i < 2; i++) {
		shine += vec3(1.0, 0.58, 0.20) * step(0.30, streak_of(back, lamps[i] - at, 34.0) * 2.2 + (n1 - 0.22) * 1.2) * 0.62 * smoothstep(9.0, 3.0, length(lamps[i] - at)) * lamp_power;
	}
	// the sun or the moon breaks into dots on the waves
	float spark = pow(max(dot(back, sun_to), 0.0), mix(18.0, 60.0, calm));
	float lit = sun_sees(at);
	if (wide > 0.5) {                                                // on the pond it is a road of light that runs towards you, cut by the trees
		vec2 to = normalize(sun_to.xz + 1e-4);
		float side = dot(normalize(back.xz + 1e-4), vec2(-to.y, to.x));
		spark = exp(-side * side * 420.0) * exp(-abs(back.y - sun_to.y) * 5.0) * step(0.0, dot(back.xz, to)) * 0.75;
		spark += (texture(grit, vec2(dot(at.xz, vec2(-to.y, to.x)) * 0.12, dot(at.xz, to) * 0.9 - TIME * 0.02)).g - 0.24) * 1.8 * step(0.1, spark);
		lit = 1.0 - trunk;
	}
	shine += sun_light * step(0.42, spark + (n1 - 0.22) * 1.6) * 0.55 * lit;
	// the bed, further off the deeper it lies
	vec3 stones = mix(texture(bed, at.xz * 0.5 + look.xz * deep * 0.12 + wave * 0.10).rgb, vec3(0.30), plain);
	stones *= mix(vec3(0.80, 0.88, 0.76), vec3(0.16, 0.24, 0.23), smoothstep(0.05, 0.85, deep));
	stones *= from_sky(vec3(0.0, 1.0, 0.0)) + from_sun(at, vec3(0.0, 1.0, 0.0)) + from_fire(at, vec3(0.0, 1.0, 0.0), COLOR.a, 0.0);
	float along = pow(1.0 - clamp(dot(-look, up), 0.0, 1.0), 1.4);
	vec3 col = mix(stones, shine, clamp(0.26 + 0.90 * along, 0.0, 1.0)) * mix(0.55, 1.0, COLOR.r);
	// white water: where it falls, in thin lines where it runs, a broken line along the rim, and on the rings
	float white = step(0.315, n1 + foam * 0.105) * step(0.05, foam) + step(0.33, n1) * mix(0.35, 0.16, calm);
	white = max(white, 0.40 * step(deep, 0.045 + n2 * 0.10));
	white = max(white, 0.34 * step(0.34, crest + (n1 - 0.24) * 2.6) * step(0.02, crest));
	vec3 pale = (air * 1.75 + vec3(0.05) * min(1.0, air.g * 12.0)) + from_fire(at, vec3(0.0, 1.0, 0.0), COLOR.a, 0.0) * 0.35;
	ALBEDO = mix(col, pale, clamp(white, 0.0, 1.0) * 0.8);
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
