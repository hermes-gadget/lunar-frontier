shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled, depth_draw_never;

// Each launch packet contains four corners. Large clasts tumble in 3D,
// while the much smaller grains describe their short travel during exposure.
uniform float age = -1.;
varying float opacity;
varying float glint;
varying float spill;
varying float fragment_type;

void vertex() {
	float t = age-CUSTOM0.w;
	float duration = CUSTOM1.x;
	float radius = CUSTOM1.y;
	float phase = CUSTOM1.z;
	fragment_type = CUSTOM1.w;
	glint = phase;
	opacity = 0.;
	spill = 0.;
	if (t <= 0. || t >= duration) {
		VERTEX = vec3(0.);
	} else {
		vec3 velocity = CUSTOM0.xyz;
		VERTEX += velocity*t-vec3(0.,.81*t*t,0.);
		opacity = smoothstep(0.,.035,min(t,duration-t));
		// Warm return from the deflector ends as the grains leave the
		// vent. Beyond it the grains only reflect their surroundings.
		spill = (1.-smoothstep(.0,4.8,length(velocity.xz)*t)) *
				(1.-smoothstep(.76,1.71,age));
		if (fragment_type > .5) {
			float a = (5.+phase*9.)*t+phase*TAU;
			vec3 axis = normalize(vec3(.38+phase,.84-phase,.23));
			vec3 corner = NORMAL*cos(a) + cross(axis,NORMAL)*sin(a)
					+ axis*dot(axis,NORMAL)*(1.-cos(a));
			VERTEX += corner*radius;
			NORMAL = corner;
		} else {
			vec3 flow = mat3(MODELVIEW_MATRIX)*(velocity-vec3(0.,1.62*t,0.));
			vec2 along = normalize(flow.xy+vec2(.00001));
			vec2 side = vec2(-along.y,along.x);
			float run = radius+.0032*length(flow.xy);
			VERTEX += transpose(mat3(MODELVIEW_MATRIX))*vec3(
					side*radius*UV.x+along*run*UV.y,0.);
			NORMAL = normalize(vec3(.17+.53*phase,1.,.35-phase*.9));
		}
	}
}

void fragment() {
	float coverage = fragment_type > .5 ? .94 : .81*(1.-smoothstep(.15,1.,dot(UV,UV)));
	vec3 tint = mix(vec3(.112,.109,.106),vec3(.424,.413,.401),glint);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	EMISSION = tint * vec3(.67,.332,.145) * spill;
	ROUGHNESS = .94;
	ALPHA = coverage*opacity;
}
