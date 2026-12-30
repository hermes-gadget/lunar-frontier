shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Wrapped shaft seconds, carriage phase, process class, distance fade.
instance uniform vec4 work = vec4(0.);
varying flat vec3 body;
varying flat vec3 glow;
varying flat vec2 finish;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float age = fract(work.x+r.x);
	vec3 source = vec3(0.);
	vec3 speed = vec3(0.);
	vec3 size = vec3(.029,.017,.022)*(.38+.91*r.w);
	glow = vec3(0.);
	finish = vec2(.88,.02);
	float keep = work.w;
	if (work.z<3.5) {
		bool ice = work.z==1. || work.z==3.;
		body = ice ? vec3(.58,.75,.84) : vec3(.23,.206,.19);
		body *= .55+.78*r.y;
		if (ice) finish = vec2(.31,.05);
		if (work.z<1.5) {
			// M01 buckets leave the bed travelling along +X.
			source = vec3(.15*r.z,0.,.29*(r.y-.5));
			speed = vec3(.38+.75*r.y,.21+.49*r.z,-.21-.85*r.w);
		} else {
			// G12 cuts at both 0.70 m crown rims with opposite hands.
			float hand = r.y<.5 ? -1. : 1.;
			vec3 radial = vec3(cos(TAU*r.z),0.,sin(TAU*r.z));
			source = vec3(0.,.084,1.6*hand)+radial*.704;
			speed = radial*(.37+.53*r.y) + vec3(-radial.z*hand,.26+.42*r.w,radial.x*hand);
		}
	} else {
		bool weld = work.z>4.5;
		age = fract(age*2.)*.5;
		// Reconstruct the travelling tool at *release*, so chips do
		// not slide along with the head once they are in free flight.
		bool bead = weld && INSTANCE_ID==0;
		if (bead) age = 0.;
		source.x = .474*sin(work.y-1.08*age);
		speed = vec3((r.y-.5)*2.05,.23+1.19*r.z,-.39-.73*r.w);
		size = vec3(.035,.009,.013)*(.62+.62*r.y);
		body = vec3(.45,.42,.36);
		finish = vec2(.32,.74);
		if (weld) {
			float heat = 1.-smoothstep(.01,.39,age);
			glow = vec3(2.6,.76,.12)*heat*heat;
			size *= vec3(1.47,.75,.71);
			if (bead) {
				glow = vec3(1.32,2.14,2.58);
				size = vec3(.034,.024,.032);
			}
		}
		keep *= 1.-smoothstep(.31,.49,age);
	}
	vec3 path = source + speed*age - vec3(0.,.81*age*age,0.);
	if (work.z<3.5) keep *= smoothstep(0.,.038,path.y+(work.z<1.5 ? .075 : 0.));
	vec3 axis = normalize(speed-vec3(0.,1.62*age,0.));
	vec3 side = normalize(cross(axis,vec3(0.,1.,0.)));
	mat3 frame = mat3(axis,cross(side,axis),side);
	VERTEX = path + frame*(VERTEX*size*keep);
	NORMAL = frame*NORMAL;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(body) : body;
	METALLIC = finish.y;
	ROUGHNESS = finish.x;
	EMISSION = glow;
}
