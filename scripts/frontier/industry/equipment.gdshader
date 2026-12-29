shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish_light.gdshaderinc"

// Preserve the artist's metric UVs, pigments, relief and packed glTF map.
// 0 vitreous ceramic, 1 powder coat, 2 machined alloy, 3 multilayer foil,
// 4 elastomer, 5 PV antireflective coating. The distant batched drawing uses plant_surface instead.
uniform vec4 pigment : source_color;
uniform sampler2D dye : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform float relief = 0.;
uniform vec2 base_rm;
uniform int finish;
uniform bool wheel;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec3 paint = texture(dye, UV).rgb * pigment.rgb;
	vec2 rm = texture(orm, UV).gb * base_rm;
	vec3 grain_n = texture(grain, UV).rgb;
	float nscale = relief;
	// Signed curvature in inverse metres. Keep bright wear on exposed
	// radii and occlusion inside rolled corners. A steep or subpixel
	// bevel broadens the lobe instead of sparkling between frames.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 nx = dFdx(NORMAL);
	vec3 ny = dFdy(NORMAL);
	float span2 = max(1e-9, dot(dx,dx) + dot(dy,dy));
	float curve = (dot(dx,nx) + dot(dy,ny)) / span2;
	float resolved = 1. - smoothstep(.00025,.004,span2);
	float edge = smoothstep(11.,61.,curve) * resolved;
	float cavity = smoothstep(9.,52.,-curve) * resolved;
	float wear = smoothstep(.06,.29,length(grain_n.xy-.5));
	float variance = 0.;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Forward+ and Mobile already limit specular variance in Godot 4.8.
	variance = min(.115, .21*(dot(nx,nx) + dot(ny,ny)));
#endif
	float skin = 0.;
	float brush = 0.;
	float spec = .5;

	if (finish == 0 || finish == 1) {
		// A porous base pigment under a thin fired or sprayed top layer.
		float ceramic = float(finish == 0);
		skin = mix(.13,.27,ceramic);
		rm.y = mix(rm.y, .035, .84);
		rm.x = mix(rm.x, mix(.47,.37,ceramic), .55);
		nscale *= .78;
		paint *= 1. + .10*edge - .16*cavity;
		float abrasion = edge * (.038 + .33*wear) * (1.-ceramic);
		paint = mix(paint,vec3(.42,.43,.42),abrasion);
		rm.y = mix(rm.y,.78,abrasion);
	} else if (finish == 2) {
		brush = .26 * resolved;
		rm.x = mix(rm.x, .345, .24) + .075*wear - .048*edge;
		rm.y = mix(rm.y,.845,.35);
		paint *= 1. + .21*edge - .14*cavity;
		nscale *= .86;
	} else if (finish == 3) {
		// Low seams binding sheets of insulation. UV derivatives fade the
		// stitched trough before it becomes an alternating one-pixel line.
		vec2 grid = UV*4.;
		float w = max(length(dFdx(grid)),length(dFdy(grid)));
		vec2 d = abs(fract(grid+.5)-.5);
		float seam = (1.-smoothstep(.005,.022+w,min(d.x,d.y))) *
			(1.-smoothstep(.012,.078,w));
		paint *= 1.02 - .28*seam;
		rm.x = mix(rm.x,.39,.25)+.12*seam;
		rm.y = mix(rm.y,.79,.36)-.16*seam;
		nscale *= 1.24;
	} else if (finish == 5) {
		// Thin-film colour shift on the cell laminate. Preserve the
		// existing bus bars, fingers and cell gaps from the wafer map.
		float grazing = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		paint *= mix(vec3(.94,1.,1.12),vec3(1.22,1.11,.91),grazing*grazing);
		skin = .41;
		spec = .36;
		rm.x = .25+.083*grazing;
	} else {
		rm = vec2(.72,.01);
		spec = .26;
	}
	if (wheel) {
		// Clock a single paired witness mark to the rotating rim, never
		// the chassis. Keep the open spring basket and its shadows intact.
		float radius = length(local_point.yz);
		float px = clamp(fwidth(radius),.0004,.045);
		float rim = (1.-smoothstep(.012,.013+px,abs(radius-.339))) *
			smoothstep(.184,.203,abs(local_point.x));
		float along = local_point.z;
		float stripe = 1.-smoothstep(.079,.081+px,abs(along));
		float tick = 1.-smoothstep(.011,.012+px,abs(along-.115));
		float mark = max(stripe,tick) * rim * step(.1,local_point.y) *
			(1.-smoothstep(.017,.044,px));
		paint = mix(paint,OUTPUT_IS_SRGB ? vec3(.99,.57,.21) : vec3(.98,.284,.037),mark);
		rm = mix(rm,vec2(.47,.065),mark);
		// Dust collects between the grousers. Their outer working tips
		// are constantly scoured back to the underlying alloy.
		float deposits = smoothstep(.38,.55,radius) * (1.-smoothstep(.591,.623,radius));
		float dust = deposits*(.26 + .25*wear);
		paint = mix(paint,OUTPUT_IS_SRGB ? vec3(.49,.48,.46) : vec3(.205,.196,.178),dust);
		rm = mix(rm,vec2(.85,.01),dust);
		brush *= .36;
	}
	ALBEDO = clamp(paint,vec3(0.),vec3(1.));
	NORMAL_MAP = grain_n;
	NORMAL_MAP_DEPTH = nscale;
	METALLIC = clamp(rm.y,0.,1.);
	ROUGHNESS = clamp(sqrt(rm.x*rm.x+variance),.21,.94);
	SPECULAR = spec;
	CLEARCOAT = skin;
	CLEARCOAT_ROUGHNESS = .38;
	ANISOTROPY = brush;
	ANISOTROPY_FLOW = vec2(1.,0.);
	AO = 1.-.24*cavity;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	finish_weights = vec3(spec,skin,brush);
	finish_axis = TANGENT;
#endif
}
