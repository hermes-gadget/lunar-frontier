shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Positive Z follows the exhaust. Distances are in local nozzle radii.
// The rig samples absolute clock and valve positions even while the scene is paused.
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float burn = 0.;
uniform float srgb_gain = 1.;
uniform float clock_phase = 0.;
uniform float reach = 14.;
uniform float support = 14.;
uniform float flare = .49;
uniform float seed = 0.;
uniform int taps = 11;
uniform int mode = 0;  // 0 engine, 1 attitude, 2 deflector
varying vec3 eye;
varying vec3 entrance;

void vertex() {
	eye = (inverse(MODELVIEW_MATRIX)*vec4(0.,0.,0.,1.)).xyz;
	entrance = VERTEX;
}

// The front surface is an inscribed polygon. Starting inside the circular
// envelope leaves just one positive exit root, or the end-cap intersection.
float path_in_gas(vec3 p, vec3 d) {
	float cap = d.z > 0. ? reach-p.z : -p.z;
	float travel = abs(d.z) < .000001 ? 10000. : cap/d.z;
	float r = 1.+flare*p.z;
	float a = dot(d.xy,d.xy)-flare*flare*d.z*d.z;
	float b = dot(p.xy,d.xy)-r*flare*d.z;
	float c = min(0.,dot(p.xy,p.xy)-r*r);
	float disc = b*b-a*c;
	if (disc > 0.) {
		if (b > 0.) {
			travel = min(travel,-c/(b+sqrt(disc)));
		} else if (a > .000001) {
			travel = min(travel,(sqrt(disc)-b)/a);
		}
	}
	return max(0.,travel);
}

vec3 radiant(vec3 p) {
	float z = max(0.,p.z);
	float aperture = 1.+flare*z;
	vec2 flow = p.xy/aperture;
	float r2 = dot(flow,flow);
	float phase = clock_phase+seed;
	// Advect fine streamlines with the expanding gas. Only integer
	// multiples of the wrapped clock are continuous through a full turn.
	// Reduce angular detail at lower quadrature budgets.
	float fine = smoothstep(5.,11.,float(taps));
	float u = sin(1.57*z-21.*phase+flow.x*14.+flow.y*3.7);
	float v = sin(1.09*z-14.*phase+flow.y*15.-flow.x*7.6+.67*u);
	float w = sin(2.54*z-33.*phase+flow.x*8.+flow.y*10.2+v);
	float mottling = 1.+(.073+.058*fine)*u+.089*v+.078*fine*w;
	float edge = (1.-smoothstep(.35,.95,r2))*(1.-smoothstep(.51,1.,z/reach));
	float near_lip = smoothstep(-.045,.115,z);
	float expansion = 1.+z*(mode == 2 ? .138 : (mode == 1 ? .553 : .401));
	float density = near_lip*edge*mottling/(expansion*expansion*expansion);
	vec2 inner = p.xy/(1.+.228*z);
	float core = exp(-4.22*dot(inner,inner));
	float mantle = exp(-10.6*abs(r2-.441-.032*u-.018*v));
	vec3 cool = vec3(.246,.482,1.);
	vec3 hot = vec3(1.21,.899,.648);
	vec3 sheath = vec3(.382,.415,1.);
	if (mode == 1) {
		cool = vec3(.49,.685,1.);
		hot = vec3(.775,.894,1.);
		sheath = cool;
	} else if (mode == 2) {
		density /= sqrt(expansion);
		cool = vec3(.598,.47,.38);
		hot = vec3(1.,.632,.344);
		sheath = vec3(1.,.416,.117);
	}
	// The hot throat cools into a faint mantle in vacuum. No pressure
	// diamonds, detached cards or suspended smoke.
	float throat = 1.-smoothstep(.08,2.72,z);
	vec3 centre = mix(cool,hot,.90*throat);
	vec3 annulus = mix(sheath,hot,.54*throat);
	return density*(centre*(.121+1.18*core)+cool*.085+annulus*(.36*mantle));
}

void fragment() {
	// A camera may enter the support mesh before the gas reaches it.
	bool inside = eye.z > 0. && eye.z < support && length(eye.xy) < 1.+flare*eye.z;
	if (FRONT_FACING == inside || burn <= .0) {
		discard;
	}
	vec3 dir = normalize(entrance-eye);
	vec3 p = inside ? eye : entrance;
	// The lit length can stop at the deck even though the physical envelope
	// is long enough to contain the full in-flight expansion.
	if (p.z > reach && dir.z < -.000001) {
		p += dir*((reach-p.z)/dir.z);
	}
	if (p.z > reach+.002) {
		discard;
	}
	float path = path_in_gas(p,dir);
	float raw = textureLod(opaque_depth,SCREEN_UV,0.).r;
	vec4 depth = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,mix(CLIP_SPACE_FAR,1.,raw),1.);
	float metres = length((MODEL_MATRIX*vec4(dir,0.)).xyz);
	float available = length(depth.xyz)/(max(depth.w,.00000001)*metres)-length(p-eye);
	path = min(path,available);
	if (path < .0001) {
		discard;
	}

	vec3 integrated = vec3(0.);
	float step_width = path/float(taps);
	// Give axial views more samples close to the lip, where the gas is dense.
	float bias = .82*sign(dir.z)*smoothstep(.18,.88,abs(dir.z));
	for (int i = 0; i < 16; i++) {
		if (i >= taps) {
			break;
		}
		float t = (float(i)+.5)/float(taps);
		float s = t+bias*(t*t-t);
		integrated += radiant(p+dir*(s*path)) * (1.+bias*(2.*t-1.));
	}
	float intensity = mode == 0 ? 1.22 : (mode == 1 ? 1.16 : .455);
	vec3 energy = integrated*(step_width*intensity*burn);
	if (OUTPUT_IS_SRGB) {
		energy = mix(energy*12.92,1.055*pow(energy,vec3(1./2.4))-.055,step(vec3(.0031308),energy));
		energy *= srgb_gain;
	}
	ALBEDO = energy;
	ALPHA = 1.;
}
