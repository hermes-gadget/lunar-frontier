shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Analytic perspective camera in planet radii. This optional instrument
// uses the original home / ejecta / fines charts. No campaign telemetry.
uniform sampler2D home : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ejecta : filter_linear_mipmap, repeat_enable;
uniform sampler2D fines : filter_linear_mipmap, repeat_enable;
uniform int body = 1;
uniform mat3 orbit;
uniform vec3 sun;
uniform float altitude;
uniform float focal;
uniform float gain;
uniform float dust;
uniform vec4 transit;
uniform vec2 pointing;
uniform float uncovered;

float grain(vec2 p) {
	vec3 h = fract(p.xyx*vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx + 31.73);
	return fract((h.x+h.y)*h.z);
}

float band(float x, float k) {
	float t = fract(x);
	return mix(grain(vec2(floor(x),k)),grain(vec2(floor(x)+1.,k)),t*t*(3.-2.*t));
}

// Lambertian clouds, narrow ocean return, warm lights in temperate land
// clusters. The lights are illustrative and do not depict a city atlas.
vec3 earth(vec2 uv, float lod, float day, float glint) {
	vec3 map = textureLod(home,uv,lod).rgb;
	vec3 rgb = pow(map,vec3(2.2));
	float sea = smoothstep(.045,.22,map.b-map.r);
	float cloud = smoothstep(.50,.9,map.b);
	float night = (1.-smoothstep(-.18,.02,day))*(1.-sea)*(1.-cloud);
	vec2 p = uv*vec2(2.,1.);
	vec3 town = textureLod(ejecta,p*2.,lod).rgb;
	vec3 block = textureLod(fines,p*1.7,lod).rgb;
	float lamps = smoothstep(.55,.79,town.r)*smoothstep(.54,.72,block.b);
	lamps *= smoothstep(.12,.37,uv.y)*(1.-smoothstep(.58,.83,uv.y));
	float highlight = sea*(1.-cloud)*pow(glint,89.);
	vec3 land = mix(rgb,vec3(.014,.072,.23),.11);
	land += vec3(1.1,.94,.82)*highlight;
	return land*(.006+2.1*max(day,0.)) + vec3(1.,.51,.19)*night*lamps;
}

float shield(vec2 p, float radius) {
	float d = length(p)/radius;
	float cone = max(0.,1.-d);
	return cone*cone - .24*exp(-d*d*148.);
}

vec3 mars(vec2 uv, float lod, float day, vec3 n) {
	vec2 p = uv*vec2(2.,1.);
	vec3 bed = textureLod(ejecta,p,lod).rgb;
	vec3 sediment = textureLod(ejecta,p*5.+bed.rg*.044,lod+1.).rgb;
	vec3 grit = textureLod(fines,p*3.,lod+1.).rgb;
	// A broken equatorial rift, three aligned shields and a wide caldera
	// on the western plateau. Procedural landmarks, not a survey chart.
	vec2 q = p-vec2(.65,.55);
	float branch = abs(q.y+.018*sin(q.x*17.)+.036*(sediment.g-.42)+.011*(bed.r-.5));
	float rift = (1.-smoothstep(.002,.012,branch))*(1.-smoothstep(.11,.207,abs(q.x)));
	float cone = shield(p-vec2(.26,.395),.105);
	cone += .72*(shield(p-vec2(.40,.56),.053)+shield(p-vec2(.37,.51),.05)
		+shield(p-vec2(.34,.46),.051));
	float mineral = .56*bed.r+.27*bed.g+.28*sediment.b+.21*grit.b;
	float dark = smoothstep(.57,.77,mineral+.17*(uv.y-.5));
	vec3 soil = mix(vec3(.67,.274,.103),vec3(.148,.048,.024),dark);
	soil *= (.53+.57*sediment.r+.39*grit.b)*(1.-.65*rift);
	vec2 grad = vec2(dFdx(cone-.12*rift),dFdy(cone-.12*rift));
	soil *= 1.+clamp(dot(grad,(sun*orbit).xy)*47.,-.58,.56);
	soil *= .91+.3*dot(grit.rg,vec2(.7,-.46))+.18*cone;
	float cap = smoothstep(.91,.975,abs(n.y)+.093*(bed.r-.5)+.045*(sediment.r-.5));
	soil = mix(soil,vec3(.88,.87,.79),cap);
	float haze = smoothstep(.54,.80,textureLod(ejecta,p*vec2(1.,4.)+bed.gr*.04,lod).r);
	soil = mix(soil,vec3(.87,.47,.22),haze*.22);
	return soil*(.002+1.63*max(day,0.));
}

