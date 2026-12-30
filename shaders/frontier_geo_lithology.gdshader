shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define LF_MINERAL_FACETS
#include "res://shaders/frontier_geo_relief.gdshaderinc"

// The artist stores geological contacts in UV.x. They follow the actual
// fracture faces even when the same intrusion is exposed at a different dip.
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ejecta : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://shaders/frontier_survey.gdshaderinc"
varying vec3 ws;
varying vec3 axis;
varying float cover;
varying vec3 local;
varying vec4 seam;

void vertex() {
	ws=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=deposit_normal(mat3(MODEL_MATRIX),NORMAL);
	local=VERTEX;
	// The portal and loose material obey the same depth envelope as
	// their cut wall, even if the directional atlas is disabled.
	cover=IN_SHADOW_PASS ? 0. : smoothstep(.5,5.5,elevation(ws.xz)-ws.y);
	occultation=IN_SHADOW_PASS || cover>=1. ? cover : max(cover,sun_blocked(ws,CAMERA_POSITION_WORLD));
	sky_access=1.-cover;
	seam=INSTANCE_CUSTOM;
}

void fragment() {
	vec3 n=normalize(axis);
	grain_support=mat3(VIEW_MATRIX)*n;
	vec3 weight=fracture_weights(n);
	vec3 planes;
	vec3 facets;
	vec2 split=fracture(ws*.46,weight,planes);
	vec2 scale=fracture(ws*2.61+vec3(.13,.37,.41),weight,facets);
	vec3 grit=texture(grain,vec2(ws.x+.46*ws.y,ws.z-.73*ws.y)*1.41).rgb;
	vec3 debris=texture(ejecta,vec2(ws.x-.34*ws.y,ws.z+.78*ws.y)*.74).rgb;
	float m=floor(UV.x*10.+.5);
	// Prism tips share the frost phase with the ice shelves. Only
	// Resonance has this much blue over red in the survey tint.
	float cap=float(m==4. && seam.b-seam.r>.65);
	float ice=float(m==3. || m==4.)-cap;
	float crystal=float(m==5.)+cap;
	float fused=float(m==6.);
	float glass=float(m==7.);
	float ore=float(m==2.);
	float fine=float(m==1.);
	float crust=float(m==9.);
	float lithic=clamp(ice+crystal+fused+ore+glass,0.,1.);
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float dust=smoothstep(.37,.97,n.y)*smoothstep(.34,.72,debris.r+.34*(grit.r-.5));
	float height=smoothstep(-.048,.286,local.y+.072*(split.x-.5));
	float flecks=smoothstep(.565,.693,scale.x+.124*(grit.b-.5));
	float mineral_grain=clamp(.99+(grit.b-.524)*.89+(split.x-.523)*1.47+(scale.x-.523)*1.05,.42,1.43);
	float ribs=dot(local,vec3(.57,3.72,-.43))+.49*(split.x-.48)+.16*(grit.b-.5);
	float band=(1.-smoothstep(.01,.079,abs(fract(ribs*5.)-.5)))*(1.-smoothstep(.02,.22,fwidth(ribs)));
	float cleavage=smoothstep(.091,.276,length(planes)+length(facets)*.47);
	float grain_stain=smoothstep(.39,.624,split.x+.42*(scale.x-.5)+.24*(debris.g-.5));
	float weather=clamp(.88+.14*flecks+.23*grain_stain,0.,1.24);
	// Match the baked frost pigment to quartz, preserving vertex shade.
	vec3 stone=COLOR.rgb*mix(vec3(1.),vec3(.077,.672,.754),cap);
	stone*=mix(vec3(1.),seam.rgb,ore);
	stone=mix(stone,vec3(.118,.113,.109),(.38*ore+.34*glass)*(1.-grain_stain));
	stone=mix(stone,vec3(.079,.093,.113),ice*(.34*(1.-grain_stain)+.17*dust));
	// A shared profile can wear down into the rock instead of cutting off
	// abruptly at every triangle. UV.y is symmetric about .5 for GLTF.
	float contact=abs(UV.y-.5)*2.222;
	// Expose pockets of matrix where a broken contact crosses a hollow.
	float fracture_bias=.78*(debris.r-.52)+.70*(split.y-.93)+.33*(grain_stain-.79);
	float recession=smoothstep(.26,.73,contact+.44*(grain_stain-.5)+.21*(scale.x-.5)+ore*fracture_bias);
	vec3 host=vec3(.103,.099,.093)*(.79+.51*grain_stain);
	stone=mix(stone,host,(ore+glass+.79*ice)*(1.-recession));
	ore*=recession;
	float bank=float(m==0. || m==1. || m==8.);
	stone=mix(stone,seam.rgb*(.48+.44*grain_stain),bank*recession*.84);
	stone=mix(stone,stone*vec3(.69,.72,.80)+vec3(.065,.069,.071),.36*flecks);
	// Cold blue core, pale frost along the fissures and smoky prismatic glass.
	vec3 rind=vec3(.55,.747,.85);
	float polish=(ice*recession+.34*crystal)*(.17*band+.26*cleavage+.083*flecks+.43*edge);
	stone=mix(stone,rind,min(.54,polish));
	stone*=mix(vec3(1.),vec3(.51,.67,.85),float(m==4.)-cap);
	// A sloping inclusion inside the twinned prisms. Keep its millimetre
	// cleavage line attached to the specimen and filter it at distance.
	float sheet=dot(local,vec3(.61,.70,-.37))-.42+.09*(split.x-.52)+.017*(scale.x-.52);
	float footprint=max(.003,fwidth(sheet));
	float glint=(1.-smoothstep(.002,.006+footprint,abs(sheet)))*(.003/footprint);
	if (crystal>0.) {
		float clear=smoothstep(.16,1.14,local.y)+.22*edge;
		vec3 core=mix(vec3(.23,.26,.47),vec3(.73,.82,.97),min(1.,clear));
		float haze=smoothstep(-.115,.0,sheet)*(1.-smoothstep(.0,.029,sheet));
		stone*=core*(1.-.49*haze);
		// Leave clear blue windows between frost patches on broken tips.
		float frost=cap*smoothstep(.55,.94,debris.r+.24*grain_stain+.17*n.y);
		stone=mix(stone,rind,.36*frost);
		stone=mix(stone,rind,glint*(.18+.31*grain_stain+.21*edge));
	}
	// Intersecting sheets of metal pass through the broken fusion crust.
	float weld=dot(local,vec3(.478,1.29,.342))+.48*(split.x-.5)+.20*(scale.x-.5);
	float trace=abs(fract(weld*2.14)-.5);
	float vein=(1.-smoothstep(.059,.158,trace))*(.38+.62*grain_stain);
	vein*=1.-smoothstep(.04,.21,fwidth(weld));
	// The same fault exposes a fresh vein in the ore. Darken the
	// fractured faces between grains without tinting the surrounding rock.
	stone*=1.+ore*(.38*vein-.13*(1.-grain_stain)-.38*(1.-split.y)-.23*(1.-scale.y));
	float joint=crust*vein;
	stone=mix(stone,vec3(.863,.383,.086),joint);
	fused+=joint;
	stone*=mix(1.,weather,clamp(ore+ice+fused+glass,0.,1.));
	stone=mix(stone,vec3(.96,.748,.357),fused*min(.78,.63*flecks+.76*edge+.22*band));
	float overburden=dust*mix(.54,.245,lithic)+.23*fine;
	stone=mix(stone,vec3(.164,.159,.151),overburden);
	stone*=mix(mineral_grain,.61+.39*mineral_grain,crystal+.43*ice);
	// The buried basalt already carries vertex occlusion. In a gallery
	// keep some pale fines at its foot instead of double-darkening it.
	float foot=cover*bank*(1.-height);
	stone*=mix(.54,1.,height)*mix(.68+.32*split.y,.93+.07*split.y,ice+crystal);
	stone=mix(stone,host,foot*(.24+.16*grain_stain));
	ALBEDO=albedo_for_target(stone);
	AO=mix(.62,1.,height)*mix(.68,1.,split.y*scale.y)*(1.-.18*cover);
	return_access=AO;
	// Narrow specular flashes survive only on exposed crystal facets and
	// metallic flecks. Packed powder dulls them without obscuring the ore.
	float metal_face=(grain_stain+.46*ore*vein)*(1.-overburden);
	ROUGHNESS=clamp(.857-.50*ice-.61*crystal-.43*fused-.47*glass-.27*ore
					+.21*overburden+.43*(scale.x-.523)-.15*(fused+ore)*metal_face+.13*crystal*glint,.22,.97);
	METALLIC=(.35*fused+.21*ore)*(.75+.69*metal_face);
	grain_specular=.19+.16*lithic+.16*crystal;
	SPECULAR=grain_specular;
	vec2 g=grit.rg-.498;
	vec3 bump=planes*.72+facets*.42+vec3(g.x,.46*g.x-.73*g.y,g.y)*.17;
	n=normalize(n+tangent_slope(bump,n)*(1.-.72*crystal-.46*ice));
	EMISSION=survey_rim(ws,NORMAL,VIEW);
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
}
