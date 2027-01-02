// What shows where there is no bark: the earth between torn out roots, and the rings of a cut. The shapes say where in COLOR.g: 0 wood, up to 0.7 earth, 1 a cut (then UV is metres from the heart).
// Only stumps and fallen trunks have it (tools/art/great/trees/deadwood.py); all others skip it after one comparison.
uniform sampler2D under_earth : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D under_rings : source_color, filter_linear_mipmap, repeat_disable;
uniform float top_moss = 0.0;                                 // lying wood gets its moss from above, not from the north: 0 none to 1. On a cut it grows in the cracks and hollows first (the rings' fourth channel)

// col: the bark as it would be; grows: how much moss lies there; p, n: place and way in the tree's own measures
vec3 under(vec3 col, float what, vec2 uv, vec3 p, vec3 w, float rag, inout float grows) {
	if (what < 0.02) {
		return col;
	}
	if (what > 0.9) {
		vec4 c = texture(under_rings, uv / 1.2 + 0.5);
		grows = smoothstep(0.35, 0.65, c.a * (0.35 + top_moss));
		return c.rgb;
	}
	vec3 e = texture(under_earth, p.zy * 1.2).rgb * w.x + texture(under_earth, p.xz * 1.2).rgb * w.y + texture(under_earth, p.xy * 1.2).rgb * w.z;
	float is = smoothstep(0.24, 0.40, what + (e.r - 0.27) * 0.5);
	grows *= 1.0 - 0.7 * is;
	return mix(col, e, is);
}