vec3 globe(vec3 ray, float pixel) {
	float radius = 1.+altitude;
	vec3 eye = vec3(0.,0.,radius);
	// Move the near-orbit optical axis toward the tangent so a low pass
	// keeps both terrain and the curved limb in frame.
	float tilt = max(0.,asin(1./radius)-.45*focal)*smoothstep(.45,1.4,1./(radius*focal));
	ray.yz = mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*ray.yz;
	float line = -dot(eye,ray);
	float b = length(cross(eye,ray));
	float limb = 1.-b;
	float width = pixel*radius;
	if (line<=0. || limb<-.09) return vec3(0.);
	vec3 hit = eye+ray*(line-sqrt(max(0.,1.-b*b)));
	vec3 n = orbit*normalize(hit);
	float day = dot(n,sun);
	float facing = max(.001,-dot(normalize(hit),ray));
	bool terra = body==1;
	vec3 air = terra ? vec3(.062,.364,1.) : vec3(.91,.365,.137);
	float scale = terra ? .0048 : .007;
	float rim = exp(-abs(limb)/max(scale,width))*(scale/max(scale,width));
	vec3 halo = air*rim*smoothstep(-.17,.55,day)*(terra ? 1.38 : .63);
	if (limb < -width) return halo;
	vec2 uv = vec2(.5+atan(n.x,n.z)/TAU,clamp(.5-asin(clamp(n.y,-1.,1.))/PI,.001,.999));
	float lod = max(0.,log2(325.*pixel*length(hit-eye)/max(.075,facing)));
	float glint = max(0.,dot(n,normalize(sun-orbit*ray+vec3(0.,.0001,0.))));
	vec3 surface = terra ? earth(uv,lod,day,glint) : mars(uv,lod,day,n);
	float path = pow(max(0.,1.-facing),3.);
	surface = mix(surface,air*max(0.,.09+day),path*(terra ? .87 : .46));
	return surface*smoothstep(-.54*width,.54*width,limb)+halo;
}

// Radially layered crater walls. Each range has its own angular profile,
// foothills and atmospheric path length, projected along the camera ray.
float ridge(float az, float k) {
	float x = az*(9.+2.*k)+k*31.;
	float mesa = smoothstep(.23,.78,band(x,k));
	return .047*mesa+.012*band(x*4.3,k)+.006*band(x*12.,k)
		+.002*band(x*58.,k)+.0007*band(x*225.,k);
}

