shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish_light.gdshaderinc"

// Hearth fabrication. Metre UVs and the original normal + packed RM maps
// are shared by the liner, the modular wall kit and the service furniture.
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D packed_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 paint : source_color;
uniform vec2 material_rm;
uniform float relief = 0.;
uniform int finish;
uniform bool deck;
uniform bool pigment_codes;
varying vec3 local;
varying float walk_face;

void vertex() {
	local = VERTEX;
	walk_face = smoothstep(.83,.985,NORMAL.y);
	if (finish == 5) {
		// The same four-metre panel also fills narrower bays and ramps.
		// Keep the stamp pitch in metres on scaled or rotated kit parts.
		local.xz *= vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
	}
	// The fixture mesh uses sRGB vertex pigments to preserve dark codes
	// through the 8-bit import. Decode before interpolation on linear paths.
	if (pigment_codes && !OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)),
			greaterThan(COLOR.rgb,vec3(.04045)));
	}
}

// Filter the edge of each cut, then converge to its average coverage as
// the period falls below two pixels. Angled views must not turn into moiré.
float grooves(vec2 uv, float width) {
	vec2 span = max(fwidth(uv),vec2(.0001));
	vec2 cut = vec2(1.)-smoothstep(vec2(width)-span*.5,vec2(width)+span*.5,abs(fract(uv+.5)-.5));
	cut = mix(cut, vec2(width*2.), smoothstep(vec2(.18),vec2(.58),span));
	return cut.x + cut.y - cut.x*cut.y;
}

void fragment() {
	vec3 pigment = paint.rgb * (pigment_codes ? COLOR.rgb : vec3(1.));
	vec3 grain = texture(normal_map, UV).rgb;
	vec2 rm = texture(packed_map, UV).gb * material_rm;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 nx = dFdx(NORMAL), ny = dFdy(NORMAL);
	float spread = max(.0000001,dot(dx,dx)+dot(dy,dy));
	float bend = (dot(dx,nx)+dot(dy,ny))/spread;
	float detail = 1.-smoothstep(.00011,.0022,spread);
	float bevel = smoothstep(7.,42.,bend)*detail;
	float lip = smoothstep(6.,35.,-bend)*detail;
	float rough = rm.x;
	float metal = rm.y;
	float coat = 0.;
	float brush = 0.;
	float bump = relief;
	float ao = 1.-.23*lip;
	if (finish == 0 || finish == 1) {
		float enamel = float(finish == 1);
		coat = .19+.11*enamel;
		metal = mix(.025,.12,enamel);
		rough = mix(rough,.37+.09*enamel,.52);
		pigment *= 1.+.12*bevel-.12*lip;
		bump *= .78;
	} else if (finish == 2) {
		// Cut stock catches a narrow, directional highlight on the long
		// faces of rails. Rolled edges stay legible under a task lamp.
		metal = mix(metal,.78,.54);
		rough = mix(rough,.355,.47) - .08*bevel + .055*lip;
		brush = .31*detail;
		pigment *= 1.+.16*bevel;
	} else if (finish == 3) {
		vec2 seam_uv = vec2(UV.x+UV.y,UV.x-UV.y)*3.5;
		float seams = grooves(seam_uv,.014);
		pigment *= 1.04-.26*seams;
		metal = .77-.1*seams;
		rough = mix(rough,.4,.36)+.14*seams;
		bump *= 1.3;
	} else if (finish == 4) {
		float weave = grooves(UV*255.,.11);
		float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
		pigment *= .96+.075*weave+.21*grazing;
		rough = .86;
		metal = 0.;
	} else {
		metal = .08;
		rough = .8;
	}
	if (deck || finish == 5) {
		// Cast-in diamond grip at a 37 mm pitch. Only the walk surface,
		// never a hatch, a wall or a tread's existing alignment marks.
		float height = (finish == 5) ? .0025 : .9;
		float face = walk_face*(1.-smoothstep(.002,.007,abs(local.y-height)));
		vec2 grid = vec2(local.x+local.z, local.x-local.z)*19.;
		float diamond = grooves(grid,.062);
		float aisle = 1.-smoothstep(.53,.74,abs(local.x));
		float wear = (finish == 5) ? .28 : aisle;
		pigment *= 1.-face*(.032+.13*diamond+.045*wear);
		metal = mix(metal,.065,face);
		rough = mix(rough,.805-.16*wear+.09*diamond,face);
		coat *= 1.-face;
		brush *= 1.-face;
	}
	ALBEDO = pigment;
	NORMAL_MAP = grain;
	NORMAL_MAP_DEPTH = bump;
	METALLIC = clamp(metal,0.,1.);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Forward+ and Mobile already filter specular variance in 4.8.
	rough = sqrt(rough*rough+min(.105,.19*(dot(nx,nx)+dot(ny,ny))));
#endif
	ROUGHNESS = clamp(rough,.24,.95);
	AO = ao;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = .42;
	ANISOTROPY = brush;
	ANISOTROPY_FLOW = vec2(1.,0.);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	finish_weights = vec3(.5,coat,brush);
	finish_axis = TANGENT;
#endif
}
