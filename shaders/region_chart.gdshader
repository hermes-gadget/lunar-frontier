shader_type canvas_item;
render_mode unshaded;
// Read the same half-metre-accurate relief used by the vehicle and grid.
// Map north is local −Z. A contour interval is expressed in world metres.
uniform sampler2D elevation : filter_linear, repeat_disable;
uniform vec2 center_xz = vec2(0.0);
// Field atlas remains north-up. The Kestrel plot uses chassis right.
uniform vec2 map_right = vec2(1., 0.);
uniform vec2 extent = vec2(6200.,4000.);
uniform float metres_per_pixel = 5.0;
uniform float interval = 20.0;
uniform vec3 sunlight = vec3(-0.6,0.25,-0.75);
uniform int overlay = 0;

float height_at(vec2 p){
	return texture(elevation,(p+vec2(3072.5))/6145.).r;
}
float isoline(float h,float metres){
	float v=(h-0.01)/metres;
	float d=abs(fract(v+0.5)-0.5);
	float px=clamp(fwidth(v),.0005,.42);
	return (1.-smoothstep(px*.12,px*.92,d))*(1.-smoothstep(.19,.48,px));
}
float grid_line(vec2 p,float division,float px){
	vec2 range=abs(fract(p/division+.5)-.5)*division;
	return 1.-smoothstep(.02,px*1.16,min(range.x,range.y));
}
void fragment(){
	vec2 local_offset=(UV-.5)*extent;
	vec2 where=center_xz+local_offset.x*map_right+local_offset.y*vec2(-map_right.y,map_right.x);
	float edge=max(abs(where.x),abs(where.y));
	float s=max(metres_per_pixel*.76,1.0);
	float h=height_at(where);
	float dx=height_at(where+vec2(s,0.))-height_at(where-vec2(s,0.));
	float dz=height_at(where+vec2(0.,s))-height_at(where-vec2(0.,s));
	vec3 normal=normalize(vec3(-dx,2.*s,-dz));
	float illumination=dot(normal,normalize(vec3(-.78,.3,-.6)));
	float ramp=smoothstep(-70.,155.,h);
	float face=dot(normal,sunlight);
	vec3 blue=vec3(.055,.119,.155);
	vec3 rock=vec3(.25,.36,.39);
	vec3 albedo=mix(blue,rock,ramp)*(.54+illumination*1.7)+vec3(.012,.028,.047);
	float slope=1.-normal.y;
	if (overlay==1){
		vec3 rust=vec3(.72,.25,.10);
		float limit=smoothstep(.017,.039,slope);
		albedo=mix(albedo,mix(albedo+.025,rust,limit),.56);
	} else if(overlay==2){
		float direct=smoothstep(.01,.27,face);
		float ray_height=length(sunlight.xz);
		vec2 ray=sunlight.xz/max(.001,ray_height);
		float gradient=sunlight.y/max(.001,ray_height);
		float offset=max(2.,s);
		for(int i=0;i<18;i++){
			float rise=height_at(where+ray*offset)-h;
			float coverage=smoothstep(-.002,.003,rise/offset-gradient);
			direct*=1.-coverage;
			offset*=1.395;
		}
		albedo=mix(albedo*.74,vec3(.85,.55,.235),.65*direct);
	}
	float iso=isoline(h,interval);
	float major=isoline(h,interval*5.);
	albedo=mix(albedo,vec3(.56,.73,.74),.154*iso+.14*major);
	float division=metres_per_pixel>2.3?500.:(metres_per_pixel>.65?200.:(metres_per_pixel>.18?50.:10.));
	float grid=grid_line(where,division,metres_per_pixel);
	albedo=mix(albedo,vec3(.45,.64,.67),grid*.26);
	float border=1.-smoothstep(0.,2.2*metres_per_pixel,abs(edge-3000.));
	if(edge>3000.) {
		float hatch=step(.91,fract((where.x-where.y)/(17.*metres_per_pixel)));
		albedo=vec3(.036,.074,.095)+.017*hatch;
	}
	albedo=mix(albedo,vec3(.88,.60,.35),border*.6);
	COLOR=vec4(max(albedo,vec3(.028,.058,.074)),1.);
}
