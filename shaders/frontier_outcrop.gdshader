shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/frontier_geo_relief.gdshaderinc"

// A cut through host breccia. The outcrop-scale fissures cross the weathered
// blocks. Grain and new fracture faces follow the local surface normal.
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D breccia : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ejecta : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/frontier_survey.gdshaderinc"
varying vec3 ws;
varying vec3 axis;
varying float exposure;
varying vec4 ore;

void vertex() {
	ws=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	occultation=IN_SHADOW_PASS ? 0. : sun_blocked(ws,CAMERA_POSITION_WORLD);
	exposure=smoothstep(-.12,.37,VERTEX.y);
	ore=INSTANCE_CUSTOM;
}

vec4 rock(vec3 p, vec3 blend) {
	return texture(breccia,p.zy)*blend.x + texture(breccia,p.xz)*blend.y + texture(breccia,p.xy)*blend.z;
}

void fragment() {
	vec3 n=normalize(axis);
	vec3 blend=n*n;
	blend*=blend;
	blend/=max(.001,blend.x+blend.y+blend.z);
	vec4 field=texture(ejecta,vec2(ws.x+.34*ws.y,ws.z-.77*ws.y)*.216);
	vec4 chips=rock(ws*.51+vec3(.28,.25,.41),blend);
	vec4 grit=rock(ws*1.93,blend);
	vec3 sand=texture(grain,vec2(ws.x+ws.z*.24,ws.y+ws.z*.74)*1.83).rgb;
	// Variable-width broken vein, with a pale border and dark healed joints.
	float angle=ore.w*6.283;
	vec3 dip=vec3(.51*cos(angle),.82,.51*sin(angle));
	float layer=dot(ws,dip)*3.2+(field.r-.53)*.48+(chips.b-.51)*.6;
	float spacing=abs(fract(layer)-.5);
	float width=clamp(.068+(field.g-.39)*.38+.19*(chips.b-.47),.008,.225);
	float fade=1.-smoothstep(.04,.32,fwidth(layer));
	float vein=(1.-smoothstep(.58*width,width+.014,spacing))*fade;
	float seam=(1.-smoothstep(.013,.04,abs(spacing-width)))*fade;
	float fresh=smoothstep(.33,.69,.60*field.r+.32*chips.b+.16*grit.b);
	float grains=smoothstep(.55,.69,grit.b+.28*(sand.r-.5));
	float mineral=clamp(ore.z+.76*(fresh-.52)+.54*vein+.22*grains,0.,1.);
	float pits=clamp(.9*chips.a+.1*grit.a,.27,1.);
	vec3 base=mix(vec3(.058,.057,.059),vec3(.21,.203,.192),chips.b);
	vec3 tint=COLOR.rgb*(.75+.42*grit.b+.27*vein);
	vec3 albedo=mix(base,tint,mineral);
	albedo=mix(albedo,mix(vec3(.35),tint,.65),.24*seam+.15*grains);
	float drape=smoothstep(.54,.94,n.y)*smoothstep(.3,.68,field.g+.11*sand.g);
	albedo=mix(albedo,vec3(.164,.157,.151),drape*.51);
	float fissures=clamp(.86+(chips.b-.5)*1.8+(grit.b-.5)*1.27+(sand.b-.5)*1.15,.27,1.63);
	// Fine dust clings to the buried edge. Bright flecks expose fresh chips
	// when the surrounding ridge cuts off direct sunlight.
	float apron=(1.-exposure)*smoothstep(.29,.73,field.r+.14*grit.b);
	albedo=mix(albedo,vec3(.157,.151,.143),.43*apron);
	albedo+=grains*mineral*.048;
	ALBEDO=albedo_for_target(albedo*fissures*pits*mix(.48,1.06,exposure));
	ROUGHNESS=clamp(mix(.94,ore.y,mineral)+(grit.b-.5)*.38+drape*.12,.21,1.);
	METALLIC=clamp(ore.x*mineral*(.56+grains*.44),0.,.83);
	grain_specular=.23+.26*mineral;
	SPECULAR=grain_specular;
	vec2 relief_xy=(chips.xy-.5)*.64+(grit.xy-.5)*.55+(sand.xy-.5)*.24;
	vec3 detail=vec3(relief_xy.x,relief_xy.y,relief_xy.x-relief_xy.y);
	vec3 normal=normalize(n+(detail-n*dot(n,detail))*mix(.94,.53,1.-ore.y));
	EMISSION=survey_rim(ws,NORMAL,VIEW);
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
}
