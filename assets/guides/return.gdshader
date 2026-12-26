shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// White glass-bead strip. A local headlamp near the eye brightens the
// return, with no light source or atmospheric beam at the marker.
void fragment() {
	ALBEDO = vec3(.935, .958, .961);
	ROUGHNESS = .47;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float gain = .84;
	if (!LIGHT_IS_DIRECTIONAL) {
		float facing = max(dot(LIGHT, VIEW), 0.0);
		gain += 7.0 * pow(facing, 96.0);
	}
	DIFFUSE_LIGHT += (ndl * gain * ATTENUATION / PI) * LIGHT_COLOR;
}
