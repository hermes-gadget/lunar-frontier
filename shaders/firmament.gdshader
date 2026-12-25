shader_type sky;
// Angular geometry seen by a camera on the near-side polar rim.
uniform sampler2D earth_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_vector = vec3(0.85,0.1,0.51);
uniform vec3 earth_vector = vec3(0.,0.13,-0.9915);
uniform float earth_spin = 0.034;
uniform float earth_radius = 0.01658;
uniform float solar_radius = 0.00464;

void sky() {
	vec3 ray = normalize(EYEDIR);
	vec3 sun = normalize(sun_vector);
	vec3 pole = normalize(earth_vector);
	float solar = length(ray - sun);
	float disc = 1.0-smoothstep(solar_radius-.0002,solar_radius+.0002,solar);
	vec3 black = vec3(0.00005,0.00006,0.00009);
	// There is no dust or scattering suspended in the vacuum. This small
	// diffraction lobe lives in the optics, close to the solar disc.
	vec3 sky = black + vec3(1.0,.96,.88) * (disc*58.0 + .19*exp(-solar*80.0));
	if (AT_CUBEMAP_PASS) {
		sky += vec3(.055,.052,.049) * smoothstep(.00,.37,-ray.y);
	}
	float distance_to_home = length(ray - pole);
	if (distance_to_home < earth_radius * 1.20) {
		vec3 east = normalize(cross(pole, vec3(0.,1.,0.)));
		vec3 north = cross(east,pole);
		vec2 xy = vec2(dot(ray,east),dot(ray,north)) / earth_radius;
		float r = length(xy);
		float z = sqrt(max(0.0,1.0-dot(xy,xy)));
		vec3 facing = normalize(vec3(xy,z));
		vec2 geo = mat2(vec2(-.927,.375),vec2(-.375,-.927))*facing.xy;
		vec2 uv = vec2(atan(geo.x,max(.001,z))/TAU+.5+earth_spin,
					.5-asin(clamp(geo.y,-1.,1.))/PI);
		vec3 lit = normalize(vec3(dot(sun,east),dot(sun,north),-dot(sun,pole)));
		float nl = dot(facing,lit);
		vec3 blue = vec3(.16,.46,.97);
		float limb = pow(1.0 - z, 2.25);
		vec3 surface = textureLod(earth_map,uv,0.9).rgb;
		surface = mix(surface, blue, limb*.57+.055) * (max(0.0,nl)*2.35+.034);
		float halo = exp(-abs(r-1.0)*42.) * smoothstep(-.21,.47,nl);
		sky = mix(sky,surface,1.-smoothstep(.984,1.02,r)) + halo*blue*.74;
	}
	COLOR = sky;
}
