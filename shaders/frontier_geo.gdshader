shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/frontier_geo_relief.gdshaderinc"
#include "res://shaders/afterlight.gdshaderinc"
uniform vec4 cavern_seams[24];
uniform int cavern_count = 0;
varying float strain;
uniform bool traffic = false;
uniform float contact_y = 0.;
uniform sampler2D sole_map : filter_linear, repeat_disable;
uniform sampler2D lane_map : filter_linear, repeat_disable;
uniform vec4 sole_rect;
uniform vec4 lane_rect;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D deposit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int surface_detail = 2;
uniform float micro = 1.0;
uniform float terrain_bias = .0014;
uniform float albedo_level = 0.205;
varying vec4 province;
#include "res://shaders/frontier_scour.gdshaderinc"
varying vec3 ground_pos;
varying vec3 true_normal;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	// Survey relief and explicit cut surfaces share one shader. The latter
	// already carry real 3-D normals, including the undersides of ceilings.
	if (UV2.x < .5) {
		float h = elevation(at.xz);
		VERTEX.y += h;
		at.y += h;
	}
	true_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if (IN_SHADOW_PASS && (UV2.x < .5 || UV2.x > 1.5)) {
		float shift = PROJECTION_MATRIX[3][3] > .5 ? terrain_bias : .0014;
		VERTEX.y -= clamp(shift / max(abs(PROJECTION_MATRIX[0][0]),.001),.015,.78);
	}
	ground_pos = at;
	province = lunar_provinces(at.xz);
	ground_use = vec2(0.);
	if (!IN_SHADOW_PASS && surface_detail>=2 && soil_count>0) {
		float reach = 1.-smoothstep(15.,24.,distance(at,CAMERA_POSITION_WORLD));
		if (reach>0.) ground_use = soil_occupancy(at,UV2.y)*reach;
	}
	strain = 0.;
	if (!IN_SHADOW_PASS && UV2.x>.5 && UV2.y>.1 && cavern_count>0) {
		for (int i=0; i<cavern_count; i++) {
			vec4 seam = cavern_seams[i];
			vec3 d = (at-seam.xyz)*vec3(.26,.40,.26);
			strain = max(strain,seam.w*(1.-dot(d,d)));
		}
		strain *= smoothstep(.1,.35,UV2.y)*(1.-smoothstep(46.,68.,distance(at,CAMERA_POSITION_WORLD)));
	}
	sky_access = 1.-smoothstep(.035,.50,UV2.y);
	occultation = UV2.x > .5 ? smoothstep(.05,.55,UV2.y) : 0.;
	if (!IN_SHADOW_PASS && occultation<1.) {
		occultation = max(occultation,sun_blocked(at,CAMERA_POSITION_WORLD));
	}
}

float compressed(vec2 uv) {
	vec2 d = textureLod(sole_map,uv,0.).rg;
	// Compressed treads and a shallower displaced ridge, in metres.
	return dot(d,vec2(-.009,.0035));
}

// The same XZ can cover the bench, an excavated roof and several galleries.
// Reject any receiver outside the actual support band of this impression.
vec3 contact_ink(vec4 ink,float tolerance) {
	float height = contact_y+(ink.b/max(.0001,ink.a)-.5)*40.;
	float match_y = 1.-smoothstep(.22+tolerance,.46+tolerance,abs(height-ground_pos.y));
	return vec3(ink.rg,min(ink.r*2.9,1.))*match_y;
}

vec3 impression(vec2 xz,inout vec3 n,float dist) {
	vec2 wide = (xz-lane_rect.xy)*lane_rect.z;
	float outer = 1.-smoothstep(.365,.488,max(abs(wide.x),abs(wide.y)));
	if (outer <= 0.) return vec3(0.);
	float tolerance = clamp(1.-n.y,0.,.22);
	vec3 trail = contact_ink(textureLod(lane_map,wide+.5,0.),tolerance)*outer;
	vec2 local = (xz-sole_rect.xy)*sole_rect.z;
	float detail = 1.-smoothstep(.266,.49,max(abs(local.x),abs(local.y)));
	if (detail <= 0.) return trail;
	vec2 uv = local+.5;
	vec3 mark = contact_ink(textureLod(sole_map,uv,0.),tolerance);
	if (mark.b+mark.g+mark.r > .002) {
		vec2 dx = vec2(sole_rect.w,0.);
		vec2 slope = vec2(compressed(uv-dx)-compressed(uv+dx),compressed(uv-dx.yx)-compressed(uv+dx.yx));
		n.xz += clamp(slope*(.5*sole_rect.z/sole_rect.w),vec2(-.41),vec2(.41))*detail*(1.-smoothstep(6.,24.,dist));
	}
	return mix(trail,mark,detail);
}

