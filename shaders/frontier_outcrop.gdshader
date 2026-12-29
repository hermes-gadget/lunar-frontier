shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define LF_MINERAL_FACETS
#include "res://shaders/frontier_geo_relief.gdshaderinc"

// A cut through host breccia. The outcrop-scale fissures cross the weathered
// blocks. Grain and new fracture faces follow the local surface normal.
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ejecta : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/frontier_survey.gdshaderinc"
varying vec3 ws;
varying vec3 axis;
varying float cover;
varying float exposure;
varying vec4 ore;

void vertex() {
	ws=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=deposit_normal(mat3(MODEL_MATRIX),NORMAL);
	// The portal and loose material obey the same depth envelope as
	// their cut wall, even if the directional atlas is disabled.
	cover=IN_SHADOW_PASS ? 0. : smoothstep(.5,5.5,elevation(ws.xz)-ws.y);
	occultation=IN_SHADOW_PASS || cover>=1. ? cover : max(cover,sun_blocked(ws,CAMERA_POSITION_WORLD));
	sky_access=1.-cover;
	exposure=smoothstep(-.12,.37,VERTEX.y);
	ore=INSTANCE_CUSTOM;
}

void fragment() {
	vec3 n=normalize(axis);
	grain_support=mat3(VIEW_MATRIX)*n;
	vec3 blend=fracture_weights(n);
	vec3 planes;
	vec3 facets;
	vec4 field=texture(ejecta,vec2(ws.x+.34*ws.y,ws.z-.77*ws.y)*.216);
	vec2 chips=fracture(ws*.41+vec3(.28,.25,.41),blend,planes);
	vec2 grit=fracture(ws*1.93,blend,facets);
	vec3 sand=texture(grain,vec2(ws.x+ws.z*.24,ws.y+ws.z*.74)*1.83).rgb;
	// Variable-width broken vein, with a pale border and dark healed joints.
	float angle=ore.w*6.283;
	vec3 dip=vec3(.51*cos(angle),.82,.51*sin(angle));
	float layer=dot(ws,dip)*3.2+(field.r-.53)*.48+(chips.x-.51)*.6;
	float spacing=abs(fract(layer)-.5);
	float width=clamp(.068+(field.g-.39)*.38+.19*(chips.x-.47),.008,.225);
	float fade=1.-smoothstep(.04,.32,fwidth(layer));
	float cleavage=smoothstep(.22,.70,field.r+(chips.x-.52)*.88);
	float vein=(1.-smoothstep(.58*width,width+.014,spacing))*fade*cleavage;
	float seam=(1.-smoothstep(.013,.04,abs(spacing-width)))*fade*cleavage;
	float fresh=smoothstep(.33,.69,.60*field.r+.32*chips.x+.16*grit.x);
	float grains=smoothstep(.55,.69,grit.x+.28*(sand.r-.5));
	float mineral=clamp(ore.z+.76*(fresh-.52)+.54*vein+.22*grains,0.,1.);
	float pits=clamp(.9*chips.y+.1*grit.y,.27,1.);
	vec3 base=mix(vec3(.058,.057,.059),vec3(.21,.203,.192),chips.x);
	vec3 tint=COLOR.rgb*(.71+.46*grit.x+.47*vein);
	vec3 albedo=mix(base,tint,mineral);
	albedo=mix(albedo,mix(vec3(.42),tint,.65),.39*seam+.18*grains);
	float drape=smoothstep(.54,.94,n.y)*smoothstep(.3,.68,field.g+.11*sand.g);
	albedo=mix(albedo,vec3(.164,.157,.151),drape*.51);
	float fissures=clamp(.97+(chips.x-.523)*1.51+(grit.x-.523)*1.02+(sand.b-.524)*.84,.42,1.51);
	// Fine dust clings to the buried edge. Bright flecks expose fresh chips
	// when the surrounding ridge cuts off direct sunlight.
	float apron=(1.-exposure)*smoothstep(.29,.73,field.r+.14*grit.x);
	albedo=mix(albedo,vec3(.157,.151,.143),.43*apron);
	albedo+=grains*mineral*.048;
	ALBEDO=albedo_for_target(albedo*fissures*mix(.52,1.,pits)*mix(.48,1.06,exposure));
	AO=mix(.28,1.,pits)*mix(.57,1.,exposure)*(1.-.18*cover);
	return_access=AO;
	ROUGHNESS=clamp(mix(.94,ore.y,mineral)+(grit.x-.523)*.48+drape*.18-.14*vein,.23,1.);
	METALLIC=clamp(ore.x*mineral*(.59+grains*.44+vein*.38)*(1.-drape*.42),0.,.83);
	grain_specular=.23+.26*mineral;
	SPECULAR=grain_specular;
	vec2 g=sand.rg-.498;
	vec3 detail=planes*.73+facets*.46+vec3(g,.24*g.x+.74*g.y)*.18;
	vec3 normal=normalize(n+tangent_slope(detail,n)*mix(.94,.53,1.-ore.y));
	EMISSION=survey_rim(ws,NORMAL,VIEW);
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
}
