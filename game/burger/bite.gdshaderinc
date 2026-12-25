// What a guest has bitten off, for shapes that the picture card makes. Everything in the piece's own space, see bite.gd.
uniform vec3 bite_from = vec3(0.0);      // where the guest began
uniform vec3 bite_way = vec3(0.0, 0.0, 1.0);
uniform vec3 bite_side = vec3(1.0, 0.0, 0.0);
uniform float bite_deep = -1.0;          // metres that are gone; under 0: nobody has eaten of it
uniform float bite_wave = 0.0;

void bite(inout vec3 p, inout vec3 n) {
	if (bite_deep < 0.0) {
		return;
	}
	vec3 q = p - bite_from;
	float deep = bite_deep + 0.014 * abs(sin(dot(q, bite_side) * 58.0 + bite_wave)) - 0.007;       // the marks of teeth
	float t = dot(q, bite_way);
	if (t < deep) {
		p += bite_way * (deep - t);
		n = -bite_way;
	}
}
