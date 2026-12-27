shader_type canvas_item;
render_mode unshaded;
uniform sampler2D height_field : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 extent;
uniform float interval;
uniform float slice_level;
uniform bool slice;
float height(vec2 p) {
	return texture(height_field,(p*0.25+vec2(2000.5))/4001.).r;
}
void fragment() {
	vec2 p = origin + (UV-0.5)*extent;
	float y = height(p);
	float e = max(4.,extent.x*.001);
	vec3 n = normalize(vec3(height(p-vec2(e,0.))-height(p+vec2(e,0.)),2.*e,height(p-vec2(0.,e))-height(p+vec2(0.,e))));
	float exposure = max(0.,dot(n,normalize(vec3(-.55,.31,-.69))));
	vec3 ink = mix(vec3(.042,.107,.142),vec3(.31,.48,.515),clamp(.21 + y/880. + exposure*.53,0.,1.));
	float h = y/interval;
	float ridge = abs(fract(h+.5)-.5);
	ink += vec3(.047,.108,.11)*(1.-smoothstep(0.,clamp(fwidth(h),.013,.3),ridge));
	vec2 grid = abs(fract(p/(interval*25.)+.5)-.5);
	ink+=vec3(.083)*max(0.,1.-min(grid.x,grid.y)/(extent.x/(interval*25.*990.)));
	if (slice) {ink = mix(ink*.48,vec3(.04,.23,.26),1.-smoothstep(-3.,3.,y-slice_level));}
	if (max(abs(p.x),abs(p.y))>8000.) {ink=vec3(.03,.055,.073);}
	COLOR=vec4(ink,1.);
}
