// The colours food goes through while it browns, one ramp for all food. The numbers are those of cooking/browning.gd.
// done: what this place looks like cooked but not browned (linear). now: how brown it is.
// grain: 0 to 1, some roughness of the food, so that it browns in specks and on its ridges first instead of like paint.
vec3 browned(vec3 done, float now, float grain) {
	float b = now + (grain - 0.5) * 0.30 * smoothstep(0.02, 0.35, now);
	vec3 c = done;
	c = mix(c, done * vec3(1.02, 0.70, 0.34), smoothstep(0.05, 0.35, b));
	c = mix(c, mix(vec3(0.150, 0.068, 0.027), done * vec3(1.0, 0.70, 0.42), 0.42), smoothstep(0.28, 0.60, b));
	c = mix(c, vec3(0.0168, 0.0052, 0.0023), smoothstep(0.60, 0.90, b));
	return mix(c, vec3(0.0024, 0.0021, 0.0019), smoothstep(0.85, 1.05, b));
}

// how much fat and juice shines on it: most when it is brown, nothing when it is coal
float glaze(float now, float wet) {
	return max(wet, smoothstep(0.10, 0.55, now) * (1.0 - smoothstep(0.80, 1.05, now)) * 0.8);
}
