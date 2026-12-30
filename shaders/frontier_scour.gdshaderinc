// Freshly disturbed ground is evaluated in survey space. The pressure map
// remains a separate upper layer so a boot or cleat can cross the wash.
uniform vec4 bell_wash = vec4(0.);
uniform vec2 bell_lip = vec2(.57,.223);
uniform vec4 soil_boxes[8];
uniform vec2 soil_layers[8];
uniform int soil_count = 0;
varying vec2 ground_use;

// Work per nearby vertex only. A matching floor height prevents a pad on a
// roof projecting down onto a gallery or back up from the gallery floor.
vec2 soil_occupancy(vec3 p, float cover) {
	vec2 result = vec2(0.);
	for (int i=0; i<soil_count; i++) {
		vec4 site = soil_boxes[i];
		vec2 layer = soil_layers[i];
		vec2 offset = abs(p.xz-site.xy);
		float dy = abs(p.y-layer.x);
		if (layer.y<.5) {
			float edge = length(max(offset-site.zw,vec2(0.)));
			float packing = (1.-smoothstep(.07,1.57,edge))*(1.-smoothstep(.34,.87,dy));
			result.x = max(result.x,packing);
		} else {
			float cold = 1.-smoothstep(.34,1.12,length(offset)/site.z);
			if (layer.y>2.5) {
				cold = (1.-smoothstep(.13,.93,length(offset)/site.z))
					*(1.-smoothstep(.07,.32,cover))*(1.-smoothstep(1.4,4.,dy))*.76;
			} else if (layer.y>1.5) cold *= smoothstep(.47,.88,cover)*(1.-smoothstep(1.5,4.,dy));
			else cold *= 1.-smoothstep(.27,.84,dy);
			result.y = max(result.y,cold);
		}
	}
	return result;
}

// Inner blast strips loose fines. A cooler skirt of displaced powder
// settles beyond the four adjacent fans. Mirror only the nozzle centres,
// keeping grain breakup in the unmirrored world coordinate system.
vec2 jet_scour(vec3 p, vec2 chips, float pixel, float mask, inout vec3 n) {
	vec3 offset = p-bell_wash.xyz;
	float d2 = dot(offset.xz,offset.xz);
	if (bell_wash.w<=0. || d2>49. || abs(offset.y)>.78) return vec2(0.);
	float burn = mask*bell_wash.w*(1.-smoothstep(.23,.78,abs(offset.y)));
	vec2 outward = step(vec2(0.),offset.xz)*2.-1.;
	vec2 ray = offset.xz-outward*bell_lip.x;
	float radius = length(ray);
	vec2 axis = ray*inversesqrt(dot(ray,ray)+.028);
	float rake = dot(axis,outward)*.7071;
	float join = smoothstep(.015,.29,min(abs(offset.x),abs(offset.z)));
	// Radial texture coordinates form irregular fine rays without seams
	// from polar wrapping. Fade unresolved rays as the camera pulls back.
	float streak = .5;
	if (surface_detail>=1 && pixel<.12) {
		vec2 u = axis*.083 + outward*.27 + offset.xz*.0035;
		float mip = clamp(log2(1.+pixel*151./(.35+radius)),1.7,5.);
		float grain_ray = textureLod(deposit,u,mip).g;
		streak = mix(.5,smoothstep(.18,.62,grain_ray),1.-smoothstep(.023,.12,pixel));
	}
	streak = mix(.5,streak,join);
	float fan = smoothstep(.26,.91,rake)*join;
	float length_m = 1.28 + fan*(1.37+1.84*streak);
	float edge = radius/length_m + dot(chips,vec2(.11,.08));
	float stripped = (1.-smoothstep(.18,1.,edge))*(.72+.28*streak);
	float lip = 1.-smoothstep(.0,.28,abs(edge-.87));
	float cup = 1.-smoothstep(bell_lip.y*.64,bell_lip.y*2.12,radius);
	// Low, rounded bowl at each exit, never a displaced collision surface.
	n.xz -= axis*(cup*(1.-cup)*.42 + .048*stripped*fan)*burn;
	return vec2(max(cup,stripped),lip*(.49+.51*streak)*fan)*burn;
}
