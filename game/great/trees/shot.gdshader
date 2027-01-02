shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// What is unshaded is written down as it is, so colours stay picture values all the way here.
// For baking the far pictures of trees (tests/stage.gd, the word bake). way 0: their colour. way 1: where a place looks (r, g as the camera sees it) and in b the sky it sees, over 0.5 for leaves
uniform sampler2D picture : filter_linear_mipmap, repeat_enable;
uniform bool leaf = false;
uniform int way = 0;
uniform vec3 tint = vec3(1.0);
uniform vec4 worn = vec4(1.0);                                // the colour of a bark that belongs to another kind

varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	if (high < -0.05) {
		discard;                                                // what is under the ground
	}
	vec4 c = texture(picture, UV, leaf ? -1.0 : 0.0);
	if (leaf && c.a < 0.30) {
		discard;
	}
	vec3 n = normalize(NORMAL) * ((leaf ? true : FRONT_FACING) ? 1.0 : -1.0);
	vec3 bark = mix(c.rgb * pow(worn.rgb, vec3(1.0 / 2.2)), vec3(0.42, 0.38, 0.33), smoothstep(0.4, 0.5, COLOR.b) * float(!leaf));
	ALBEDO = way == 0 ? (leaf ? c.rgb * pow(tint * (0.84 + 0.32 * fract(COLOR.b * 7.3)), vec3(1.0 / 2.2)) : bark) : vec3(n.xy * 0.5 + 0.5, leaf ? 0.52 + 0.48 * COLOR.r : 0.48 * COLOR.r);
}
