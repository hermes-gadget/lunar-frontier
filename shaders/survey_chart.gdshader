shader_type canvas_item;
render_mode unshaded;
uniform sampler2D height_field : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 map_right = vec2(1.0,0.0);
uniform vec2 extent;
uniform float interval;
uniform float grid;
uniform float slice_level;
uniform bool slice;
float height(vec2 p) {
	return texture(height_field,(p*0.25+vec2(2000.5))/4001.).r;
}
// Count isocontours in screen pixels so steep crater walls stay readable
// after zooming out. Retire the minor contours before they alias.
float contour(float h, float width) {
	float increment = max(0.0003,fwidth(h));
	float distance_px = abs(fract(h+0.5)-0.5)/increment;
	return (1.0-smoothstep(0.0,width,distance_px))*(1.0-smoothstep(0.18,0.42,increment));
}
void fragment() {
	vec2 delta=(UV-0.5)*extent;
	vec2 p=origin+delta.x*map_right+delta.y*vec2(-map_right.y,map_right.x);
	float y = height(p);
	float e = max(4.,extent.x*.001);
	vec2 grade = vec2(height(p-vec2(e,0.))-height(p+vec2(e,0.)),
			height(p-vec2(0.,e))-height(p+vec2(0.,e)))/(2.*e);
	vec3 n = normalize(vec3(grade*2.5,1.));
	float exposure = dot(n,normalize(vec3(-.56,-.74,.42)));
	float altitude = smoothstep(-310.,460.,y);
	vec3 basin = mix(vec3(.077,.14,.17),vec3(.19,.238,.24),altitude);
	vec3 rock = mix(vec3(.32,.433,.445),vec3(.47,.497,.455),altitude);
	vec3 ink = mix(basin,rock,clamp(.035+exposure*.88,0.,1.));
	ink *= 1.-.44*smoothstep(.12,.8,-exposure);
	ink += vec3(.084,.099,.092)*contour(y/interval,1.);
	ink += vec3(.077,.098,.086)*contour(y/(interval*5.),1.5);
	if (slice) {
		ink=mix(ink*.6,ink*vec3(.6,1.23,1.22),1.-smoothstep(-3.,3.,y-slice_level));
		ink+=vec3(.18,.28,.24)*contour(clamp((y-slice_level)/12.,-.45,.45),1.);
	}
	vec2 lines=abs(fract(p/grid+.5)-.5)*grid/max(fwidth(p),vec2(.0001));
	float ruled=1.-smoothstep(0.,1.,min(lines.x,lines.y));
	float crosses=1.-smoothstep(3.,4.,max(lines.x,lines.y));
	ink=mix(ink,vec3(.072,.126,.135),.33*ruled);
	ink+=vec3(.33)*crosses*ruled;
	if (max(abs(p.x),abs(p.y))>8000.) {
		float hatch=step(.5,fract((FRAGCOORD.x+FRAGCOORD.y)/13.));
		ink=vec3(.059,.082,.094)+.022*hatch;
	}
	COLOR=vec4(ink,1.);
}
