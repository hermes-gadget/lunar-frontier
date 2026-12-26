shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Per-vertex optical finish packed with the reflector material on export.
// Instance colour is linear. The fourth channel carries power to both lenses.
varying flat vec4 bus;

void vertex() {
	bus = INSTANCE_CUSTOM;
}

void fragment() {
	float panel = floor(UV2.x * 0.5);
	ROUGHNESS = clamp(UV2.x - 2.0 * panel, 0.05, 1.0);
	METALLIC = UV2.y;
	ALBEDO = COLOR.rgb;
	if (panel > 0.5) {
		vec3 lamp = panel > 2.5 ? vec3(1.0, 0.33, 0.055) : bus.rgb;
		float strength = panel > 2.5 ? 3.5 : (panel > 1.5 ? 1.9 : 5.7);
		ALBEDO *= 0.28;
		EMISSION = lamp * strength * bus.w;
	}
}
