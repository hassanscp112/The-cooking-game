#include "light.gdshaderinc"
uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 wood : source_color = vec3(0.20, 0.155, 0.115);
uniform float through = 0.55;                                  // how much light comes through from behind
uniform float cells = 1.0;                                     // the picture has so many by so many leaves, which one says .y
uniform float cut = 0.5;
uniform float sways = 1.0;
uniform float gives = 1.0;                                     // 1: bends away from feet. 2: a loose leaf, pressed flat and pushed aside
uniform vec2 ends = vec2(20.0, 28.0);                          // goes dot by dot between these distances
uniform vec2 starts = vec2(-2.0, -1.0);                        // and comes dot by dot between these, where a fuller shape of it goes
uniform float crowd = 1.0;
uniform float plain = 0.0;                                     // 1: no picture, only tint
uniform float turns = 0.0;                                     // 1: gold and copper in autumn, as a young beech. 2: rusty brown, as fern
uniform float roof = 0.0;                                      // 1: leaves overhead, they stand in the sun themselves
uniform float strewn = 0.0;                                    // 1: loose leaves by handfuls: each lies where this tile's tables let enough of them gather
uniform sampler2D lay : filter_linear, repeat_disable;
uniform sampler2D more_ : filter_linear, repeat_disable;
uniform sampler2D high_ : filter_linear, repeat_disable;
uniform vec4 tile;
uniform vec3 gold : source_color = vec3(0.68, 0.585, 0.335);      // what COLOR.g turns tint into: straw
uniform float yields = 1.0;                                  // how far down it goes under a foot and stays there for a while
uniform float meadow = 0.0;                                  // 1: its patches are greener and drier, and waves of wind go over it
uniform float ribbon = 0.0;                                  // stalks are bands that turn to the eye, UV.y is half their width. 1: never thinner than a dot, but paler instead. 2: for the shade
varying vec3 at;
varying vec3 side;
varying vec4 own;
varying float gate;
varying float far_;
varying float low_;
varying float thin_;
varying float dry_;

vec2 in_tile(vec2 xz) {
	return ((xz - tile.xy) / 32.0 * (tile.w - 2.0) + 1.0) / tile.w;
}

