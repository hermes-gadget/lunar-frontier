shader_type spatial;

// A hardware finish per vertex. UV stores the original metalness and
// roughness. Decals, glass, displays and emissive lamps retain their own
// materials on separate surfaces.
void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055,vec3(2.4)),
				COLOR.rgb / 12.92,lessThan(COLOR.rgb,vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	METALLIC = UV.x;
	ROUGHNESS = UV.y;
}
