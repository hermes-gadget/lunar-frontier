shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/frontier_geo_relief.gdshaderinc"

// The artist stores geological contacts in UV.x. They follow the actual
// fracture faces even when the same intrusion is exposed at a different dip.
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D breccia : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ejecta : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/frontier_survey.gdshaderinc"
varying vec3 ws;
varying vec3 axis;
varying vec3 local;
varying vec4 seam;

void vertex() {
	ws=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	local=VERTEX;
	occultation=IN_SHADOW_PASS ? 0. : sun_blocked(ws,CAMERA_POSITION_WORLD);
	seam=INSTANCE_CUSTOM;
}

vec4 fault(vec3 p,vec3 w) {
	return texture(breccia,p.zy)*w.x+texture(breccia,p.xz)*w.y+texture(breccia,p.xy)*w.z;
}

void fragment() {
	vec3 n=normalize(axis);
	vec3 weight=n*n;
	weight*=weight;
	weight/=max(.001,dot(weight,vec3(1.)));
	vec4 split=fault(ws*.69,weight);
	vec4 scale=fault(ws*2.61+vec3(.13,.37,.41),weight);
	vec3 grit=texture(grain,vec2(ws.x+.46*ws.y,ws.z-.73*ws.y)*1.41).rgb;
	vec3 debris=texture(ejecta,vec2(ws.x-.34*ws.y,ws.z+.78*ws.y)*.74).rgb;
	float m=floor(UV.x*10.+.5);
	float ice=float(m==3. || m==4.);
	float crystal=float(m==5.);
	float fused=float(m==6.);
	float glass=float(m==7.);
	float ore=float(m==2.);
	float fine=float(m==1.);
	float crust=float(m==9.);
	float lithic=clamp(ice+crystal+fused+ore+glass,0.,1.);
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float dust=smoothstep(.37,.97,n.y)*smoothstep(.34,.72,debris.r+.34*(grit.r-.5));
	float height=smoothstep(-.048,.286,local.y+.072*(split.b-.5));
	float flecks=smoothstep(.565,.693,scale.b+.124*(grit.b-.5));
	float mineral_grain=clamp(.98+(grit.b-.5)*1.27+(split.b-.5)*1.79+(scale.b-.5)*1.28,.28,1.47);
	float ribs=dot(local,vec3(.57,3.72,-.43))+.49*(split.b-.48)+.16*(grit.b-.5);
	float band=(1.-smoothstep(.01,.079,abs(fract(ribs*5.)-.5)))*(1.-smoothstep(.02,.22,fwidth(ribs)));
	float cleavage=smoothstep(.091,.276,length(split.xy-.5)+length(scale.xy-.5)*.47);
	float grain_stain=smoothstep(.39,.624,split.b+.42*(scale.b-.5)+.24*(debris.g-.5));
	float weather=clamp(.82+.21*flecks+.33*grain_stain,0.,1.3);
	vec3 stone=COLOR.rgb;
	stone*=mix(vec3(1.),seam.rgb,ore);
	stone=mix(stone,vec3(.118,.113,.109),(.38*ore+.34*glass)*(1.-grain_stain));
	stone=mix(stone,vec3(.079,.093,.113),ice*(.34*(1.-grain_stain)+.17*dust));
	// A shared profile can wear down into the rock instead of cutting off
	// abruptly at every triangle. UV.y is symmetric about .5 for GLTF.
	float contact=abs(UV.y-.5)*2.222;
	float recession=smoothstep(.26,.73,contact+.44*(grain_stain-.5)+.21*(scale.b-.5));
	vec3 host=vec3(.103,.099,.093)*(.79+.51*grain_stain);
	stone=mix(stone,host,(ore+glass+.79*ice)*(1.-recession));
	float bank=float(m==0. || m==1. || m==8.);
	stone=mix(stone,seam.rgb*(.48+.44*grain_stain),bank*recession*.84);
	stone=mix(stone,stone*vec3(.69,.72,.80)+vec3(.065,.069,.071),.36*flecks);
	// Cold blue core, pale frost along the fissures and smoky prismatic glass.
	vec3 rind=vec3(.697,.818,.87);
	float polish=(ice*recession+.53*crystal)*(.16*band+.48*cleavage+.13*flecks+.4*edge);
	stone=mix(stone,rind,min(.66,polish));
	float stria=sin(327.*local.y+57.*local.x+16.*local.z);
	float facet=.61+.47*smoothstep(.17,.94,local.y)+.065*stria*(1.-smoothstep(.002,.018,fwidth(local.y)));
	stone*=mix(1.,facet,crystal);
	// Intersecting sheets of metal pass through the broken fusion crust.
	float weld=dot(local,vec3(.478,1.29,.342))+.48*(split.b-.5)+.20*(scale.b-.5);
	float trace=abs(fract(weld*2.14)-.5);
	float joint=crust*(1.-smoothstep(.059,.158,trace))*(.38+.62*grain_stain);
	stone=mix(stone,vec3(.863,.383,.086),joint);
	fused+=joint;
	stone*=mix(1.,weather,clamp(ore+ice+fused+glass,0.,1.));
	stone=mix(stone,vec3(.96,.748,.357),fused*min(.78,.63*flecks+.76*edge+.22*band));
	float overburden=dust*mix(.54,.245,lithic)+.23*fine;
	stone=mix(stone,vec3(.164,.159,.151),overburden);
	stone*=mix(mineral_grain,.61+.39*mineral_grain,crystal+.43*ice);
	stone*=mix(.49,1.,height)*mix(.52+.48*split.a,.93+.07*split.a,ice+crystal);
	ALBEDO=albedo_for_target(stone);
	ROUGHNESS=clamp(.857-.52*ice-.63*crystal-.52*fused-.47*glass-.31*ore
					+.13*overburden+.44*(scale.b-.5),.16,.97);
	METALLIC=.04+.27*fused+.18*ore;
	grain_specular=.19+.16*lithic+.09*crystal;
	SPECULAR=grain_specular;
	vec2 slopes=(split.rg-.5)*.78+(scale.rg-.5)*.60+(grit.rg-.5)*.24;
	vec3 bump=vec3(slopes.x,slopes.y,slopes.x-slopes.y);
	n=normalize(n+(bump-n*dot(n,bump))*(1.-.72*crystal-.46*ice));
	EMISSION=survey_rim(ws,NORMAL,VIEW);
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
}