void vertex() {
	own = crowd > 0.5 ? INSTANCE_CUSTOM : vec4(1.0, 0.0, 0.0, 0.0);
	mat3 m = mat3(MODEL_MATRIX);
	vec3 foot = crowd > 0.5 ? MODEL_MATRIX[3].xyz : vec3(0.0);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(m * NORMAL);
	bool away = false;
	low_ = 1.0;
	thin_ = 1.0;
	if (strewn > 0.5) {
		vec2 q = in_tile(foot.xz);
		vec4 l = textureLod(lay, q, 0.0);
		vec2 h = textureLod(high_, q, 0.0).rg;
		low_ = textureLod(more_, q, 0.0).b;
		away = own.w > (l.r + l.g) * 0.85 + 0.16 * l.a + 0.10 - 0.085 * smoothstep(0.5, 0.9, spot_at(foot.xz).a) + 0.5 * (0.95 - low_) - 2.0 * smoothstep(0.03, 0.0, h.g) || low_ < 0.42;
		at.y += textureLod(high_, in_tile(at.xz), 0.0).r + tile.z;
		foot.y += h.r + tile.z;
		own.x *= 0.88 - 0.26 * l.g;
		side = normalize(side + vec3(textureLod(high_, q - vec2(1.0 / tile.w, 0.0), 0.0).r - textureLod(high_, q + vec2(1.0 / tile.w, 0.0), 0.0).r, 0.0, textureLod(high_, q - vec2(0.0, 1.0 / tile.w), 0.0).r - textureLod(high_, q + vec2(0.0, 1.0 / tile.w), 0.0).r) * 4.0);
	} else if (gives > 1.5) {
		low_ = spot_at(foot.xz).g;
	}
	float t = wood_wet.w;
	float w = COLOR.b * sways;
	float gust = 0.22 + 1.1 * gust_at(foot.xz);
	at += w * gust * vec3(sin(t * 1.3 + foot.x * 1.1 + own.y * 6.0) + 0.5 * sin(t * 3.1 + at.z * 9.0), 0.25 * sin(t * 2.3 + at.x * 11.0), cos(t * 1.1 + foot.z * 1.3) + 0.5 * sin(t * 2.7 + at.x * 8.0)) * 0.016;
	dry_ = COLOR.g;
	if (meadow > 0.5) {
		dry_ = COLOR.a < 0.5 && ribbon > 0.5 ? COLOR.g : clamp(COLOR.g + (gold_at(foot.xz) - 0.42) * 0.75 + (own.y - 0.5) * 0.22, 0.0, 1.0);
		float wave = waves_at(foot.xz);
		at.xz += wood_gust.xy * w * wave * max(at.y - foot.y, 0.0) * 0.55;
		at.y -= w * wave * wave * max(at.y - foot.y, 0.0) * 0.16;
		own.x *= 0.94 + 0.16 * wave;
	}
	if (gives > 0.5 && gives < 1.5 && crowd > 0.5) {               // grass lies where somebody went, and gets up again in some minutes
		vec4 trod = trodden(foot.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		float lies = trod.r * yields * (0.85 + 0.2 * own.y);
		if (lies > 0.01) {
			float high = max(at.y - foot.y, 0.0);
			at.xz = mix(at.xz, foot.xz, 0.45 * lies) + trod.ba * min(high, 0.6) * lies * 1.05;
			at.y -= high * min(lies, 1.0) * 0.88;
			own.x *= 1.0 + 0.40 * lies;                            // its paler side
			dry_ = mix(dry_, 1.0, 0.25 * lies);
		}
	}
	if (gives > 0.5) {
		vec4 feet[4] = vec4[](wood_foot_0, wood_foot_1, wood_foot_2, wood_foot_3);
		for (int i = 0; i < 4; i++) {
			if (feet[i].w <= 0.0) {
				continue;
			}
			vec2 to = (gives > 1.5 ? foot.xz : at.xz) - feet[i].xz;
			float d = length(to);
			float near = smoothstep(feet[i].w, feet[i].w * 0.25, d) * smoothstep(0.9, 0.3, abs(foot.y - feet[i].y) * step(0.5, crowd));
			if (gives > 1.5) {
				float up = at.y - foot.y;
				at.y = foot.y + up * mix(1.0, 0.25, near);
				at.xz += to / max(d, 0.02) * near * 0.035;
			} else {
				float high = max(at.y - foot.y, 0.0);
				at.xz += to / max(d, 0.05) * near * min(high, 0.5) * 0.75;
				at.y -= near * high * 0.45;
			}
		}
	}
	if (ribbon > 0.5 && COLOR.a < 0.5) {
		vec3 to = at - MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		vec3 along = side;
		vec3 across = normalize(cross(along, to));
		float real = UV.y * length(m[0]);
		float drawn = ribbon > 1.5 ? real : max(real, length(to) * 1.1 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y));
		at += across * drawn * UV.x;
		thin_ = clamp(real / drawn, 0.3, 1.0);
		side = normalize(cross(across, along));
	}
	far_ = away_from(crowd > 0.5 ? foot : at, MAIN_CAM_INV_VIEW_MATRIX);
	if (away || far_ > ends.y || far_ < starts.x) {
		VERTEX = vec3(0.0);
	} else {
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at - vec3(0.0, drop(at.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz), 0.0), 1.0)).xyz;
	}
	if (cells > 1.5) {
		UV = (UV * 0.97 + 0.015 + vec2(mod(own.y, cells), floor(own.y / cells))) / cells;
	}
}

