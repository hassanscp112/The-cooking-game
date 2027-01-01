shader_type spatial;
render_mode fog_disabled, specular_disabled;
#include "world.gdshaderinc"
// One square of ground, 16 x 16 pieces, whatever its size. Its dots slide onto the coarser grid before the coarser square takes over: nothing ever jumps.
uniform float reach = 5.0;                                     // so many times its own size a square is used
varying vec2 p_;
varying vec4 b_;
varying vec2 rise_;
varying float h_;
varying vec3 flat_at;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	float step_ = size / 16.0;
	vec2 g = floor(VERTEX.xz * 16.0 + 0.5);
	vec2 p = MODEL_MATRIX[3].xz + g * step_;
	float k = smooth_ * smoothstep(0.80, 0.98, away(p) / (size * reach));
	g -= mod(g, 2.0) * k;
	p = MODEL_MATRIX[3].xz + g * step_;
	float wide = step_ * (1.0 + k);
	vec4 b;
	vec2 rise;
	h_ = height_at(p, wide, b, rise);
	b_ = b;
	rise_ = rise;
	vec2 lean = rise + steep(p, b, wide);                      // the engine moves its question to the shadow picture along this: without it all slopes are striped
	NORMAL = normalize(vec3(-lean.x, 1.0, -lean.y)) * vec3(size, 1.0, size);
	float d = away(p);
	float wood = b_.a * as_ground(d) * smooth_;
	h_ += wood * 7.0 * step(0.0, h_);
	p_ = p;
	VERTEX = vec3(g.x / 16.0, h_, g.y / 16.0);
	flat_at = vec3(p.x, h_, p.y);
	VERTEX.y -= drop(p - MAIN_CAM_INV_VIEW_MATRIX[3].xz);
}

void fragment() {
	float d = distance(flat_at, eye);
	float dot_ = max(d / 290.0, 0.02);                          // so wide is one dot of the small picture there
	vec2 s = rise_ + steep(p_, b_, dot_);
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	vec4 c = colour(p_);
	float fine = textureLod(high_c, zero_in_c * 7.0 + p_ / WIDE.z * 7.0, max(log2(dot_ * 7.0 * 1024.0 / 300.0), 0.0)).g;
	float mid = textureLod(high_b, zero_in_b * 3.0 + p_ / WIDE.y * 3.0, max(log2(dot_ * 3.0 * 1024.0 / 1500.0), 0.0)).g;
	float near_ = 1.0 - smoothstep(6.0, 60.0, d);               // close by the patterns go on, smaller and smaller
	float tiny = textureLod(high_c, zero_in_c * 61.0 + p_ / WIDE.z * 61.0, max(log2(dot_ * 61.0 * 1024.0 / 300.0), 0.0)).g;
	vec2 s1 = textureLod(steep_c, zero_in_c * 61.0 + p_ / WIDE.z * 61.0, max(log2(dot_ * 61.0 * 1024.0 / 300.0), 0.0)).ba + textureLod(steep_c, zero_in_c * 7.0 + p_ / WIDE.z * 7.0, max(log2(dot_ * 7.0 * 1024.0 / 300.0), 0.0)).ba;
	n = normalize(n + vec3(-s1.x, 0.0, -s1.y) * 2.2);
	vec3 col = c.rgb * (1.0 + 0.45 * mid + 0.35 * fine + 0.5 * near_ * tiny);
	float wood = b_.a * mix(smoothstep(80.0, 700.0, d) * 0.55, 1.0, as_ground(d));
	vec3 leaves = mix(vec3(0.19, 0.23, 0.11), vec3(0.13, 0.18, 0.12), c.a) * (1.0 + 0.5 * mid + 0.3 * fine);
	float rock = smoothstep(0.62, 0.95, length(s) + 0.25 * mid);
	col = mix(col, leaves, clamp(wood * 1.25, 0.0, 0.94) * (1.0 - rock * 0.8));
	col = mix(col, vec3(0.33, 0.30, 0.27) * (1.0 + 0.5 * mid + 0.4 * fine), rock);
	col = mix(col, vec3(0.66, 0.58, 0.42) * (1.0 + 0.15 * fine), (1.0 - smoothstep(0.9, 2.6, h_ + 0.6 * fine)) * (1.0 - rock));
	float white = smoothstep(-22.0, 22.0, flat_at.y - b_.b + 20.0 * mid + 6.0 * fine) * (1.0 - 0.75 * smoothstep(0.75, 1.15, length(s)));
	col = mix(col, vec3(0.86, 0.89, 0.93), white);
	if (h_ < -1.2 && d > 250.0) {
		discard;                                               // under the sea, far off: nobody sees it, and it can't flicker through
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = as_written(clamp(col, 0.0, 1.0));
	ROUGHNESS = 1.0;
	vec3 way = normalize(flat_at - CAMERA_POSITION_WORLD);
	FOG = vec4(as_written(sky_colour(vec3(way.x, 0.0, way.z))), hazy(CAMERA_POSITION_WORLD, flat_at));
}
