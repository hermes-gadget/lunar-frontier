shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// LRO LOLA. The rock below the horizon stays on the same sphere as the
// orbit chart. Cross the play boundary using the survey's own edge height.
uniform sampler2D polar_range_height : filter_linear, repeat_disable;
uniform sampler2D polar_range : filter_linear_mipmap, repeat_disable;
uniform sampler2D bench : filter_linear, repeat_disable;
uniform vec3 solar = vec3(0.9435,0.1461,0.2975);
uniform int samples = 5;
const float RADIUS = 1737400.;
varying vec2 location;
varying float visibility;
varying float overlap;

float height(vec2 p) {
	return textureLod(polar_range_height,.5+p/204800.,0.).r;
}

float skyline(vec2 p, float y) {
	if (solar.y <= 0.) return 0.;
	float result = 1.;
	float run = 500.;
	float stride = exp(log(81.)/float(samples));
	for (int i=0; i<13; i++) {
		if (i>=samples) break;
		vec2 q = p+solar.xz*run;
		float rise = (height(q)-y-dot(q,q)*(.5/RADIUS))/run;
		result = min(result,smoothstep(-.012,.012,solar.y-rise));
		if (result<=0.) break;
		run *= stride;
	}
	return result;
}

void vertex() {
	float t = clamp(.5-.5*VERTEX.z,0.,1.);
	float run = 8160.*exp(t*2.465);
	location = (mat3(MODEL_MATRIX)*vec3(VERTEX.x,0.,-1.)).xz*run;
	overlap = smoothstep(8160.,36000.,run);
	float rock = height(location)-dot(location,location)*(.5/RADIUS);
	// A short buried skirt overlaps the displaced quadtree's last edge.
	vec2 join = location*(8192./run);
	float datum = textureLod(bench,.5+join/16004.,0.).r;
	// Don't extrude a peak on the survey edge radially into the
	// distance. It could otherwise occult the Sun at the map boundary.
	datum -= max(0.,datum)*smoothstep(8192.,8750.,run);
	float y = mix(datum,rock,overlap)-(1.-smoothstep(8160.,8480.,run))*72.;
	visibility = mix(1.,skyline(location,rock),overlap);
	vec4 eye = VIEW_MATRIX*vec4(location.x,y,location.y,1.);
	vec4 clip = PROJECTION_MATRIX*eye;
	// Keep angular scale and perspective interpolation, including beyond
	// the gameplay camera's far plane. Preserve near depth at the join.
	if (clip.w>13000.) {
		float d = 13000.+7400.*(1.-13000./clip.w);
		vec4 at_depth = PROJECTION_MATRIX*vec4(0.,0.,-d,1.);
		clip.z = at_depth.z*(clip.w/at_depth.w);
	}
	POSITION = clip;
}

void fragment() {
	vec2 slope = (texture(polar_range,.5+location/204800.).rg*255.-128.)/160.;
	slope = slope*mix(.18,1.,overlap)-location/RADIUS;
	vec3 n = normalize(vec3(-slope.x,1.,-slope.y));
	float cosine = max(0.,dot(n,solar));
	float key = visibility*cosine;
	float luma = (.197+.028*clamp(length(slope),0.,.55))*key;
	vec3 light = luma*vec3(1.,.973,.941)+vec3(.0065,.0074,.009)*n.y;
	if (OUTPUT_IS_SRGB) {
		light = 1.055*pow(light,vec3(1./2.4))-.055;
	}
	ALBEDO = light;
}
