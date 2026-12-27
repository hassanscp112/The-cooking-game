// A small picture and a word cut into whatever has this in its shader: wood, clay, stone, copper, sacking. See labels/labels.gd.
// It is worked out here, on the thing's own surface: nothing more to draw, nothing that could come loose, and it goes wherever the thing goes.
//   vertex():    carved_p = carved_at(VERTEX);  carved_n = carved_side(NORMAL);
//   fragment():  colour = carve(colour, carved_p, carved_n);         before it is lit
uniform sampler2D carved : filter_linear_mipmap, repeat_disable, hint_default_black;      // grey: how deep. alpha: bark that is gone, or scorched wood round it
uniform vec4 carved_cell = vec4(0.0);          // where on that sheet: from, size. No size: nothing is cut here
uniform mat4 carved_by = mat4(1.0);            // from the thing's own measures to the picture's: x to the right and y down, -0.5 to 0.5, z out of the surface
uniform vec4 carved_how = vec4(0.0, 0.25, 0.0, 0.0);      // round it goes: the radius, in widths of the picture (0: flat) | so far off the surface still counts | on the far side once more | how bright its lower edge is
uniform vec4 carved_deep : source_color = vec4(0.05, 0.03, 0.02, 0.9);      // the colour down in the cut, and how much of the thing's own it covers
uniform vec4 carved_bare : source_color = vec4(0.0);      // the same for what lies round it
uniform float carved_lip = 0.012;              // how far below a cut its edge catches the light, in heights of the picture
#ifdef CARVED_MANY                            // many of one shape in one go, each with a label of its own: which one stands in its custom data
varying flat vec4 carved_which;
#define CELL carved_which
#else
#define CELL carved_cell
#endif
varying vec3 carved_p;
varying vec3 carved_n;

vec3 carved_at(vec3 v) {
	return (carved_by * vec4(v, 1.0)).xyz;
}

vec3 carved_side(vec3 n) {
	return mat3(carved_by) * n;
}

vec3 carve(vec3 c, vec3 q, vec3 n) {
	if (CELL.z == 0.0) {
		return c;
	}
	if (carved_how.z > 0.5 && q.z < 0.0) {     // the back is like the front
		q.xz = -q.xz;
		n.xz = -n.xz;
	}
	bool round_ = carved_how.x > 0.0;
	float off = round_ ? 0.0 : abs(q.z);
	vec2 out_ = round_ ? q.xz : vec2(0.0, 1.0);
	vec2 p = vec2(round_ ? atan(q.x, max(q.z, 0.0001)) * carved_how.x : q.x, q.y) + 0.5;
	vec2 in_ = clamp(p, 0.0, 1.0);
	vec2 at = CELL.xy + in_ * CELL.zw;
	vec2 m = texture(carved, at).ra;
	float above = texture(carved, at - vec2(0.0, carved_lip * CELL.w)).r;
	float here = step(0.0, dot(out_, n.xz)) * step(off, carved_how.y) * step(length(p - in_), 0.0);
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 bare = carved_bare.rgb * (0.72 + 0.9 * sqrt(grey));      // its grain shows through
	c = mix(c, bare, m.y * carved_bare.a * here);
	c *= 1.0 + carved_how.w * max(above - m.x, 0.0) * here;
	return mix(c, carved_deep.rgb, m.x * carved_deep.a * here);
}
