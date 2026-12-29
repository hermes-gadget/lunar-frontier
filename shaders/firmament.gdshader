shader_type sky;
render_mode disable_fog;

// Distances on the unit sphere. Keep the angular sizes independent of the
// visor zoom, render scale, docking camera and the display's aspect ratio.
uniform sampler2D earth_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_vector = vec3(0.85,0.1,0.51);
uniform vec3 earth_vector = vec3(0.,0.13,-0.9915);
uniform vec3 polar_axis = vec3(0.,1.,0.);
uniform float earth_spin = 0.034;
uniform float earth_radius = 0.01658;
uniform float solar_radius = 0.00464;
// Terrain slope at twelve world azimuths starting at -Z. Unsurveyed
// cameras, including orbital downlink, keep the broad lunar return.
uniform vec4 ridge_0 = vec4(-1.);
uniform vec4 ridge_1 = vec4(0.);
uniform vec4 ridge_2 = vec4(0.);

float skyline(int i) {
	if (i < 4) return ridge_0[i];
	if (i < 8) return ridge_1[i-4];
	return ridge_2[i-8];
}

// World-fixed mottling below the silhouette, band limited to the small
// reflection map. This path never runs for a visible background pixel.
float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.-2.*t);
	vec4 q = fract(dot(cell,vec2(.1031,.11369)) + vec4(0.,.1031,.11369,.21679));
	q = fract(q*(q+33.33));
	return mix(mix(q.x,q.y,t.x),mix(q.z,q.w,t.x),t.y);
}

vec3 lunar_return(vec3 ray, vec3 sun) {
	if (ridge_0.x < -1.5) return vec3(.014,.017,.022)*(1.-.46*ray.y);
	if (ridge_0.x < 0.) {
		float soil = smoothstep(-.015,.11,-ray.y);
		return vec3(.183,.188,.197)*soil*(1.-.36*dot(ray,sun));
	}
	if (ray.y > .61) return vec3(0.);
	float slope = ray.y*inversesqrt(max(dot(ray.xz,ray.xz),.0001));
	float top = 0.;
	if (slope > -.075) {
		float k = 12.*fract(atan(ray.x,-ray.z)/TAU);
		int i = min(int(k),11);
		top = mix(skyline(i),skyline((i+1)%12),k-float(i));
		if (slope > top+.023) return vec3(0.);
	}
	// A stereographic projection through the upper pole avoids seams
	// at the face boundaries and at the nadir of the radiance map.
	vec2 ground = ray.xz/(1.-ray.y);
	float soil = patches(ground*8.5);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	soil = .63*soil+.37*patches(ground*27.3);
#endif
	float direct = dot(ray.xz,sun.xz);
	vec3 dust = vec3(.171,.163,.153)*(1.-.44*direct)*(.45+1.10*soil);
	float rise = smoothstep(-.073,.012,slope);
	float lit = clamp(sun.y-direct*(.39+top),0.,1.);
	vec3 bluff = vec3(.058,.065,.078) + vec3(.93,.89,.84)*lit*(.53+.94*soil);
	return mix(dust,bluff,rise)*(1.-smoothstep(top-.023,top+.023,slope));
}

// Fixed directions, no twinkle. Each cube face has 64 x 64 cells. Correct
// for the solid angle of those cells and inset the points from their edges.
// Evaluate the spot in angular space, so a star near a corner stays round.
vec3 stars(vec3 sight, float pixel) {
	vec3 a = abs(sight);
	vec3 face = sight;
	float axis = 0.;
	if (a.x > max(a.y,a.z)) {
		face = sight.yzx;
		axis = 2.;
	} else if (a.y > a.z) {
		face = sight.zxy;
		axis = 4.;
	}
	float z = abs(face.z);
	vec2 xy = face.xy * (32. / z);
	vec3 seed = vec3(floor(xy),axis + step(0.,face.z));
	vec3 h = fract(seed * vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx + 31.73);
	h = fract((h.xxy + h.yzz)*h.zyx);
	float chance = .048*z*z*z;
	if (h.z >= chance) return vec3(0.);
	vec2 centre = floor(xy) + .2 + .6*h.xy;
	vec3 delta = face - normalize(vec3(centre/32.,sign(face.z)));
	float sigma = max(.00036,.57*pixel);
	float spot = exp(-.5*dot(delta,delta)/(sigma*sigma));
	float flux = 1. - h.z/chance;
	vec3 tint = mix(vec3(.70,.86,1.),vec3(1.,.86,.68),h.x);
	return tint * spot * (.012 + .16*flux*flux*flux);
}