// Three neighbours in a triangular lattice. They use the same world
// derivatives so the UV offsets cannot create mip seams between cells.
vec2 boulder_phase(vec2 id) {
	vec3 k=fract(vec3(id.x,id.y,id.x+id.y)*vec3(.14927,.08631,.13337));
	k+=dot(k,k.zyx+23.51);
	return fract((k.xx+k.yz)*k.zy);
}

vec4 weathered(vec2 uv,vec2 du,vec2 dv) {
	if (surface_detail < 2) return textureGrad(breccia,uv,du,dv);
	vec2 p = vec2(uv.x-.577350269*uv.y,1.15470054*uv.y)*1.39;
	vec2 f = fract(p);
	vec2 cell = floor(p);
	float twist = 1.;
	if (f.x+f.y>1.) {
		cell += 1.;
		twist = -1.;
		f = 1.-f;
	}
	vec3 w = vec3(1.-f.x-f.y,f);
	w = w*w*w;
	w /= dot(w,vec3(1.));
	vec2 axis=vec2(twist,0.);
	vec4 a=textureGrad(breccia,uv+boulder_phase(cell),du,dv);
	vec4 b=textureGrad(breccia,uv+boulder_phase(cell+axis),du,dv);
	vec4 c=textureGrad(breccia,uv+boulder_phase(cell+axis.yx),du,dv);
	return w.x*a + w.y*b + w.z*c;
}

// Broken scarps, fresh cuts and gallery roofs. A downward-facing roof
// needs the third projection: vertical projections alone stretch to lines.
// Derivatives are taken before divergent lookups and lattice translations.
vec4 scarp(vec3 p, vec3 base, vec3 mantle, vec3 clay, inout vec3 n,
			float range_m, out float cavity) {
	float grade = 1.-base.y*base.y;
	float talus = (mantle.r-.52)*.28 + (clay.g-.41)*.24 + (clay.b-.45)*.14;
	float broken = grade + talus*smoothstep(.012,.12,grade);
	float roof = 1.-smoothstep(-.77,-.15,base.y);
	float coverage = max(roof,smoothstep(.055,.49,broken));
	vec3 q = p + (clay-.5)*.036 + (mantle.bgr-.5)*.32;
	vec3 dx = dFdx(q);
	vec3 dy = dFdy(q);
	cavity = 1.;
	if (coverage < .001) return vec4(0.);
	vec3 w = fracture_weights(base);
	// On shallow slopes the side projection collapses across the fall
	// line. Use the top of the slab there as well as under a roof.
	w.y *= max(roof,smoothstep(.23,.75,base.y));
	w /= max(.0001,w.x+w.y+w.z);
	w = smoothstep(vec3(.018),vec3(.982),w);
	w /= max(.0001,w.x+w.y+w.z);

	// Real centimetre chips on the 10 m layer over 40 m fractured slabs.
	vec3 wide_uv = q*.025 + vec3(.32,.61,.57);
	vec4 sx = w.x>0. ? weathered(wide_uv.zy,dx.zy*.025,dy.zy*.025) : vec4(.5);
	vec4 sy = w.y>0. ? weathered(wide_uv.xz,dx.xz*.025,dy.xz*.025) : vec4(.5);
	vec4 sz = w.z>0. ? weathered(wide_uv.xy,dx.xy*.025,dy.xy*.025) : vec4(.5);
	vec4 fx = w.x>0. ? weathered(q.zy*.1,dx.zy*.1,dy.zy*.1) : vec4(.5);
	vec4 fy = w.y>0. ? weathered(q.xz*.1,dx.xz*.1,dy.xz*.1) : vec4(.5);
	vec4 fz = w.z>0. ? weathered(q.xy*.1,dx.xy*.1,dy.xy*.1) : vec4(.5);
	vec2 wide = sx.ba*w.x + sy.ba*w.y + sz.ba*w.z;
	vec2 face = fx.ba*w.x + fy.ba*w.y + fz.ba*w.z;
	float drape = smoothstep(.38,.59,clay.g*.62+wide.x*.26+face.x*.12);
	drape *= smoothstep(.0,.85,base.y)*.86;
	vec3 facets = projected_slopes(fx.rg-.5,fy.rg-.5,fz.rg-.5,w)*1.06
				+ projected_slopes(sx.rg-.5,sy.rg-.5,sz.rg-.5,w)*.63;
	n += tangent_slope(facets,base)*coverage*(1.-drape*.54)*mix(1.,.46,smoothstep(28.,260.,range_m));
	cavity = wide.y*mix(face.y,1.,drape*.76);
	float reflectance = max(.31,1.+(face.x-.523)*1.36+(wide.x-.523)*1.39);
	reflectance *= mix(.37,1.,cavity);
	vec3 rock = mix(vec3(.29,.30,.33),vec3(.80,.78,.74),smoothstep(.21,.76,mantle.r*.75+wide.x*.25));
	return vec4(rock*reflectance,coverage);
}

