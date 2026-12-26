shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/lunar_relief.gdshaderinc"
uniform bool traffic = false;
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
uniform vec2 frozen_bed;
uniform vec2 glassy_bed;
uniform vec2 basalt_bed;
uniform vec2 titanium_bed;
uniform vec2 silts_bed;
varying vec3 ground_pos;
// Occupied tiles keep one metre triangles even on Low. Follow the same
// diagonal as SurfaceTerrain instead of bridging a diagonal with a bilerp.
float near_surface(vec2 xz) {
	vec2 base = floor(xz);
	vec2 f = fract(xz);
	float step_xz = 1.0;
	if (f.x + f.y > 1.0) {
		base += vec2(1.0);
		step_xz = -1.0;
		f = 1.0 - f;
	}
	vec2 d = vec2(step_xz, 0.0);
	return (1.0 - f.x - f.y) * elevation(base)
		+ f.x * elevation(base + d.xy) + f.y * elevation(base + d.yx);
}

float exposure_at(vec2 xy, vec2 centre, float breakup) {
	return 1.0-smoothstep(13.,27.,length(xy-centre)+breakup);
}

void vertex() {
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float level;
	if (UV2.y > 1.5) {
		// Only Footing supplies this UV2 channel. Seat the inner edge of
		// each rim against the shoe and taper the outer edge to real soil.
		float ground = near_surface(xz);
		float seat = MODEL_MATRIX[3].y;
		level = mix(ground, max(seat, ground), UV.x);
		VERTEX.y += level - seat;
	} else {
		level = elevation(xz);
		VERTEX.y += level;
		// Only the height field needs the extra bias for grazing rays.
		if (IN_SHADOW_PASS) {
			// The orthographic scale follows the width of each cascade.
			// Keep the local lamp shadows at their original setting.
			float shift = PROJECTION_MATRIX[3][3] > .5 ? terrain_bias : .0014;
			VERTEX.y -= clamp(shift / max(abs(PROJECTION_MATRIX[0][0]),.001),.015,.78);
		}
	}
	ground_pos = vec3(xz.x, level, xz.y);
	occultation = IN_SHADOW_PASS ? 0. : sun_blocked(ground_pos,CAMERA_POSITION_WORLD);
}

float compressed(vec2 uv) {
	vec2 d = textureLod(sole_map,uv,0.).rg;
	// Compressed treads and a shallower displaced ridge, in metres.
	return dot(d,vec2(-.009,.0035));
}

vec3 impression(vec2 xz,inout vec3 n,float dist) {
	vec2 wide = (xz-lane_rect.xy)*lane_rect.z;
	float outer = 1.-smoothstep(.365,.488,max(abs(wide.x),abs(wide.y)));
	if (outer <= 0.) return vec3(0.);
	vec3 trail = textureLod(lane_map,wide+.5,0.).rgb*outer;
	vec2 local = (xz-sole_rect.xy)*sole_rect.z;
	float detail = 1.-smoothstep(.35,.49,max(abs(local.x),abs(local.y)));
	if (detail <= 0.) return trail;
	vec2 uv = local+.5;
	vec3 mark = textureLod(sole_map,uv,0.).rgb;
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
	if (UV2.y > 1.5) {
		vec3 local_shape = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		n = normalize(mix(n, local_shape, clamp(UV2.y - 2.0, 0.0, 1.0)));
		packing = UV2.x;
		micro_n *= clamp(packing + .15, .52, 1.0);
	}
	vec4 cliff = scarp(ground_pos,n,marbling,clay,n,range_m);
	vec3 track = vec3(0.);
	if (traffic && UV2.y < 1.5) track = impression(xz,n,range_m);
	n.xz += micro_n * micro*(1.-.48*track.b)*(1.-.58*cliff.a);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float dust = (mix(fines.b,silt.b,streak) - .505) * .86 + (pumice.b - .51) * .62;
	float minerals = dot(marbling - 0.5, vec3(.46,.21,-.07)) + (clay.r - 0.5) * .21;
	vec3 soil = mix(vec3(.83,.816,.81),vec3(1.10,1.04,.97),slope);
	soil *= albedo_level * max(.20,1.0 + dust + minerals);
	soil = mix(soil,cliff.rgb * albedo_level * max(.43,1.+minerals*.82+dust*.26),cliff.a);
	// A bed follows the broad dust strata, with a ragged perimeter.
	// This layer is reflective only. A lamp is needed in the cold trap.
	float wear = (clay.g-.5)*22. + dust*3.8;
	float ice = exposure_at(xz,frozen_bed,wear);
	float glass = exposure_at(xz,glassy_bed,wear);
	float lava = exposure_at(xz,basalt_bed,wear);
	float iron = exposure_at(xz,titanium_bed,wear);
	float fines_mask = exposure_at(xz,silts_bed,wear);
	float flank = smoothstep(.22,.69,clay.r*.53+pumice.b*.35+silt.b*.12);
	float band = sin(dot(xz,vec2(.76,1.81)) + clay.b*5.5 + pumice.r*.71);
	float broken = smoothstep(.32,.75,mix(fines.b,silt.b,.33) + .35*(clay.b-.5));
	float edge = (1.-smoothstep(.02,.19,abs(band)))*broken;
	float salt = clamp(ice*(.21+.51*broken+.36*edge+.25*flank),0.,1.);
	float bright = (1.+dust*.85)*(.28+.51*edge+.13*broken);
	soil = mix(soil,soil*vec3(.37,.39,.42),lava*(.58+.38*flank));
	soil = mix(soil,soil*vec3(.53,.44,.41),iron*(.58+.42*broken));
	soil = mix(soil,vec3(1.,.978,.928)*bright,glass*(.42+.56*flank));
	soil = mix(soil,soil*vec3(1.09,.91,.78),fines_mask*(.46+.48*broken));
	soil = mix(soil,vec3(.60,.88,1.)*bright,salt);
	float crystal = clamp(salt+glass*.55*broken+iron*flank*.57,0.,1.);
	float flash = smoothstep(.68,.82,fines.b)*crystal;
	soil += vec3(.24,.38,.46)*flash;
	// Footprints change local albedo, not emissive brightness. At night a
	// headlamp illuminates the same disturbed grains as the moving Sun.
	soil *= 1.0-.38*track.r-.09*track.b+.36*track.g;
	ALBEDO = soil * packing;
	ROUGHNESS = clamp(.90 + (pumice.b-.5)*.21 - crystal*.29 - flash*.31 - track.b*.08, .24, 1.0);
	ROUGHNESS -= cliff.a*.087;
	grain_specular = .14+.29*crystal+.058*cliff.a;
	SPECULAR = grain_specular;
	METALLIC = iron*flank*.19;
}
