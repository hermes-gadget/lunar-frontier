// One record per visible drawing, even on a shared finish. Operational dust,
// abrasion, an installation-specific grain offset, and the footing altitude.
instance uniform vec4 service_data = vec4(0.0);

float foundry_hash(vec2 cell) {
	vec3 q = fract(cell.xyx * vec3(.1031,.103,.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}

// Broken deposits rather than a hard waterline. Coordinates stay with the
// moving part. Only the collection angle and distance to grade are vertical.
float weather_finish(inout vec3 paint, inout vec2 rm, vec3 point, float height,
		float upward, float lip, float recess, float px, float metal_cut, bool solar) {
	if (service_data.x <= 0.) return 0.;
	vec2 p = vec2(point.x + .61*point.z, point.y - .73*point.z) + service_data.z;
	vec2 tile = p*3.7;
	vec2 i = floor(tile);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(tile));
	float patchiness = mix(mix(foundry_hash(i),foundry_hash(i+vec2(1.,0.)),f.x),
		mix(foundry_hash(i+vec2(0.,1.)),foundry_hash(i+vec2(1.)),f.x),f.y);
	float ledge = smoothstep(.17,.89,upward);
	float foot = 1.-smoothstep(.06,.83,height+.34*(patchiness-.5));
	float grit = .34+.66*patchiness;
	float dust = service_data.x * grit * (.09+.39*ledge+.63*foot+.39*recess);
	if (solar) dust *= .48;
	dust = clamp(dust*(1.-.74*lip),0.,.84);

	// Finite rakes through the top coat, with a second bright cut on the
	// shoulder. Retire subpixel cuts before they turn into glitter.
	float cut = 0.;
	if (px < .012 && metal_cut>0.) {
		vec2 marks = vec2(p.x*5.,(p.y+.22*p.x)*29.);
		float pressure = foundry_hash(floor(marks));
		vec2 d = fract(marks)-.5;
		float track = abs(d.y + d.x*(pressure-.65));
		float rake = 1.-smoothstep(.016,.052+px*13.,track);
		rake += .52*(1.-smoothstep(.01,.032+px*13.,abs(track-.129)));
		cut = rake*(1.-smoothstep(.12,.47,abs(d.x)))*smoothstep(.67,.88,pressure)
			*(1.-smoothstep(.002,.012,px));
	}
	float bare = service_data.y * metal_cut * clamp(lip*(.25+patchiness)+cut,0.,1.);
	paint = mix(paint, OUTPUT_IS_SRGB ? vec3(.69,.69,.68) : vec3(.43,.43,.42), bare);
	rm = mix(rm,vec2(.32,.78),bare);
	paint = mix(paint, OUTPUT_IS_SRGB ? vec3(.46,.45,.44) : vec3(.18,.17,.16), dust);
	rm = mix(rm,vec2(.88,.015),dust);
	return max(dust,bare);
}
