shader_type canvas_item;
render_mode unshaded;
// Imprint K6 and H8 suspension footprints in metres. R is depression,
// G the displaced edge and B compaction. Channels are data, never light.
uniform bool broad;
varying vec4 groove;
varying vec2 footprint;
void vertex() {
	footprint=VERTEX;
	groove=INSTANCE_CUSTOM;
}

float compact(float d,float pixel) {
	return 1.-smoothstep(-pixel,pixel,d);
}

// Dimensions from art/crew/footwear.py, from heel to toe.
const float centres[10]=float[10](-.087,-.061,-.033,-.004,.043,.072,.101,.132,.161,.187);
const float widths[10]=float[10](.048,.055,.053,.049,.055,.065,.068,.069,.066,.048);
vec4 sole(vec2 p,float pixel) {
	float y=-p.y*.382+.051;
	float x=p.x*.227;
	float seam=abs(x);
	float w=.067+.010*smoothstep(.031,.084,y);
	w-=.012*exp(-pow(abs(y-.003)*20.,2.));
	w-=smoothstep(.155,.218,y)*.031;
	w-=smoothstep(.070,.111,-y)*.024;
	float outline=max(abs(x-groove.y*.006)-w,abs(y-.051)-.158);
	float land=compact(outline,pixel*1.75);
	float tread=0.;
	for(int i=0;i<10;i++) {
		float r=widths[i];
		float angle=i<4?-1.:1.;
		float offset=y-centres[i]+angle*(seam-r*.5)*.23;
		float toe=max(max(.004-seam,seam-r),abs(offset)-.009);
		if(i<3 || (i>=6 && i<=8)) {
			toe=min(toe,max(seam-.0065,abs(y-centres[i])-.007));
		}
		tread=max(tread,compact(toe,pixel));
	}
	float edge=compact(abs(outline-.004)-.005,pixel*1.24);
	float h=land*.27+tread*.71;
	return vec4(h,edge,land,max(max(land,edge),tread));
}

vec4 wheels(vec2 p,float pixel) {
	bool truck=groove.x>1.5;
	float pitch=truck?.145351:.122718;
	float depth=truck?.255:.201;
	float x=abs(p.x)*(truck?.683:.556);
	float edge=x-depth;
	float pressure=1.-smoothstep(depth*.74,depth+.009,x);
	float crust=compact(abs(edge-.008)-.011,pixel*1.3);
	float skirt=compact(edge-.023,pixel*1.3);
	float dist=(p.y+.5)*groove.z;
	float offset=truck?mix(.028,-.024,smoothstep(.025,.232,x)):-.035*min(x/.134,1.32);
	float tooth=abs(fract(groove.y+(dist+offset)/pitch+.5)-.5)*pitch;
	float rib=compact(tooth-(truck?.036:.023),pixel*1.33);
	if(truck)rib*=smoothstep(.001,.014,x);
	float root=pressure*(.28+.67*rib);
	float high=crust+.20*compact(abs(tooth-.047)-.006,pixel)*pressure;
	return vec4(root,high,pressure,skirt);
}

void fragment() {
	bool boot=groove.x<.5;
	float px=max(fwidth(footprint.x)*(boot?.127:.264),.0014);
	vec4 mask;
	if(broad) {
		// Beyond tread resolution only the compacted lane is visible.
		float edge=abs(footprint.x);
		float lane=1.-smoothstep(.28,.46,edge);
		float strength=boot?.26:1.;
		mask=vec4(lane*.58,0.,lane,lane*strength);
	} else {
		mask=boot?sole(footprint,px):wheels(footprint,px);
	}
	COLOR=vec4(mask.rgb*groove.a,mask.a);
}
