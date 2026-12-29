shader_type spatial;
// The physically separate lenses are one draw surface on these imported rigs.
// A single segment is powered by the isolated fault bus. All three are lit
// during normal running. Other panels are switched off by the controller.
uniform bool miner;
uniform bool isolated;
uniform vec4 tint : source_color;
uniform float strength;
varying float available;
varying vec3 lens;

void vertex() {
	lens = VERTEX;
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
	// The microprismatic diffuser lives on each lens, never on the HUD.
	// Mean transmission is one. An isolated segment remains fully dark.
	float strip = lens.y/.008;
	float px = fwidth(strip);
	float prism = cos(TAU*strip) * smoothstep(.001,.016,px) * (1.-smoothstep(.13,.50,px));
	float rim = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float gain = 1.03+.19*prism-.17*rim*rim;
	ALBEDO = mix(vec3(.015,.023,.028),tint.rgb*.94,available);
	EMISSION = tint.rgb * strength * available * gain;
	ROUGHNESS = .248+.043*prism;
	METALLIC = .061;
}
