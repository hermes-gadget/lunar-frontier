shader_type sky;
render_mode disable_fog;

// Distances on the unit sphere. Keep the angular sizes independent of the
// visor zoom, render scale, docking camera and the display's aspect ratio.
uniform sampler2D earth_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_vector = vec3(0.85,0.1,0.51);
uniform vec3 earth_vector = vec3(0.,0.13,-0.9915);
uniform sampler2D night_map : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D stellar_atlas : hint_default_transparent, filter_nearest, repeat_disable;
uniform mat3 equator = mat3(1.);
uniform float star_gain = 0.;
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

// Project an equatorial sight line into the nearest-candidate lookup.
// Only the angular footprint of a real point is evaluated per pixel.
vec3 stars(vec3 ray, vec3 dx, vec3 dy, float pixel) {
	if (star_gain <= 0.) return vec3(0.);
	vec3 sight = ray*equator;
	vec2 uv = .5 + .5*sight.xy/(1.+abs(sight.z));
	uv.x = .5*(clamp(uv.x,0.,.99999) + step(sight.z,0.));
	vec4 point = textureLod(stellar_atlas,uv,0.);
	if (point.a <= 0.) return vec3(0.);
	float heat = length(point.xyz);
	// Invert the local ray projection at the candidate only. A circular
	// optical point stays round even at the edge of a wide visor.
	vec3 axis = equator*(point.xyz/max(.0001,heat));
	vec3 tangent = cross(ray,axis-ray);
	float area = abs(dot(ray,cross(dx,dy)));
	vec2 offset = vec2(dot(tangent,dy),-dot(tangent,dx))/max(area,1.0e-12);
	float sigma = clamp(.56*pixel,.000065,.0031)/max(pixel,.000001);
	float spot = exp(-.5*dot(offset,offset)/(sigma*sigma));
	vec3 tint = mix(vec3(.70,.83,1.),vec3(1.,.72,.50),clamp(heat-1.,0.,1.));
	// Compress the catalogue's dynamic range for the helmet display.
	float response = .30*pow(point.a,.66);
	return tint*spot*response*star_gain;
}

vec3 earth(vec3 sky, vec3 ray, vec3 centre, vec3 light, float pixel) {
	// Sphere intersection on a unit observer-to-Earth baseline. The near
	// root also corrects foreshortening at the finite-distance limb.
	vec3 impact = ray*dot(ray,centre)-centre;
	float r = length(impact)/earth_radius;
	float footprint = pixel/earth_radius;
	float z = sqrt(max(0.,1.-r*r));
	vec3 normal = normalize(impact/earth_radius-ray*z);
	vec3 geo = normal*equator;
	vec2 uv = vec2(atan(geo.y,geo.x)/TAU+.5+earth_spin,
			.5-asin(clamp(geo.z,-1.,1.))/PI);
	float arc = footprint/max(.3,z);
	float texels = float(textureSize(earth_map,0).y)/PI;
	float lod = max(0.,log2(texels*arc)-.45);
	vec3 land = textureLod(earth_map,uv,lod).rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	land = pow(land,vec3(2.2));
#endif
	float nl = dot(normal,light);
	float daylight = max(0.,nl);
	float ocean = smoothstep(.04,.22,land.b-land.r)*(1.-smoothstep(.2,.6,land.g));
	vec3 half_angle = normalize(light - ray*1.001);
	float glitter = ocean*pow(max(0.,dot(normal,half_angle)),65.);
	vec3 air = vec3(.068,.345,.94);
	float path = 1.-z;
	vec3 surface = mix(land,air,.085+.58*path*path);
	surface *= .0018 + 2.62*daylight;
	surface += vec3(1.,.93,.76)*glitter*daylight*.85;
	// Use the original illustrated map's bright cloud bands as a veil
	// over amber clusters. Keep the night hemisphere almost completely
	// dark at low exposure and sub-pixel city detail stable under zoom.
	float city_lod = max(0.,log2(arc*float(textureSize(night_map,0).y)/PI)-.6);
	float lamps = textureLod(night_map,uv,city_lod).r;
	float cover = smoothstep(.16,.8,min(land.r,land.b));
	float night = 1.-smoothstep(-.23,-.015,nl);
	surface += vec3(.152,.077,.029)*lamps*(1.-.87*cover)*night*smoothstep(0.,.32,z);
	// Only Earth has an atmosphere. Conserve the thin illuminated edge
	// as the projected diameter drops to a handful of pixels.
	float width = max(.024,.46*footprint);
	float edge = exp(-abs(r-1.)/width)*(.024/width);
	float lit = smoothstep(-.24,.48,nl);
	float mask = 1.-smoothstep(1.-.56*footprint,1.+.56*footprint,r);
	// Thin airglow at the night limb shares the atmosphere's filtered
	// width and integrated brightness falloff. Keep the cities in shadow.
	vec3 airglow = vec3(.012,.036,.033)*(1.-lit);
	return mix(sky,surface,mask) + edge*(air*(.003+lit*1.24)+airglow);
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
		vec3 dx = dFdx(ray);
		vec3 dy = dFdy(ray);
		float pixel = max(length(dx),length(dy));
		vec3 pole = normalize(earth_vector);
		float solar = length(ray-sun);
		radiance = stars(ray,dx,dy,pixel)*smoothstep(.14,.79,solar);
		if (solar < .15) {
			float disc = 1.-smoothstep(solar_radius-.62*pixel,solar_radius+.24*pixel,solar);
			// Restricted to the optics, with no suspended dust or sky tint.
			float rim = max(0.,solar-solar_radius);
			float glare = .58*exp(-rim*240.)+.055*exp(-rim*59.);
			radiance += vec3(1.,.962,.893)*(disc*46.+glare);
		}
		if (length(ray-pole) < earth_radius*1.17 + 2.*pixel) {
			radiance = earth(radiance,ray,pole,sun,pixel);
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