// Secondary impacts between the grains in the 4.8 m texture and
// the metre survey samples. Shape the normal and the visible sky.
// Resolve one parallax step from the actual analytic profile (the packed
// grain texture carries slopes and reflectance, not metric height).
vec4 hollow(vec2 p, float span, float footprint, float chips, vec2 lean, out vec2 shift) {
	shift = vec2(0.);
	vec2 cell = floor(p);
	vec3 h = fract(cell.xyx*vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx+31.73);
	h = fract((h.xxy+h.yzz)*h.zyx);
	float radius = .046+.141*h.z*h.z;
	vec2 at = (fract(p)-.5-(h.xy-.5)*.384)/radius;
	if (dot(at,at)>2.25) return vec4(0.);
	// Old impacts collect fines and lose part of their lip. Orient
	// the eccentric basin in its own cell and transform the normal
	// and the optical depth offset through the same pair of axes.
	vec3 wear = fract(h.yzx*vec3(37.21,19.68,61.33));
	vec2 az = wear.xy-.5;
	az = dot(az,az)>.001 ? normalize(az) : vec2(1.,0.);
	float stretch = 1.+.44*h.x;
	mat2 ellipse = mat2(vec2(az.x,-az.y*stretch),vec2(az.y,az.x*stretch));
	at = ellipse*at;
	float r2 = dot(at,at);
	if (r2>2.25) return vec4(0.);
	float strength = (.4+.6*fract(43.17*h.z))*smoothstep(.03,.42,wear.z);
	strength *= 1.-smoothstep(.075,.61,footprint/(radius*span));
	float scuff = smoothstep(.13,.91,.31+.54*wear.z+.53*at.y+.32*at.x+.24*chips);
	float r = sqrt(max(.002,r2))*(.97+.086*chips);
	float core = max(0.,1.-r*r);
	float lip = clamp((r-.96)*2.6,-1.,1.);
	float crest = 1.-lip*lip;
	if (dot(lean,lean)>.000001) {
		float metres = radius*span*strength*(.029*crest*crest*scuff - .132*core*core);
		shift = lean*clamp(metres,-.009,.005);
		at += ellipse*shift/(radius*span);
		r = sqrt(max(.002,dot(at,at)))*(.97+.086*chips);
		core = max(0.,1.-r*r);
		lip = clamp((r-.96)*2.6,-1.,1.);
		crest = 1.-lip*lip;
	}
	vec2 slope = (transpose(ellipse)*at)*(.303*lip*crest*scuff/r-.53*core);
	return vec4(slope,.114*crest*crest*scuff-.144*core,.31*core*core)*strength;
}

