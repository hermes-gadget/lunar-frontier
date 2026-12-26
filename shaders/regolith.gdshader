shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D deposit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_vector = vec3(0.85, 0.1, 0.51);
uniform float micro = 1.0;
uniform float albedo_level = 0.205;
uniform vec2 frozen_bed;
uniform vec2 glassy_bed;
uniform vec2 basalt_bed;
uniform vec2 titanium_bed;
uniform vec2 silts_bed;
varying vec3 ground_pos;
varying float horizon;

float elevation(vec2 xz) {
	return textureLod(relief, xz / 6145.0 + 0.5, 0.0).r;
}

float exposure_at(vec2 xy, vec2 centre, float breakup) {
	return 1.0-smoothstep(13.,27.,length(xy-centre)+breakup);
}

void vertex() {
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float level = elevation(xz);
	VERTEX.y += level;
	// Only the height field needs the additional slope bias for grazing rays.
	// Keep vehicle and hardware shadow casters close to their actual surface.
	if (IN_SHADOW_PASS) {
		VERTEX.y -= clamp(0.0014 / max(abs(PROJECTION_MATRIX[0][0]),.001),.015,.38);
	}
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
	mat2 twist = mat2(vec2(0.819152,0.573576),vec2(-0.573576,0.819152));
	vec2 warped = xz + marbling.rg * 1.85;
	vec3 fines = texture(grain, warped / 6.4).rgb;
	vec3 pumice = texture(grain, twist * xz / 14.7).rgb;
	vec3 silt = texture(grain, transpose(twist) * warped / 4.75).rgb;
	vec3 clay = texture(deposit, xz / 39.0).rgb;
	float range_m = length(CAMERA_POSITION_WORLD - ground_pos);
	float step_m = clamp(range_m * 0.0015, 0.61, 6.0);
	vec2 offset = vec2(step_m,0.0);
	vec2 deriv = vec2(elevation(xz - offset.xy) - elevation(xz + offset.xy),
					  elevation(xz - offset.yx) - elevation(xz + offset.yx)) / (step_m * 2.0);
	float streak = smoothstep(.24,.68,marbling.x*.56 + clay.z*.44);
	vec2 micro_n = mix(fines.rg*2.-1.,twist*(silt.rg*2.-1.),streak) * 0.27;
	micro_n += transpose(twist) * (pumice.rg*2.0-1.0) * .125;
	micro_n *= 1.-smoothstep(8.,86.,range_m)*.93;
	vec3 n = normalize(vec3(deriv.x, 1.0, deriv.y));
	float slope = smoothstep(0.916,0.999,n.y);
	n.xz += micro_n * micro;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float dust = (mix(fines.b,silt.b,streak) - .505) * .86 + (pumice.b - .51) * .62;
	float minerals = dot(marbling - 0.5, vec3(.46,.21,-.07)) + (clay.r - 0.5) * .21;
	vec3 soil = mix(vec3(.83,.816,.81),vec3(1.10,1.04,.97),slope);
	soil *= albedo_level * max(.20,1.0 + dust + minerals);
	// A bed follows the broad dust strata, with a ragged perimeter.
	// This layer is reflective only. A lamp is needed in the cold trap.
	float wear = (clay.g-.5)*22. + dust*3.8;
	float ice = exposure_at(xz,frozen_bed,wear);
	float glass = exposure_at(xz,glassy_bed,wear);
	float lava = exposure_at(xz,basalt_bed,wear);
	float iron = exposure_at(xz,titanium_bed,wear);
	float fines_mask = exposure_at(xz,silts_bed,wear);
	float flank = smoothstep(.22,.69,clay.r*.53+pumice.b*.35+silt.b*.12);
	float band = sin(dot(xz,vec2(.76,1.81)) + clay.b*5.5 + pumice.r*.71);
	float broken = smoothstep(.32,.75,mix(fines.b,silt.b,.33) + .35*(clay.b-.5));
	float edge = (1.-smoothstep(.02,.19,abs(band)))*broken;
	float salt = clamp(ice*(.21+.51*broken+.36*edge+.25*flank),0.,1.);
	float bright = (1.+dust*.85)*(.28+.51*edge+.13*broken);
	soil = mix(soil,soil*vec3(.37,.39,.42),lava*(.58+.38*flank));
	soil = mix(soil,soil*vec3(.53,.44,.41),iron*(.58+.42*broken));
	soil = mix(soil,vec3(1.,.978,.928)*bright,glass*(.42+.56*flank));
	soil = mix(soil,soil*vec3(1.09,.91,.78),fines_mask*(.46+.48*broken));
	soil = mix(soil,vec3(.60,.88,1.)*bright,salt);
	float crystal = clamp(salt+glass*.55*broken+iron*flank*.57,0.,1.);
	float flash = smoothstep(.68,.82,fines.b)*crystal;
	soil += vec3(.24,.38,.46)*flash;
	ALBEDO = soil * mix(1.0, .17, horizon);
	ROUGHNESS = clamp(.90 + (pumice.b-.5)*.21 - crystal*.29 - flash*.31, .24, 1.0);
	SPECULAR = .14+.29*crystal;
	METALLIC = iron*flank*.19;
}
