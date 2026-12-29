shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Traverse fabric follows the rig's unbent UVs. Never project a stationary
// pattern through animated fingers. Match the 16 ripstop cords in twill_n.
uniform vec4 pigment : source_color;
uniform sampler2D dye : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform float relief = 0.;
uniform bool grip;

void fragment() {
	vec3 yarn = texture(dye,UV).rgb;
	vec3 cloth = pigment.rgb * yarn;
	vec3 fibres = texture(grain,UV).rgb;
	float lightness = dot(yarn,vec3(.299,.587,.114));
	float strand;
	if (grip) {
		// Alternating elastomer ribs protect the fingertips.
		vec2 tread = UV*vec2(14.,20.);
		float px = max(length(dFdx(tread)),length(dFdy(tread)));
		float groove = abs(fract(tread.y+abs(fract(tread.x)-.5)*.65)-.5);
		strand = (1.-smoothstep(.055,.125+.4*px,groove)) * (1.-smoothstep(.21,.59,px));
		cloth *= 1.-.28*strand;
		ROUGHNESS = .68+.14*strand;
		SPECULAR = .28;
		RIM = 0.;
	} else {
		vec2 grid = UV*16.;
		float px = max(length(dFdx(grid)),length(dFdy(grid)));
		vec2 cord = abs(fract(grid-vec2(.125,.875)+.5)-.5);
		strand = (1.-smoothstep(.031,.073+.35*px,min(cord.x,cord.y))) *
			(1.-smoothstep(.13,.49,px));
		float scale = OUTPUT_IS_SRGB ? .91 : .81;
		cloth *= clamp(.95+(lightness-scale)*.91+.119*strand,.73,1.22);
		ROUGHNESS = .77-.094*strand;
		SPECULAR = .25;
		RIM = .105;
	}
	RIM_TINT = .69;
	ALBEDO = min(cloth,vec3(.99));
	NORMAL_MAP = fibres;
	NORMAL_MAP_DEPTH = 1.34*relief;
	METALLIC = .012;
}
