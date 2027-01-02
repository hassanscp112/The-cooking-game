/// light on a tree, the same for a real one and for its picture. Low down in a closed wood there is little of it
vec3 tree_sky(vec3 n, float shade, float low) { return g_amb * (0.78 + 0.28 * n.y) * (0.60 + 0.40 * shade) * mix(1.0, 0.90, low); }
float tree_sun(float shade, float low) { return (0.25 + 0.75 * shade) * mix(1.0, 0.24, low); }
float tree_tone(float kind, float luck) { return (kind < 0.5 ? 0.37 : kind < 1.5 ? 0.43 : 0.47) * (0.88 + 0.24 * fract(luck * 9.13)); }
