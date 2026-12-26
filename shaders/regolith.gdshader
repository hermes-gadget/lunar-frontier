shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D relief : filter_linear, repeat_disable;
uniform bool traffic = false;
uniform float cascade_range = 0.;
uniform sampler2D sole_map : filter_linear, repeat_disable;
uniform sampler2D lane_map : filter_linear, repeat_disable;
uniform vec4 sole_rect;
uniform vec4 lane_rect;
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

// Occupied tiles keep one metre triangles even on Low. Follow the same
// diagonal as SurfaceTerrain instead of bridging a diagonal with a bilerp.
float near_surface(vec2 xz) {
	vec2 base = floor(xz);
	vec2 f = fract(xz);
	float step_xz = 1.0;
	if (f.x + f.y > 1.0) {
		base += vec2(1.0);
		step_xz = -1.0;
		f = 1.0 - f;
	}
	vec2 d = vec2(step_xz, 0.0);
	return (1.0 - f.x - f.y) * elevation(base)
		+ f.x * elevation(base + d.xy) + f.y * elevation(base + d.yx);
}

float exposure_at(vec2 xy, vec2 centre, float breakup) {
	return 1.0-smoothstep(13.,27.,length(xy-centre)+breakup);
}

void vertex() {
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float level;
	if (UV2.y > 1.5) {
		// Only Footing supplies this UV2 channel. Seat the inner edge of
		// each rim against the shoe and taper the outer edge to real soil.
		float ground = near_surface(xz);
		float seat = MODEL_MATRIX[3].y;
		level = mix(ground, max(seat, ground), UV.x);
		VERTEX.y += level - seat;
	} else {
		level = elevation(xz);
		VERTEX.y += level;
		// Only the height field needs the extra bias for grazing rays.
		if (IN_SHADOW_PASS) {
			VERTEX.y -= clamp(0.0014 / max(abs(PROJECTION_MATRIX[0][0]),.001),.015,.38);
		}
	}
	ground_pos = vec3(xz.x, level, xz.y);
	// Coarse terrain occlusion continues beyond the directional shadow cascades.
	float shadow = 0.0;
	if (!IN_SHADOW_PASS) {
		float t = 138.0;
		for (int i = 0; i < 20; i++) {
			vec2 coord = xz + t * sun_vector.xz;
			float dh = elevation(coord) - level - sun_vector.y * t;
			shadow = max(shadow, smoothstep(-0.0035, 0.004, dh / t));
			t *= 1.21;
		}
	}
	horizon = shadow;
}

float compressed(vec2 uv) {
	vec2 d = textureLod(sole_map,uv,0.).rg;
	// Compressed treads and a shallower displaced ridge, in metres.
	return dot(d,vec2(-.009,.0035));
}

vec3 impression(vec2 xz,inout vec3 n,float dist) {
	vec2 wide = (xz-lane_rect.xy)*lane_rect.z;
	float outer = 1.-smoothstep(.365,.488,max(abs(wide.x),abs(wide.y)));
	if (outer <= 0.) return vec3(0.);
	vec3 trail = textureLod(lane_map,wide+.5,0.).rgb*outer;
	vec2 local = (xz-sole_rect.xy)*sole_rect.z;
	float detail = 1.-smoothstep(.35,.49,max(abs(local.x),abs(local.y)));
	if (detail <= 0.) return trail;
	vec2 uv = local+.5;
	vec3 mark = textureLod(sole_map,uv,0.).rgb;
	if (mark.b+mark.g+mark.r > .002) {
		vec2 dx = vec2(sole_rect.w,0.);
		vec2 slope = vec2(compressed(uv-dx)-compressed(uv+dx),compressed(uv-dx.yx)-compressed(uv+dx.yx));
		n.xz += clamp(slope*(.5*sole_rect.z/sole_rect.w),vec2(-.41),vec2(.41))*detail*(1.-smoothstep(6.,24.,dist));
	}
	return mix(trail,mark,detail);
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
	float packing = 1.0;
	if (UV2.y > 1.5) {
		vec3 local_shape = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		n = normalize(mix(n, local_shape, clamp(UV2.y - 2.0, 0.0, 1.0)));
		packing = UV2.x;
		micro_n *= clamp(packing + .15, .52, 1.0);
	}
	vec3 track = vec3(0.);
	if (traffic && UV2.y < 1.5) track = impression(xz,n,range_m);
	n.xz += micro_n * micro*(1.-.48*track.b);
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
	// Footprints change local albedo, not emissive brightness. At night a
	// headlamp illuminates the same disturbed grains as the moving Sun.
	soil *= 1.0-.38*track.r-.09*track.b+.36*track.g;
	// Preserve ambient light and the hue of headlamps on nearby
	// terrain. Only blend in coarse occlusion as cascades fade out.
	float distant = cascade_range>0. ? smoothstep(cascade_range*.79,cascade_range,range_m) : 1.;
	ALBEDO = soil * mix(1.0, .17, horizon*distant) * packing;
	ROUGHNESS = clamp(.90 + (pumice.b-.5)*.21 - crystal*.29 - flash*.31 - track.b*.08, .24, 1.0);
	SPECULAR = .14+.29*crystal;
	METALLIC = iron*flank*.19;
}
