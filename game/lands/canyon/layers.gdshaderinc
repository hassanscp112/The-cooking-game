// The one stack of coloured layers that runs through all rock of the canyon (tools/art/lands/canyon_rock.py makes the picture and the shapes from the same list).
// Needs light.gdshaderinc and stuff.gdshaderinc before it.
uniform sampler2D layers : filter_linear_mipmap, repeat_disable;      // colour, and how hard it is (a)
uniform vec2 rocks = vec2(5.0, 6.0);                         // tiles: hard rock, soft rock
uniform vec4 rocks_usual = vec4(0.4, 0.1, 0.4, 0.1);         // how light those two are and how much their dots differ
uniform vec3 glow = vec3(0.30, 0.150, 0.085);                // what the lit wall throws over to the dark one
uniform float full = 0.0;                                    // how hard it rains: wet rock is darker
uniform sampler2D runs : filter_linear, repeat_disable;      // where rainwater runs: beside its middle (r), is there any (g), how far along (b)
uniform float varnish = 0.34;                                // dark streaks down the cliffs
const float LAYERS_LOW = -16.0;
const float LAYERS_HIGH = 176.0;
const vec3 TORN = vec3(0.62, 0.785, 58.0);
const float SUNK = 4.4;

/// which height of the stack a place has: the layers lie a little askew, sway, and are torn once
float layer_at(vec3 at) {
	return at.y + 0.014 * at.x + 0.020 * at.z + 1.3 * sin(at.x / 97.0 + at.z / 143.0) + 0.8 * sin(at.z / 61.0 - at.x / 170.0) + SUNK * step(TORN.z, dot(at.xz, TORN.xy));
}

vec4 layer(float y, float lod) {
	return textureLod(layers, vec2(0.5, 1.0 - (y - LAYERS_LOW) / (LAYERS_HIGH - LAYERS_LOW)), lod);
}

/// the colour of the rock at height `y` of the stack. p: where on its face (metres), far: from the eye, up_: how much it faces up
vec3 rock_colour(float y, vec2 p, float far, float up_, float worn) {
	float dot_ = far * 0.0034;                                // how wide a dot of the picture is there
	float lod = max(log2(dot_ / 0.125) * 0.9, 0.0);
	vec3 a = stuff(rocks.x, p, far, 0.8);
	vec3 b = stuff(rocks.y, p.yx + 0.31, far, 0.8);
	float ga = sqrt(dot(a, GREY)) / rocks_usual.x;
	float gb = sqrt(dot(b, GREY)) / rocks_usual.z;
	float ragged_ = clamp(((gb - 1.0) * 1.1 + textureLod(drifting, p * 0.09, 0.0).r - 0.5) * 0.55, -0.35, 0.35);      // no edge of a layer is a ruler's line
	vec4 l = layer(y + ragged_, lod);
	float hard = smoothstep(0.42, 0.58, l.a);
	float leaf = textureLod(drifting, vec2(0.13, (y + ragged_ * 0.4) * 0.145), 0.0).r * 0.55 + textureLod(drifting, vec2(0.71, (y + ragged_ * 0.3) * 0.46), 0.0).r * 0.45;      // every layer is made of thin leaves
	vec3 grain = mix(b / dot(b, GREY) * gb * gb, a / dot(a, GREY) * ga * ga, hard);
	vec3 col = l.rgb * mix(vec3(1.0), grain, 0.85 * smoothstep(420.0, 60.0, far) + 0.15);
	col *= 1.0 + (floor((leaf - 0.5) * 16.0 + 0.5) / 16.0) * 1.15 * smoothstep(150.0, 40.0, far) * smoothstep(0.92, 0.70, up_);
	float over = layer(y + 0.9, max(lod, 1.0)).a;             // under a ledge it is dark
	col *= 1.0 - 0.34 * smoothstep(0.45, 0.8, over) * (1.0 - hard) * smoothstep(0.75, 0.35, up_);
	float down = textureLod(drifting, vec2(p.x * 0.047, 0.37), 0.0).r * 0.6 + textureLod(drifting, vec2(p.x * 0.19, 0.11 + y * 0.004), 0.0).r * 0.4;      // where water runs over the edge
	float from = layer(y + 3.5, max(lod, 2.0)).a;             // the streaks hang from the upper edge and run out further down
	float streak = smoothstep(0.52, 0.66, down + (1.0 - from) * 0.10 + (ga - 1.0) * 0.16 + ragged_ * 0.12);
	col *= 1.0 - varnish * hard * floor(streak * 3.0 + 0.5) / 3.0 * smoothstep(0.5, 0.2, up_);
	float dust = smoothstep(0.52, 0.80, up_ + (gb - 1.0) * 0.5);      // what has crumbled lies on the ledges
	col = mix(col, vec3(0.43, 0.268, 0.200) * b / dot(b, GREY) * gb * gb, dust * worn);
	return col;
}

/// what rain makes of a colour, and how much of the sky a wet face shows
vec3 wet(vec3 col, vec3 face, float open) {
	return mix(col, pow(col, vec3(1.18)) * 0.80, full * (0.35 + 0.65 * open));
}

/// the light that the sunny side throws into the shade: warm, strongest deep down
vec3 from_wall(vec3 at, vec3 face, float open) {
	vec2 s = normalize(sun_to.xz + 1e-5);
	float sees = clamp(dot(face.xz, -s) * 0.55 + 0.45, 0.0, 1.0);
	return sun_light * glow * (sees * open * smoothstep(78.0, 20.0, at.y) * smoothstep(0.05, 0.45, sun_to.y));
}

/// the red water that comes over the rim when it pours: its colour, and how much of the rock it hides (a). The colour it leaves beside it is only wet
vec4 water_over(vec3 at, vec3 face) {
	vec3 r = textureLod(runs, own_xz(at.xz) / NEAR_WIDE + 0.5, 0.0).rgb;
	if (r.g < 0.03) {
		return vec4(0.0);
	}
	float x = (r.r - 0.5) * 4.0;                              // -1 and 1 are its edges
	float falls = smoothstep(0.75, 0.35, face.y);
	float run = r.b * 128.0 - at.y;
	float quick = run - TIME * 7.0;
	float slow = run - TIME * 2.2;
	float broad = textureLod(drifting, vec2(x * 0.10 + 0.37, run * 0.013), 0.0).r - 0.5;          // where it spreads and where it gathers: this stands still
	float a = textureLod(drifting, vec2(x * 0.42 + broad * 0.2, quick * 0.022), 0.0).r - 0.5;
	float b = textureLod(drifting, vec2(x * 1.10 + 0.3, quick * 0.036), 0.0).r - 0.5;
	float c = textureLod(drifting, vec2(x * 0.30, slow * 0.11), 0.0).r - 0.5;
	float n = mix(c, a * 0.55 + b * 0.55, falls);
	float edge = 1.0 - abs(x + broad * 1.1);
	float hides = smoothstep(-0.02, 0.26, edge * 0.80 + n * 1.5 - (1.0 - min(full * r.g * 1.2, 1.0)));
	float foam = smoothstep(-0.06, 0.34, n + (hides - 0.9) * 0.2 - 0.05 * (1.0 - falls)) * mix(0.55, 1.0, falls);
	vec3 col = mix(vec3(0.255, 0.118, 0.074), vec3(0.66, 0.455, 0.345), floor(foam * 5.0 + 0.5) / 5.0);
	return vec4(col, floor(hides * 4.0 + 0.5) / 4.0 * 0.96);
}
