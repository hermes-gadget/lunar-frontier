shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/frontier_geo_relief.gdshaderinc"
uniform bool traffic = false;
uniform float contact_y = 0.;
uniform sampler2D sole_map : filter_linear, repeat_disable;
uniform sampler2D lane_map : filter_linear, repeat_disable;
uniform vec4 sole_rect;
uniform vec4 lane_rect;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D deposit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D breccia : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float micro = 1.0;
uniform float terrain_bias = .0014;
uniform float albedo_level = 0.205;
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
	if (IN_SHADOW_PASS && UV2.x < .5) {
		float shift = PROJECTION_MATRIX[3][3] > .5 ? terrain_bias : .0014;
		VERTEX.y -= clamp(shift / max(abs(PROJECTION_MATRIX[0][0]),.001),.015,.78);
	}
	ground_pos = at;
	occultation = IN_SHADOW_PASS ? 0. : sun_blocked(at,CAMERA_POSITION_WORLD);
	if (UV2.x > .5) occultation = max(occultation,smoothstep(.05,.55,UV2.y));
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

// Slope exposure replaces the overhead soil projection on fresh breaks.
// X-facing and Z-facing relief keep a constant texel pitch up the wall.
// Blend in world space and remove the component along the host normal.
vec4 scarp(vec3 p,vec3 base,vec3 mantle,vec3 mottling,inout vec3 n, float range_m) {
	float grade = 1.0 - base.y * base.y;
	float broken = grade + (mantle.r-.48)*.21 + (mottling.y - .42) * .23 + (mottling.b - .5) * .11;
	float coverage = smoothstep(.175,.57,broken);
	vec3 q = p + (mottling - .5) * .028 + (mantle.bgr - .5) * .27;
	vec3 dx = dFdx(q);
	vec3 dy = dFdy(q);
	if (coverage < .001) return vec4(0.);
	vec2 axis = base.xz * base.xz;
	axis *= axis;
	float x = smoothstep(.03,.97,axis.x / max(.00001,axis.x+axis.y));
	// Two areas of the same impact breccia intersect at different scales.
	// The broad breaks extend across several tens of metres.
	vec3 large = q * .025 + vec3(.32,.61,.57);
	vec4 band_z = x>=1. ? vec4(.5) : weathered(large.xy,dx.xy*.025,dy.xy*.025);
	vec4 band_x = x<=0. ? vec4(.5) : weathered(large.zy,dx.zy*.025,dy.zy*.025);
	vec4 wide = mix(band_z,band_x,x);
	vec4 face_z = x>=1. ? vec4(.5) : weathered(q.xy*.1,dx.xy*.1,dy.xy*.1);
	vec4 face_x = x<=0. ? vec4(.5) : weathered(q.zy*.1,dx.zy*.1,dy.zy*.1);
	vec4 face = mix(face_z,face_x,x);
	// Narrow runs of loose fines soften the smaller fractures. A dust
	// veil follows the fall line and fades on the steepest ledges.
	float drape = smoothstep(.435,.595,mottling.g*.62 + wide.b*.26 + face.b*.12);
	drape *= mix(.87,.36,smoothstep(.45,.94,grade));
	vec2 a = (face_z.rg-.5) * 1.52 + (band_z.rg-.5) * .82;
	vec2 b = (face_x.rg-.5) * 1.52 + (band_x.rg-.5) * .82;
	vec3 facets = mix(vec3(a,0.),vec3(0.,b.yx),x);
	facets -= base*dot(facets,base);
	n += facets * coverage * (1.-drape*.55) * mix(1.,.44,smoothstep(28.,260.,range_m));
	float reflectance = max(.25,1. + (face.b-.512)*1.57 + (wide.b-.51)*1.42);
	reflectance *= mix(.16,1.,wide.a*mix(face.a,1.,drape));
	vec3 rock = mix(vec3(.22,.225,.245),vec3(.68,.67,.656),smoothstep(.17,.78,mantle.r*.75+wide.b*.25));
	return vec4(rock * reflectance,coverage);
}

