// The meadow round the eye. One piece of it is drawn again and again on a grid that goes with the eye; every tuft looks up where it stands: how high the
// ground is, how high the grass, which flowers. It takes its light and shade from the ground under it, so it is grass on a meadow and no dark stripes on it.
// VERTEX: aside (x), up (y), leaning (z), of a tuft one metre big. UV2: where in its piece it stands (0 to 1). UV: in its picture. COLOR: luck (the piece itself brings white).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
stencil_mode write, 7;                                        // the ink lines leave grass alone (green.gd)

#include "../light.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D sward : filter_linear, repeat_disable;     // how high the grass (r), yellow (g), white (b), violet (a)
uniform sampler2D faces : filter_linear, repeat_disable;
uniform vec4 boxes[8];                                       // grass, seed, low, hay, yellow, white, violet, red
uniform float piece = 8.0;                                   // metres
uniform vec2 from_to = vec2(0.0, 16.0);                      // this ring: how far from the eye
uniform float big = 1.0;
uniform float flowers = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 dry = vec3(1.0);
uniform float plain = 0.0;
varying vec3 at;
varying vec3 face;
varying vec3 mine;
varying float up;                                            // 0 at its foot, 1 at its tip
varying float over;
varying float sky;
varying float dim;                                           // how dark it is down between the blades

void vertex() {
	vec3 mid = (MODEL_MATRIX[3].xyz - land_at);
	vec2 foot = mid.xz + UV2 * piece;
	vec2 cell = floor(foot * 3.7);
	float a = COLOR.r;
	float b = fract(COLOR.g + rnd(mod(floor(mid.xz / piece), 64.0)));
	vec2 uv = foot / 512.0 + 0.5;
	vec2 p = uv * 1024.0;
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	float h = mix(mix(texelFetch(heights, i, 0).r, texelFetch(heights, i + ivec2(1, 0), 0).r, f.x),
			mix(texelFetch(heights, i + ivec2(0, 1), 0).r, texelFetch(heights, i + ivec2(1, 1), 0).r, f.x), f.y);
	vec4 s = textureLod(sward, uv, 0.0);
	vec3 n = textureLod(faces, uv, 0.0).rgb;
	face = vec3(n.r * 2.0 - 1.0, 0.0, n.g * 2.0 - 1.0);
	face.y = sqrt(max(1.0 - dot(face, face), 0.01));
	sky = n.b;
	float d = distance(vec3(foot.x, h, foot.y), (CAMERA_POSITION_WORLD - land_at));
	float there = smoothstep(from_to.x * 0.82, from_to.x * 1.0 + 0.001, d) * smoothstep(from_to.y, from_to.y * 0.84, d);
	there = from_to.x < 0.5 ? smoothstep(from_to.y, from_to.y * 0.84, d) * smoothstep(0.25, 0.7, d) : there;
	float tall = s.r;
	float grows = step(0.10, tall) * step(a * 0.55, tall) * there * step(max(abs(uv.x - 0.5), abs(uv.y - 0.5)), 0.495);
	int which = tall < 0.44 ? 2 : (b < 0.46 ? 0 : (b < 0.72 ? 1 : (b < 0.86 ? 3 : 2)));
	float high = mix(0.24, 0.92, tall) * (0.75 + 0.5 * a);
	float c = fract(a * 7.31 + b * 3.17);
	float bloom = 0.0;
	if (tall > 0.30 && c < 0.34 * flowers) {                 // flowers stand together with their own kind
		float g = c / (0.34 * flowers);
		vec3 w = s.gba * s.gba * vec3(0.9, 0.7, 0.55);
		which = g < w.x ? 4 : (g > 1.0 - w.y ? 5 : (abs(g - 0.5) < w.z * 0.5 ? 6 : which));
		bloom = which >= 4 ? 1.0 : 0.0;
		high *= which >= 4 ? 1.02 : 1.0;
	}
	vec4 box = boxes[which];
	UV = mix(box.xy, box.zw, UV);
	float turn = a * 6.2831853 * 3.0;
	vec2 aside = vec2(cos(turn), sin(turn));
	vec2 to = normalize((CAMERA_POSITION_WORLD.xz - land_at.xz) - foot + 0.001);      // a card seen from its edge is no grass: they all turn a little to the eye
	aside = normalize(aside + vec2(-to.y, to.x) * (dot(aside, vec2(-to.y, to.x)) < 0.0 ? -0.9 : 0.9));
	vec2 lean = vec2(-aside.y, aside.x) * (b - 0.5) * 0.5;
	up = VERTEX.y;
	float wide = mix(0.52, 0.86, tall) * big;
	high *= mix(1.0, big, 0.35) * grows;
	at = vec3(foot.x, h - 0.03, foot.y);
	at.xz += aside * VERTEX.x * wide * step(0.01, grows) + lean * up * high;
	float gust = 0.5 + 0.5 * sin(TIME * 0.9 - dot(foot, vec2(0.110, 0.060)) + textureLod(drifting, foot * 0.004, 0.0).r * 9.0);
	at.xz += (vec2(0.85, 0.40) * gust * gust * 0.20 + vec2(sin(TIME * 2.3 + a * 20.0), cos(TIME * 1.9 + b * 20.0)) * 0.025) * up * high;
	at.y += up * high * (1.0 - 0.10 * gust);
	over = high;
	dim = mix(1.02, 0.66, smoothstep(0.25, 0.75, tall));
	mine = mix(tint, dry, clamp(textureLod(drifting, foot * 0.013, 0.0).r * 1.8 - 0.55 + (b - 0.5) * 0.5, 0.0, 1.0)) * (0.86 + 0.28 * a);
	mine = mix(mine, vec3(1.0), bloom * 0.6 * step(0.45, up));
	VERTEX = (inverse(homely(MODEL_MATRIX)) * vec4(at, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a < 0.40 || over < 0.02) {
		discard;
	}
	vec3 eye = (CAMERA_POSITION_WORLD - land_at);
	vec3 look = normalize(at - eye);
	float low = mix(dim, 1.08, up);
	low = mix(low, 1.08, smoothstep(0.12, 0.45, -look.y) * smoothstep(8.0, 30.0, distance(at, eye)));      // from above and afar one sees no feet
	vec3 col = mix(c.rgb, vec3(0.42), plain) * mine * low;
	float free = sun_free(at, 0.25);
	float through = pow(max(dot(look, sun_to), 0.0), 2.0);
	vec3 sunny = sun_light * 0.88 * (clamp(dot(face, sun_to) * 0.80 + 0.20, 0.0, 1.0) + vec3(0.55, 0.50, 0.20) * through * up) * free;
	col *= mix(sky_down, sky_up, 0.92) * sky * mix(mix(dim, 1.0, 0.4), 1.0, up) + sunny + from_fire(at, vec3(0.0, 1.0, 0.0));
	ALBEDO = through_air(col, at, eye);
}