void fragment() {
	vec3 col = mix(tint, gold, dry_);
	if (plain < 0.5) {
		vec4 c = texture(paint, UV);
		if (COLOR.a < 0.5 && COLOR.g > 0.45) {                       // a flower's head from afar: the middle colour of its picture
			col = textureLod(paint, vec2((floor((COLOR.g - 0.5) * 16.0 + 0.5) + 0.5) / 4.0, 0.5), 6.0).rgb;
		} else if (COLOR.a > 0.7) {
			if (c.a < cut) {
				discard;
			}
			col = c.rgb * tint;
		} else {
			col = wood;
		}
	}
	if (gone(FRAGCOORD.xy, far_, starts, ends)) {
		discard;
	}
#ifndef SHADOW_PASS
	if (brushes(FRAGCOORD.xy, at, CAMERA_POSITION_WORLD)) {
		discard;
	}
#endif
	vec3 face = normalize(side);
	vec3 see = normalize(CAMERA_POSITION_WORLD - at);
	if (dot(face, see) < 0.0) {
		face = -face;
		col *= 0.92;
	}
	col *= own.x;
	if (roof > 0.5) {
		col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, 0.66) * vec3(1.0, 0.92, 0.97);
	}
	if (turns > 0.5 && COLOR.a > 0.5) {
		float luck = fract(own.y * 0.37 + own.z * 3.1);
		col = turns > 1.5 ? mix(col, vec3(0.300, 0.185, 0.085) * (0.25 + 3.0 * dot(col, vec3(0.3, 0.6, 0.1))), smoothstep(0.25, 0.95, wood_year.x * 1.3 - 0.35 * luck)) : autumn(col, 0.6 + 0.4 * luck, luck);
	}
	if (meadow > 1.5) {                                           // at night white flowers are a little paler than the grass, no lamps, and nobody sees that one is purple
		float pale = dot(col, vec3(0.3, 0.6, 0.1));
		col = mix(col, vec3(pale) * 0.62, wood_haze.y * smoothstep(0.30, 0.60, pale + 2.0 * max(max(col.r, col.b) - col.g, 0.0)));
	}
	col = wetted(by_dark(col), gives > 1.5 ? 0.9 : 0.25);
	NORMAL = normalize(mat3(VIEW_MATRIX) * face);
	float free = COLOR.r;
	float open = sky_at(at);
	if (gives > 1.5) {
		free *= low_;
	}
	gate = (roof > 0.5 ? 0.55 * smoothstep(0.35, 0.62, textureLod(gaps, at.xz / 5.0 + at.y * 0.07, 0.0).g) : under_crowns(at, CAMERA_POSITION_WORLD)) * mix(0.55, 1.0, min(free, 1.0));
#ifdef AFTER_INK
	ALPHA = thin_;
#endif
	ALBEDO = col;
	EMISSION = col * (0.35 + 0.65 * free) * from_sky(normalize(face + vec3(0.0, 0.8, 0.0)), min(open + 0.12, 1.0));
	if (roof > 0.5) {
		EMISSION += col * vec3(0.84, 0.86, 0.56) * wood_up * 0.30 * max(-face.y * 0.5 + 0.5, 0.0);      // the sky behind shines through
	} else if (through > 0.85 && COLOR.a > 0.5) {
		EMISSION += col * vec3(0.84, 0.92, 0.50) * wood_up * min(wood_up.g, 1.0) * (0.12 + 0.30 * open) * smoothstep(0.25, -0.45, face.y);      // and through a young tree's leaves seen from below
	}
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}

void light() {
	float l = dot(NORMAL, LIGHT);
	vec3 front = vec3(clamp(l, 0.0, 1.0));
	vec3 back = clamp(-l, 0.0, 1.0) * through * vec3(1.25, 1.35, 0.55);
	DIFFUSE_LIGHT += (front + back) * leaked(ATTENUATION, gate) * wood_sun;
}