void fragment() {
	vec2 xz = ground_pos.xz;
	vec3 marbling = texture(deposit, xz / 372.0).rgb;
	mat2 twist = mat2(vec2(0.819152,0.573576),vec2(-0.573576,0.819152));
	vec2 warped = xz + marbling.rg * 1.85;
	vec3 fines = texture(grain, warped / 6.4).rgb;
	vec3 pumice = texture(grain, twist * xz / 14.7).rgb;
	vec3 silt = texture(grain, transpose(twist) * warped / 4.75).rgb;
	vec3 clay = texture(deposit, xz / 39.0).rgb;
	float range_m = length(CAMERA_POSITION_WORLD - ground_pos);
	float step_m = clamp(range_m * 0.0015, 0.61, 6.0);
	vec2 offset = vec2(step_m,0.0);
	vec2 deriv = vec2(elevation(xz - offset.xy) - elevation(xz + offset.xy),
					  elevation(xz - offset.yx) - elevation(xz + offset.yx)) / (step_m * 2.0);
	float streak = smoothstep(.24,.68,marbling.x*.56 + clay.z*.44);
	vec2 micro_n = mix(fines.rg*2.-1.,twist*(silt.rg*2.-1.),streak) * 0.27;
	micro_n += transpose(twist) * (pumice.rg*2.0-1.0) * .125;
	micro_n *= 1.-smoothstep(8.,86.,range_m)*.93;
	vec3 n = normalize(vec3(deriv.x, 1.0, deriv.y));
	float slope = smoothstep(0.916,0.999,n.y);
	float packing = 1.0;
	if (UV2.x > .5) {
		n=normalize(true_normal);
		slope=smoothstep(.916,.999,n.y);
		packing = mix(1.,.78,UV2.y);
	}
	vec4 cliff = scarp(ground_pos,n,marbling,clay,n,range_m);
	vec3 track = vec3(0.);
	if (traffic && n.y > .54 && UV2.y < 1.5) track = impression(xz,n,range_m);
	n.xz += micro_n * micro*(1.-.48*track.b)*(1.-.58*cliff.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float dust = (mix(fines.b,silt.b,streak) - .505) * .86 + (pumice.b - .51) * .62;
	float minerals = dot(marbling - 0.5, vec3(.46,.21,-.07)) + (clay.r - 0.5) * .21;
	vec3 soil = mix(vec3(.83,.816,.81),vec3(1.10,1.04,.97),slope);
	soil *= albedo_level * max(.20,1.0 + dust + minerals);
	soil = mix(soil,cliff.rgb * albedo_level * max(.43,1.+minerals*.82+dust*.26),cliff.a);
	// Breccia bands exposed by excavation. Use true height on walls and
	// ceilings so the foliation wraps around each side of the gallery.
	float band = sin(ground_pos.y*4.9+dot(xz,vec2(.38,.73))+clay.g*2.8);
	float metallic = (1.-smoothstep(.02,.24,abs(band)))*smoothstep(.36,.7,clay.r);
	float exposed = UV2.x * max(UV2.y,1.-max(n.y,0.));
	soil *= mix(vec3(1.),vec3(.72,.69,.65)+metallic*vec3(.36,.25,.18),exposed);
	float crystal = exposed*metallic;
	float flash = smoothstep(.66,.84,fines.b)*crystal;
	soil += flash*vec3(.2,.28,.33);
	// Footprints change local albedo, not emissive brightness. At night a
	// headlamp illuminates the same disturbed grains as the moving Sun.
	soil *= 1.0-.38*track.r-.09*track.b+.36*track.g;
	ALBEDO = albedo_for_target(soil * packing);
	ROUGHNESS = clamp(.90 + (pumice.b-.5)*.21 - crystal*.29 - flash*.31 - track.b*.08, .24, 1.0);
	ROUGHNESS -= cliff.a*.087;
	grain_specular = .14+.29*crystal+.058*cliff.a;
	SPECULAR = grain_specular;
	METALLIC = crystal*.24;
}
