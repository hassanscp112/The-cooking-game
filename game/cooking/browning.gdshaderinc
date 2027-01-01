// The colours food goes through while it browns, one ramp for all food. The numbers are those of cooking/browning.gd.
// done: what this place looks like cooked but not browned (linear). now: how brown it is.
// grain: 0 to 1, some roughness of the food, so that it browns in specks and on its ridges first instead of like paint.
vec3 browned(vec3 done, float now, float grain) {
	float b = now + (grain - 0.5) * 0.24 * smoothstep(0.02, 0.35, now);
	vec3 c = done;
	c = mix(c, done * vec3(1.03, 0.81, 0.46), smoothstep(0.05, 0.33, b));                                               // golden
	c = mix(c, mix(vec3(0.205, 0.090, 0.031), done * vec3(1.0, 0.68, 0.38), 0.40), smoothstep(0.27, 0.56, b));         // a warm brown that still glows
	c = mix(c, vec3(0.080, 0.029, 0.0115), smoothstep(0.52, 0.88, b));                                                  // like chestnuts
	c = mix(c, vec3(0.0340, 0.0135, 0.0070), smoothstep(0.84, 1.04, b));                                                // nearly black, but one still sees that it is food
	return mix(c, vec3(0.0270, 0.0205, 0.0170), smoothstep(1.02, 1.22, b));
}

// how much fat and juice shines on it: most when it is brown, nothing when it is coal
float glaze(float now, float wet) {
	return max(wet, smoothstep(0.10, 0.55, now) * (1.0 - smoothstep(0.80, 1.05, now)) * 0.8);
}
