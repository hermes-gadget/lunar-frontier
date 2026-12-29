shader_type spatial;

// The fourth byte of the drawing colour holds roughness. The low values
// are turned metals. Zero is reserved for the practical lamp diffusers.
uniform vec3 lamp : source_color = vec3(1.0);
uniform float power = 0.0;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	}
}

void fragment() {
	float finish = COLOR.a;
	bool diffuser = finish < 0.02;
	ALBEDO = diffuser ? COLOR.rgb * .24 : COLOR.rgb;
	ROUGHNESS = diffuser ? .41 : finish;
	METALLIC = (!diffuser && finish < .45) ? .71 : .065;
	EMISSION = diffuser ? lamp * power : vec3(0.0);
}