vec3 sunset(vec3 ray, float pixel) {
	float angle = length(ray-sun);
	float horizon = exp(-max(ray.y,0.)*6.);
	float forward = exp(-angle*9.3);
	float daylight = smoothstep(-.16,.12,sun.y);
	float az = atan(ray.x,-ray.z);
	vec3 suspended = textureLod(ejecta,vec2(az*.43,ray.y*2.8),1.).rgb;
	float veil = dust*(.88+.18*suspended.g+.11*suspended.r);
	vec3 sky = mix(vec3(.23,.074,.045),vec3(.94,.39,.133),horizon);
	sky *= (.58+.61*daylight)*(.72+.27*veil);
	// Long low-angle path through iron-rich dust. The narrow forward
	// lobe is blue, while the broader sky remains amber and rose.
	float blue = smoothstep(0.,.65,veil)*(1.-smoothstep(.09,.39,sun.y));
	sky = mix(sky,vec3(.115,.288,.64),blue*exp(-angle*5.6));
	sky += vec3(.39,.63,1.)*forward*blue*1.48;
	sky += vec3(1.,.93,.84)*(exp(-angle*80.)*1.44+
		(1.-smoothstep(.00305-.5*pixel,.00305+.5*pixel,angle))*11.);
	vec3 result = sky;
	for (int i=0; i<4; i++) {
		float k = float(i);
		float crest = ridge(az,k)*(.62+.13*k)-.035-.036*k;
		float slope = crest-ray.y;
		float mask = smoothstep(-.6*pixel,.6*pixel,slope);
		vec3 scar = textureLod(ejecta,vec2(az*.81,ray.y*.94)+k*.125,1.).rgb;
		float gully = .9+.42*scar.g+.16*sin(900.*slope+scar.r*9.);
		vec3 rust = vec3(.123,.043,.025)*gully*(.35+.67*daylight);
		float path = exp2(1.14-k*.91)*veil;
		vec3 scatter = mix(vec3(.82,.27,.075),sky*.79,.58+.41*forward);
		result = mix(result,mix(rust,scatter,1.-exp(-path)),mask);
	}
	if (ray.y<-.072) {
		vec2 ground = ray.xz/(-ray.y);
		vec3 soil = textureLod(ejecta,ground*.064,.85).rgb;
		float lod = max(0.,log2(94.*pixel/(ray.y*ray.y)));
		vec3 pebbles = textureLod(fines,ground*.14,lod).rgb;
		float ripple = sin(138.*ground.y+18.*soil.r);
		float wet = smoothstep(.081,.14,-ray.y+.039*(soil.g-.5));
		float return_light = max(.06,.12+.24*soil.r+.31*pebbles.r+.41*(pebbles.b-.5)+.034*ripple);
		vec3 sand = vec3(.32,.101,.047)*return_light*(.59+daylight);
		result = mix(result,mix(sand,sky*.36,1.-exp(veil*.024/ray.y)),wet);
	}
	return result*(.115+.885*smoothstep(-.19,.025,sun.y));
}

// Negative Z points to Earth. Hide the solar photosphere with the true
// angular disc. Only the terrestrial limb carries a coloured atmosphere.
vec3 eclipse(vec2 p, float pixel) {
	vec2 xy=p+pointing;
	vec3 ray=normalize(vec3(xy,-1.));
	float theta=atan(length(ray.xy),-ray.z);
	float separation=length(transit.xy);
	vec3 centre=vec3(transit.xy*(sin(separation)/max(separation,.000001)),-cos(separation));
	float angle=atan(length(cross(centre,ray)),dot(centre,ray));
	float dz=theta-transit.z;
	float width=max(.000002,pixel*.7);
	float sky=smoothstep(-width,width,dz);
	float sunlit=1.-smoothstep(-width,width,angle-transit.w);
	float mu=sqrt(max(0.,1.-pow(angle/transit.w,2.)));
	vec3 star=vec3(6.4,5.98,5.46)*sunlit*sky*(.43+.57*mu);
	float az=atan(ray.y,ray.x+.000001);
	float clouds=.91+.09*sin(29.*az+3.*sin(7.*az))+.05*cos(79.*az);
	float distance_to_limb=abs(dz)/max(.000096,width);
	float near_sun=exp(-max(0.,angle-transit.w)*133.);
	float ring=exp(-1.46*distance_to_limb)*clouds;
	vec3 colour=star;
	colour+=vec3(.33,.027,.004)*ring*(.46+near_sun*2.);
	colour+=vec3(.43,.17,.055)*ring*pow(near_sun,4.);
	float glare=exp(-max(0.,angle-transit.w)*590.)*sqrt(uncovered);
	colour+=vec3(.63,.44,.23)*glare*sky;
	return colour;
}

void fragment() {
	vec2 p = (UV-.5)*vec2(32./9.,-2.)*focal;
	float pixel = 2.*focal*SCREEN_PIXEL_SIZE.y;
	vec3 ray = normalize(vec3(p,-1.));
	vec3 rgb = body==4 ? eclipse(p,pixel) : (body==3 ? sunset(orbit*ray,pixel) : globe(ray,pixel));
	// SDR finder and PNG share a bounded shoulder, independent of the
	// window colour space and of the expedition's scene tonemapper.
	rgb = max(vec3(0.),rgb*gain);
	vec3 mapped = clamp((rgb*(2.51*rgb+.03))/(rgb*(2.43*rgb+.59)+.14),vec3(0.),vec3(1.));
	COLOR = vec4(pow(mapped,vec3(1./2.2)),1.);
}