vec3 earth(vec3 sky, vec3 ray, vec3 light, float pixel) {
	vec2 xy = ray.xy / earth_radius;
	float r = length(xy);
	float footprint = pixel/earth_radius;
	float z = sqrt(max(0.,1.-dot(xy,xy)));
	vec3 facing = normalize(vec3(xy,z));
	vec2 geo = mat2(vec2(-.927,.375),vec2(-.375,-.927))*facing.xy;
	vec2 uv = vec2(atan(geo.x,max(.001,z))/TAU+.5+earth_spin,
			.5-asin(clamp(geo.y,-1.,1.))/PI);
	// At normal visor scale the whole map spans very few pixels. Filter
	// in angular units, including foreshortening near the limb.
	float texels = float(textureSize(earth_map,0).y)/PI;
	float lod = max(0.,log2(texels*footprint/max(.33,z))-.45);
	vec3 land = textureLod(earth_map,uv,lod).rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	land = pow(land,vec3(2.2));
#endif
	float nl = dot(facing,light);
	float daylight = max(0.,nl);
	float ocean = smoothstep(.04,.22,land.b-land.r)*(1.-smoothstep(.2,.6,land.g));
	vec3 half_angle = normalize(light + vec3(0.,0.,1.001));
	float glitter = ocean*pow(max(0.,dot(facing,half_angle)),65.);
	vec3 air = vec3(.068,.345,.94);
	float path = 1.-z;
	vec3 surface = mix(land,air,.085+.58*path*path);
	surface *= .013 + 2.62*daylight;
	surface += vec3(1.,.93,.76)*glitter*daylight*.85;
	// Only Earth has an atmosphere. Conserve the thin illuminated edge
	// as the projected diameter drops to a handful of pixels.
	float width = max(.024,.46*footprint);
	float edge = exp(-abs(r-1.)/width)*(.024/width);
	float lit = smoothstep(-.24,.48,nl);
	float mask = 1.-smoothstep(1.-.56*footprint,1.+.56*footprint,r);
	return mix(sky,surface,mask) + edge*air*(.018+lit*1.24);
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	vec3 sun = normalize(sun_vector);
	vec3 radiance = vec3(0.);
	if (AT_CUBEMAP_PASS) {
		// The sun already supplies direct specular. Integrating its disc
		// a second time causes glints to jump between radiance texels.
		radiance = lunar_return(ray,sun);
	} else {
		float pixel = max(length(dFdx(ray)),length(dFdy(ray)));
		vec3 pole = normalize(earth_vector);
		vec3 east = normalize(cross(pole,polar_axis));
		vec3 north = cross(east,pole);
		vec3 sight = vec3(dot(ray,east),dot(ray,north),dot(ray,pole));
		float solar = length(ray-sun);
		radiance = stars(sight,pixel)*smoothstep(.14,.79,solar);
		if (solar < .15) {
			float disc = 1.-smoothstep(solar_radius-.62*pixel,solar_radius+.24*pixel,solar);
			// Restricted to the optics, with no suspended dust or sky tint.
			float rim = max(0.,solar-solar_radius);
			float glare = .58*exp(-rim*240.)+.055*exp(-rim*59.);
			radiance += vec3(1.,.962,.893)*(disc*46.+glare);
		}
		if (length(ray-pole) < earth_radius*1.17 + 2.*pixel) {
			vec3 light = vec3(dot(sun,east),dot(sun,north),-dot(sun,pole));
			radiance = earth(radiance,sight,light,pixel);
		}
	}
	// The Compatibility sky pass takes display-encoded values before
	// its own conversion to linear light for tonemapping.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	radiance = mix(radiance*12.92,1.055*pow(radiance,vec3(1./2.4))-.055,
			step(vec3(.0031308),radiance));
#endif
	COLOR = radiance;
}
