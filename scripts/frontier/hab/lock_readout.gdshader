shader_type spatial;
render_mode unshaded, shadows_disabled;

// Relative pressure in percent for the labelled CABIN and LOCK faces,
// measured transfer direction (-1 recovery, +1 filling) and circuit power.
uniform vec4 reading;
const int bars[10] = int[10](63,6,91,79,102,109,125,7,127,111);

float digit(vec2 p,int value,float aa) {
	int bits = bars[clamp(value,0,9)];
	float h = abs(p.y);
	int crossbar = h<.114 ? 64 : (p.y>0. ? 1 : 8);
	int upright = p.y>0. ? (p.x>0. ? 2 : 32) : (p.x>0. ? 4 : 16);
	float dist = 1.;
	if ((bits & crossbar)!=0) dist = max(abs(p.x)-.095,abs(h-(crossbar==64 ? 0. : .205))-.018);
	if ((bits & upright)!=0) dist = min(dist,max(abs(abs(p.x)-.107)-.018,abs(h-.103)-.082));
	return 1.-smoothstep(-aa,aa,dist);
}

void fragment() {
	vec2 p = vec2(UV.x-.5,.5-UV.y);
	float aa = clamp(.55*fwidth(p.x),.001,.046);
	bool lock = COLOR.r>.5;
	float pc = clamp(lock ? reading.y : reading.x,0.,100.);
	int i = clamp(int(floor((p.x+.463)/.246)),0,2);
	int n = int(pc)/(i==0 ? 100 : i==1 ? 10 : 1);
	vec2 at = vec2((p.x+.34-.246*float(i))*1.22,p.y-.156);
	float lit = digit(at,n%10,aa)*float(i==2 || n>0);
	vec2 q = p-vec2(.366,.156);
	float slash = max(abs(q.y)-.097,abs(q.x-.61*q.y)-.012);
	float holes = min(length(q-vec2(-.043,.084)),length(q+vec2(-.043,.084)))-.026;
	lit = max(lit,1.-smoothstep(-aa,aa,min(slash,holes)));
	float band = max(abs(p.x)-.446,abs(p.y+.192)-.044);
	float cell = (p.x+.45)/.09;
	float level = 1.-smoothstep(-aa,aa,max(band,abs(fract(cell)-.5)*.09-.036));
	float filled = clamp(pc*.1-floor(cell),0.,1.);
	vec3 tint = pc>=92. ? vec3(.24,.86,.74) : vec3(1.,.47,.105);
	vec3 result = vec3(.004,.017,.023);
	if (reading.w>.5) {
		result += tint*(lit+level*(.16+.74*filled));
		// Direction arrows appear only on the chamber's two repeaters.
		if (lock && abs(reading.z)>.5) {
			float row = abs(fract(p.x*6.+.5)-.5);
			float arrow = abs(p.y+.363-(.044-.21*row)*reading.z)-.015;
			result += tint*(1.-smoothstep(-aa,aa,max(arrow,abs(p.x)-.41)));
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(result) : result;
}