void fragment() {
	vec2 xz = ground_pos.xz;
	float range_m = length(CAMERA_POSITION_WORLD-ground_pos);
	vec3 dx = dFdx(ground_pos);
	vec3 dy = dFdy(ground_pos);
	float pixel = sqrt(max(dot(dx,dx),dot(dy,dy)));
	// Analytic relief stays continuous across grid changes. Use the same
	// normals on the uncut half-metre apron of a neighbouring excavation.
	float cut = clamp(1.-abs(UV2.x-1.),0.,1.);
	vec3 base = normalize(true_normal);
	float rim = 0.;
	if (cut < 1.) {
		float step_m = clamp(range_m*.00134,.69,6.);
		vec2 off = vec2(step_m,0.);
		vec4 h = vec4(elevation(xz-off.xy),elevation(xz+off.xy),
			elevation(xz-off.yx),elevation(xz+off.yx));
		vec3 survey = normalize(vec3(h.x-h.y,2.*step_m,h.z-h.w));
		base = normalize(mix(survey,true_normal,cut));
		// Use the actual heights to avoid triangle-shaped variations
		// from the distant meshes' chord error.
		if (surface_detail >= 1) {
			float curve = (elevation(xz)-dot(h,vec4(.25)))/step_m;
			rim = clamp(curve*8.,-.58,.58)*(1.-cut);
		}
	}
	float grade = 1.-smoothstep(.88,.999,base.y);
	float depth = UV2.y;
	float flank = smoothstep(.014,.23,grade);

	// Ejecta sheets, level plains and smaller plucked patches share world
	// coordinates. The field moves neither with the camera nor with LOD.
	mat2 turn = mat2(vec2(.819152,.573576),vec2(-.573576,.819152));
	vec3 mantle = texture(deposit,xz/372.).rgb;
	vec3 clay = texture(deposit,turn*xz/51.7+mantle.rg*.18).rgb;
	float wash = smoothstep(.27,.68,.54*clay.r+.46*mantle.g);
	float plucked = smoothstep(.30,.71,mantle.b*.55+clay.g*.45+.12*flank+.15*rim);
	float exposed = cut*max(depth,1.-max(base.y,0.));
	vec3 n = base;
	float cavity;
	vec4 cliff = scarp(ground_pos,base,mantle,clay,n,range_m,cavity);

	// The first two pitches are present even on Low. Rotated gradients
	// go back through the inverse rotation before they perturb a normal.
	// Integrate over the footprint of the warped bed. A horizontal
	// texel can cover many grains at the far edge of a crater lip.
	grain_support = mat3(VIEW_MATRIX)*base;
	float grazing = 1.-smoothstep(.15,.71,dot(grain_support,VIEW));
	vec2 bed = xz + (mantle.rg-.5)*.79;
	vec2 du = dFdx(bed)*(1.+.56*grazing);
	vec2 dv = dFdy(bed)*(1.+.56*grazing);
	vec3 chips = textureGrad(grain,turn*bed/14.3,turn*du/14.3,turn*dv/14.3).rgb;
	vec3 track = vec3(0.);
	if (traffic && base.y>.54) {
		track = impression(xz,n,range_m);
		// The pressure map is independent of the substrate. Crushed
		// porous dust darkens more than exposed chips under the same load.
		float fill = smoothstep(.35,.68,chips.b+.38*(clay.r-.52));
		track.r *= mix(1.065,.73,fill);
		track.g *= mix(.81,1.2,fill);
	}
	vec2 scar = vec2(0.);
	if (bell_wash.w>0. && cut<1. && base.y>.72 && range_m<77.) {
		float mask = (1.-cut)*(1.-smoothstep(52.,77.,range_m));
		scar = jet_scour(ground_pos,chips.rb-.5,pixel,mask,n);
	}
	float apron = ground_use.x*smoothstep(.76,.95,base.y)*(.66+.34*chips.b);
	float packed_bed = max(apron,scar.r);
	vec4 impact = vec4(0.);
	vec2 sample_bed = bed;
	if (cut<1. && pixel<.55 && base.y>.7) {
		float coverage = smoothstep(.7,.96,base.y)*(1.-cut)*(1.-track.b)*(1.-cliff.a)*(1.-packed_bed);
		vec2 lean = vec2(0.);
		if (surface_detail>=2 && pixel<.016 && range_m<6.5 && coverage>.001) {
			vec3 eye = (CAMERA_POSITION_WORLD-ground_pos)/max(range_m,.01);
			float cosine = dot(eye,base);
			float strength = smoothstep(.14,.36,cosine)*(1.-smoothstep(.005,.016,pixel));
			strength *= (1.-smoothstep(2.8,6.5,range_m))*coverage*clamp(micro,0.,1.);
			lean = (eye-cosine*base).xz * strength/max(.64,cosine);
		}
		vec2 large_shift;
		impact = hollow(turn*bed/2.71,2.71,pixel,clay.r+.37*(chips.b-.524),turn*lean,large_shift);
		impact.xy = transpose(turn)*impact.xy;
		sample_bed += transpose(turn)*large_shift;
		if (surface_detail>=2) {
			vec2 small_shift;
			impact += hollow(sample_bed/1.05,1.05,pixel,chips.b,lean,small_shift);
			sample_bed += small_shift;
		}
		impact *= coverage;
	}
	vec3 fines = textureGrad(grain,sample_bed/4.8,du/4.8,dv/4.8).rgb;
	vec2 micro_n = fines.rg-.498;
	float dust = fines.b-.524;
	if (surface_detail >= 1) {
		vec3 silt = textureGrad(grain,transpose(turn)*sample_bed/2.87,
					transpose(turn)*du/2.87,transpose(turn)*dv/2.87).rgb;
		micro_n = mix(micro_n,turn*(silt.rg-.498),wash*.77);
		dust = mix(dust,silt.b-.524,wash*.77);
	}
	float fine_weight = (1.-smoothstep(.008,.107,pixel))*(1.-.38*grazing);
	float chip_weight = (1.-smoothstep(.061,.68,pixel))*(1.-.32*grazing);
	micro_n *= (.34+.18*plucked)*fine_weight;
	micro_n += transpose(turn)*(chips.rg-.498)*(.16+.099*wash)*chip_weight;
	dust = (dust*.91+(chips.b-.524)*(.49+.31*wash))*(1.-.19*grazing);
	float pores = 1.;
	if (surface_detail >= 2) {
		// Exposed plates under a variable film of fines. Ultra breaks
		// repetition with three weighted phases instead of a single tile.
		vec2 uv = xz/15.7 + (mantle.br-.5)*.17 + (clay.gb-.5)*.024;
		vec2 u = dFdx(uv);
		vec2 v = dFdy(uv);
		vec4 slab = surface_detail >= 3 ? weathered(uv,u,v)
										: textureGrad(breccia,uv,u,v);
		float plate = plucked*(1.-cliff.a);
		micro_n += (slab.rg-.5)*plate*.31*chip_weight;
		dust += (slab.b-.523)*1.07*plate;
		pores = mix(1.,slab.a,plate);
	}
	// In ridge shade a broad return sees the powdered shoulders of a
	// tread but little of the bottom. Preserve that difference even
	// when the grazing Sun contributes nothing to the local normal.
	float shade = sky_access*smoothstep(.34,.94,occultation);
	// Recover the chips in lit soil without sharpening subpixel grit.
	// Keep the existing broad return in ridge shade and on a cut wall.
	float chips_lit = (1.-shade)*(1.-exposed)*chip_weight;
	micro_n *= 1.+.46*shade+.17*chips_lit;
	dust *= 1.+.52*shade+.094*chips_lit;
	micro_n += impact.xy;
	dust += impact.z;
	pores *= 1.-impact.w;
	// Compacted fines and displaced dust alter the surface response,
	// never the collision profile or the pressure map itself.
	micro_n *= 1.-.46*packed_bed;
	dust *= 1.-.33*packed_bed;
	dust += .32*scar.y-.38*scar.x-.14*apron;
	vec3 granules = tangent_slope(vec3(micro_n.x,0.,micro_n.y),base);
	n += granules*micro*(1.-.66*track.b)*(1.-cliff.a*.94);
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);

	// Pale anorthosite ejecta over compact, cooler impact melt. Relief,
	// not distance fog, separates the ridges in a vacuum.
	float minerals = dot(mantle-vec3(.522,.412,.450),vec3(.69,.43,-.18))+(clay.r-.522)*.39;
	float ash = clamp(.76*wash+.24*(1.-grade)+.18*rim,0.,1.);
	vec3 soil = mix(vec3(.77,.76,.78),vec3(1.11,1.066,1.),ash);
	soil *= albedo_level*max(.21,1.+dust+minerals+rim*.31)*mix(.49,1.,pores);
	soil = mix(soil,cliff.rgb*albedo_level*max(.43,1.+minerals*.69+dust*.17),cliff.a);

	// Discontinuous mineral seams track world height around cuts, including
	// the underside of roofs. Fade unresolved veins before they can sparkle.
	float bedding = ground_pos.y*4.9+dot(xz,vec2(.38,.73));
	float slip = sin(dot(ground_pos,vec3(.71,.97,.58))+5.*clay.b);
	float bed_plane = bedding+clay.g*2.8+mantle.r+sin(.41*bedding+clay.b*8.)*.52+slip*.82;
	float band = 1.-smoothstep(.018,.26,abs(sin(bed_plane)));
	// Cross-cutting fractures interrupt the host layer along the walls
	// and through the ceiling. Avoid parallel stripes at every elevation.
	float fault = sin(dot(ground_pos,vec3(.96,.71,-1.19))+clay.g*7.+mantle.r*3.);
	float vein = smoothstep(.39,.81,clay.r+fault*.23+.73*(chips.b-.524)-.32*(1.-cavity));
	float crystal = exposed*band*vein*(1.-smoothstep(.09,.78,fwidth(bed_plane)));
	float flash = smoothstep(.625,.756,fines.b)*crystal*fine_weight;
	soil *= mix(vec3(1.),vec3(.78,.76,.73),exposed);
	soil += crystal*vec3(.073,.054,.038)+flash*vec3(.17,.22,.28);
	// Pale feldspathic rays at Meridian, a cold floor under the Frost
	// rim, iron-rich impact sheets in Tycho and flood basalt in Hollow.
	// Long undulating beds stay continuous across excavated patches.
	soil *= parent_rock(province);
	float fan = smoothstep(.28,.62,clay.b*.39+mantle.g*.61+.06*rim);
	float fall = smoothstep(.06,.69,grade+.22*rim+exposed*.36);
	soil *= 1.+province.x*(fan-.38)*(.18+.18*fall);
	soil += province.y*vec3(.019,.024,.034)*(1.-fall)*smoothstep(.31,.63,clay.g+mantle.b*.23);
	float period = ground_pos.y*.92 + dot(xz,vec2(.053,-.017)) + mantle.g*4.1+clay.r*.55;
	float sill = smoothstep(.53,.97,sin(period))*(1.-smoothstep(.44,1.51,fwidth(period)));
	soil *= vec3(1.)+province.z*fall*(sill*vec3(.61,.38,.21)-vec3(.16,.145,.12));
	soil *= 1.+province.w*(.21*fall-.36*fan+.14*sill*fall);
	// Stable lenses at surveyed ice and roofed cold traps. Restrict
	// the film to broken pockets under the tread, with no emission.
	float frost = ground_use.y*smoothstep(.64,.93,base.y)*(1.-.83*track.b);
	frost *= smoothstep(.39,.71,.44*chips.b+.31*fines.b+.25*clay.r);
	soil = mix(soil,vec3(.41,.495,.54),.54*frost);
	// Retain displaced grains between adjacent tread bars. If the
	// whole sole darkens equally the imprint vanishes in ridge shade.
	float groove = smoothstep(.22,.86,track.r);
	float land = max(0.,track.b-1.13*track.r);
	soil *= 1.-.43*track.r-.12*groove+.16*land+.46*track.g
				+shade*(.091*land+.23*track.g-.064*groove);
	ALBEDO = albedo_for_target(soil*mix(1.,.85,depth));
	if (strain>.0002) {
		EMISSION = albedo_for_target(afterlight(ground_pos,base,strain,breccia));
	}
	AO = mix(pores,cavity,cliff.a)*(1.-.14*depth)*(1.-.17*groove);
	// Dust hides the sky inside pits. Keep the occlusion tied to both
	// physical scales of the normal field so a close tread and a faint
	// crater lip still read when an entire valley falls into shade.
	float concave = smoothstep(.01,.43,-rim)*(1.-cliff.a);
	float pit = (1.-smoothstep(.39,.548,fines.b))*fine_weight;
	float gap = (1.-smoothstep(.385,.54,chips.b))*chip_weight;
	float shelter = clamp(.15*concave+.18*pit+.113*gap,0.,.38);
	AO *= 1.-shelter*(1.-cliff.a*.78)*(1.-.81*track.b);
	return_access = AO*(1.-.29*groove);
	ROUGHNESS = clamp(.965-.126*plucked+(chips.b-.524)*.36-.12*cliff.a
					-.32*crystal-.19*flash-.125*track.b-.15*packed_bed-.54*frost,.24,1.);
	grain_specular = .125+.073*plucked+.24*crystal+.047*cliff.a+.054*track.b+.086*packed_bed+.23*frost;
	SPECULAR = grain_specular;
	METALLIC = crystal*.24;
}
