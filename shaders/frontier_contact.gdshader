shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Local height, tyre phase (negative for left/right boots), physical length
// and load. Keep the most recent sole or cleat where paths cross.
uniform bool broad;
uniform float contact_y;
varying vec4 groove;
varying vec2 at;

void vertex() {
	groove = INSTANCE_CUSTOM;
	// Extend a tyre strip by a contact patch at each end. The centre
	// line still spans exactly the two sampled ground points, keeping
	// adjacent cleats in phase. Never extend a boot or recycled stamp.
	if (groove.y>=0. && groove.z>.1 && groove.a>0.) {
		VERTEX.y *= 1.+.32/groove.z;
	}
	at = VERTEX;
}

float soft_edge(float d,float aa) {
	return 1.-smoothstep(-aa,aa,d);
}

// The split heel, toe bridge and flex grooves follow the field suit sole
// in art/crew/footwear.py. Leave a little untouched dust at the instep.
const float rows[10] = float[10](-.087,-.061,-.033,-.004,.043,.072,.101,.132,.161,.187);
const float widths[10] = float[10](.048,.055,.053,.049,.055,.065,.068,.069,.066,.048);
vec2 boot(float aa) {
	float y = .051-at.y*.382;
	float x = at.x*.227;
	float right = groove.y < -1.5 ? 1. : -1.;
	float seam = abs(x);
	float w = .067+.010*smoothstep(.031,.084,y);
	w -= .012*exp(-pow(abs(y-.003)*20.,2.));
	w -= .031*smoothstep(.155,.218,y)+.024*smoothstep(.070,.111,-y);
	float outline = max(abs(x-right*.006)-w,abs(y-.051)-.158);
	float land = soft_edge(outline,aa);
	float lug = 0.;
	for(int i=0;i<10;i++) {
		float r = widths[i];
		float rib = y-rows[i]+(i<4?-1.:1.)*(seam-r*.5)*.23;
		float d = max(max(.004-seam,seam-r),abs(rib)-.009);
		if (i<3 || (i>=6 && i<=8))
			d = min(d,max(seam-.0065,abs(y-rows[i])-.007));
		lug = max(lug,soft_edge(d,aa));
	}
	float ridge = soft_edge(abs(outline-.004)-.005,aa*1.24);
	return vec2(.25*land+.75*lug,.92*ridge);
}

vec2 kestrel(float aa) {
	// Thirty-two bent cleats on the 625 mm rim. Running phase is
	// integrated over the grade, in either direction, by each strut.
	float x = abs(at.x)*.556;
	float stub = max(0.,abs(at.y)-.5)*groove.z;
	float radius = length(vec2(x,1.37*stub));
	float shoulder = radius-.201;
	float pressure = 1.-smoothstep(.149,.210,radius);
	float crust = soft_edge(abs(shoulder-.008)-.011,aa*1.30);
	float dist = (at.y+.5)*groove.z;
	float pitch = .12271846;
	float rib = abs(fract(groove.y+(dist-.035*min(x/.134,1.32))/pitch+.5)-.5)*pitch;
	float tooth = soft_edge(rib-.023,aa*1.20);
	float lip = soft_edge(abs(rib-.041)-.006,aa);
	return vec2(pressure*(.22+.78*tooth),crust+lip*.27*pressure);
}

void fragment() {
	float y = .5+(groove.x-contact_y)/40.;
	bool sole = groove.y<0.;
	float aa = max(fwidth(at.x)*(sole?.128:.28),.0014);
	vec2 depth;
	if (broad) {
		// The wide map samples a whole cleat per pixel at running
		// speed. Integrate its profile instead of aliasing the ribs.
		vec2 offset = max(vec2(0.),abs(at)-vec2(0.,sole?.24:.5));
		float r = length(offset*vec2(sole?.227:.556,groove.z*1.37));
		float lane = sole ? 1.-smoothstep(.036,.105,r) : 1.-smoothstep(.104,.224,r);
		float berm = sole ? 0. : 1.-smoothstep(.01,.069,abs(r-.208));
		float bridge = sole ? 0. : 1.-smoothstep(.003,.083,r);
		depth = vec2(lane*(sole?.14:.53-.115*bridge),berm*.16);
	} else {
		depth = sole ? boot(aa) : kestrel(aa);
	}
	if (groove.a<=0. || y<=0. || y>=1. || max(depth.x,depth.y)<.01) discard;
	// Transparent clear texels have B=A=0. Sampling B/A recovers height
	// without colour interpolation along the outline pulling marks down.
	COLOR = vec4(depth*groove.w,y,1.);
}
