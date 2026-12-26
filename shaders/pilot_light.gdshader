shader_type spatial;
// The physically separate lenses are one draw surface on these imported rigs.
// A single segment is powered by the isolated fault bus. All three are lit
// during normal running. Other panels are switched off by the controller.
uniform bool miner;
uniform bool isolated;
uniform vec4 tint : source_color;
uniform float strength;
varying float available;

void vertex() {
	float centre;
	if (miner) {
		centre = abs(VERTEX.x + 1.09) < 0.052 ? 1.0 : 0.0;
		if (VERTEX.x < -2.0) centre = abs(VERTEX.z + .197) < .066 ? 1.0 : 0.0;
	} else {
		centre = abs(VERTEX.x + (VERTEX.z < -1.0 ? 2.024 : 0.0)) < (VERTEX.z < -1.0 ? .049 : .083) ? 1.0 : 0.0;
	}
	available = !isolated || VERTEX.y > 3.78 ? 1.0 : centre;
}

void fragment() {
	ALBEDO = mix(vec3(.015,.023,.028), tint.rgb, available);
	EMISSION = tint.rgb * strength * available;
	ROUGHNESS = .28;
	METALLIC = .12;
}
