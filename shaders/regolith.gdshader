shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D deposit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_vector = vec3(0.85, 0.1, 0.51);
uniform float micro = 1.0;
uniform float albedo_level = 0.19;
varying vec3 ground_pos;
varying float horizon;

float elevation(vec2 xz) {
	return textureLod(relief, xz / 6145.0 + 0.5, 0.0).r;
}

void vertex() {
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float level = elevation(xz);
	VERTEX.y += level;
	ground_pos = vec3(xz.x, level, xz.y);
	// Coarse terrain occlusion continues beyond the directional shadow cascades.
	float shadow = 0.0;
	float t = 138.0;
	for (int i = 0; i < 20; i++) {
		vec2 coord = xz + t * sun_vector.xz;
		float dh = elevation(coord) - level - sun_vector.y * t;
		shadow = max(shadow, smoothstep(-0.0035, 0.004, dh / t));
		t *= 1.21;
	}
	horizon = shadow;
}

void fragment() {
	vec2 xz = ground_pos.xz;
	vec3 marbling = texture(deposit, xz / 372.0).rgb;
	vec2 warped = xz + marbling.rg * 1.23;
	vec3 fines = texture(grain, warped / 6.4).rgb;
	vec3 pumice = texture(grain, vec2(-xz.y, xz.x) / 17.52).rgb;
	vec3 clay = texture(deposit, xz / 39.0).rgb;
	float range_m = length(CAMERA_POSITION_WORLD - ground_pos);
	float step_m = clamp(range_m * 0.0015, 0.61, 6.0);
	vec2 offset = vec2(step_m,0.0);
	vec2 deriv = vec2(elevation(xz - offset.xy) - elevation(xz + offset.xy),
					  elevation(xz - offset.yx) - elevation(xz + offset.yx)) / (step_m * 2.0);
	vec2 micro_n = (fines.rg * 2.0 - 1.0) * 0.43 + (pumice.gr * 2.0 - 1.0) * vec2(0.17,-0.17);
	vec3 n = normalize(vec3(deriv.x, 1.0, deriv.y));
	float slope = smoothstep(0.916,0.999,n.y);
	n.xz += micro_n * micro;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float dust = (fines.b - .50) * .86 + (pumice.b - .50) * .63;
	float minerals = dot(marbling - 0.5, vec3(.37,.16,-.08)) + (clay.r - 0.5) * .21;
	vec3 soil = mix(vec3(.83,.816,.81),vec3(1.10,1.04,.97),slope);
	soil *= albedo_level * max(.20,1.0 + dust + minerals);
	ALBEDO = soil * mix(1.0, .17, horizon);
	ROUGHNESS = clamp(.90 + (pumice.b-.5)*.21, .68, 1.0);
	SPECULAR = .14;
}
