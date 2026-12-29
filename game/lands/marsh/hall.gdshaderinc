// The great hall as numbers: its arch, and the woven walls at both ends that a low sun shines through.
uniform vec4 hall = vec4(0.0, 0.0, 1.0, 0.0);                 // the great hall: its middle (x, z), which way it lies (x, z)
uniform vec4 hall_is = vec4(12.0, 3.3, 5.2, 0.0);             // how far to its woven ends, half its width, its height, its floor

float arched(float w, float y) {                              // 1 on the roof of the hall, less inside
	return pow(abs(w) / hall_is.y, 2.25) + pow(max(y, 0.0) / hall_is.z, 2.25);
}

/// how much light one of its woven ends lets through at this spot: the same bundles as in tools/art/lands/marsh_houses.py
float woven_end(float w, float y, float soft) {
	if (abs(w) < 0.98 && y < 2.7) {
		return 1.0;                                            // the door
	}
	float i = floor(w / 0.42);
	float d = 9.0;
	for (int k = -1; k <= 2; k++) {
		float n = i + float(k);
		d = min(d, abs(w - (n * 0.42 + 0.112 * cos(3.14159 * (y / 0.95 + n)))));
	}
	float free = mix(step(0.068, d), 0.45, soft);
	return free * step(1.05, y) * step(arched(w, y), 0.94);
}
