// A copper pot is tinned inside: grey metal, dull from years of cooking, a little copper where it is worn through. A golden soup in a pot
// that was as orange as the soup could hardly be seen.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D paint : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float top = 0.150;               // up to here, metres: the rim is copper
varying vec3 at;
varying float into;

void vertex() {
	at = VERTEX;
	float far = length(VERTEX.xz);
	into = step(0.008, VERTEX.y) * step(far, 0.1535) * max(step(dot(NORMAL.xz, VERTEX.xz), -0.02 * far), step(0.5, NORMAL.y) * step(far, 0.146) * step(VERTEX.y, 0.05));
}

void fragment() {
	vec3 c = texture(paint, UV).rgb * tint;
	float in_ = step(0.6, into) * (1.0 - smoothstep(top - 0.003, top, at.y));
	float a = atan(at.z, at.x);
	float deep_ = at.y + (0.15 - length(at.xz)) * 0.8;           // along the wall, and on over the bottom
	float g = texture(grit, vec2(a * 0.4775, deep_ * 2.3)).r * 0.6 + texture(grit, vec2(a * 0.9549 + 0.3, deep_ * 6.1)).g * 0.4;
	float hammer = texture(grit, vec2(a * 1.4324, deep_ * 12.0)).b;
	vec3 tin = mix(vec3(0.30, 0.275, 0.245), vec3(0.44, 0.425, 0.395), smoothstep(0.25, 0.75, g)) * (0.90 + 0.20 * hammer);
	tin = mix(tin, c * 0.75, smoothstep(0.62, 0.80, g) * 0.45);
	tin *= mix(0.70, 1.0, smoothstep(0.02, 0.12, at.y));
	ALBEDO = mix(c, tin, in_);
}
