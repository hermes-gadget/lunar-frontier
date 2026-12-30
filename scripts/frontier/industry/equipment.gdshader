shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish_light.gdshaderinc"
#include "res://scripts/frontier/industry/field_wear.gdshaderinc"

// Preserve the artist's metric UVs, pigments, relief and packed glTF map.
// 0 vitreous ceramic, 1 powder coat, 2 machined alloy, 3 multilayer foil,
// 4 elastomer, 5 PV antireflective coating. 8 S6 trickle panel, 9 Iris thermal tile.
uniform vec4 pigment : source_color;
uniform sampler2D dye : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform float relief = 0.;
uniform vec2 base_rm;
uniform int finish;
uniform bool wheel;
uniform bool rover;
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
	} else if (finish == 5 || finish == 8) {
		// Thin-film colour shift on the cell laminate. Preserve the
		// existing bus bars, fingers and cell gaps from the wafer map.
		float grazing = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		paint *= mix(vec3(.94,1.,1.12),vec3(1.22,1.11,.91),grazing*grazing);
		skin = .41;
		spec = .36;
		rm.x = .25+.083*grazing;
		if (finish == 8) {
			// S6 has solid blue glass below a raised metal grid. Align
			// clipped cell corners and silver contact fingers to that grid.
			vec2 pitch = vec2(.082,.088);
			vec2 grid = (local_point.xz - vec2(0.,.207)) / pitch;
			float px = sqrt(span2*.5);
			float close = (1.-smoothstep(.006,.022,px))*smoothstep(2.920,2.923,local_point.y);
			if (close > 0.) {
				vec2 gap = (.5-abs(fract(grid+.5)-.5))*pitch;
				float corner = 1.-smoothstep(.007,.009+px,gap.x+gap.y);
				float tab = abs(fract(grid.x*8.)-.5)*.01025;
				float silver = (1.-smoothstep(.00018,.00038+px,tab)) *
					(1.-smoothstep(.00045,.0024,px))*(1.-corner);
				float batch = foundry_hash(floor(grid+.5));
				paint *= 1.+close*((batch-.5)*.29-.66*corner);
				paint = mix(paint,vec3(.44),.28*silver*close);
				rm.x += close*(.045*(batch-.5)+.11*corner);
			}
		}
	} else if (finish == 9) {
		// Five raised strips per plate on 80 mm centres. The fired dark
		// surface dulls at the brazed shoulders next to each strip.
		float px = sqrt(span2*.5);
		float close = 1.-smoothstep(.006,.025,px);
		rm = vec2(.43,.12);
		spec = .34;
		if (close > 0.) {
			float z = local_point.z-.404;
			float plate = floor(z/.465)+.5;
			float across = abs(z-plate*.465);
			float strip = abs(fract(across/.08+.5)-.5)*.08;
			float shoulder = (1.-smoothstep(.020,.025+px,strip))*(1.-smoothstep(.18,.20,across));
			paint *= 1.+close*(.12*sin(plate*2.3)-.42*shoulder);
			rm.x += close*(.13*shoulder-.05);
		}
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
		float dust = deposits*(.045 + service_data.x*(.48 + .24*wear));
		paint = mix(paint,OUTPUT_IS_SRGB ? vec3(.49,.48,.46) : vec3(.205,.196,.178),dust);
		rm = mix(rm,vec2(.85,.01),dust);
		brush *= .36;
	}
	if (service_data.x > 0.) {
		// For a moving chassis w stores a fixed exposure height. A
		// rotating wheel must never acquire a camera/world-space dirt line.
		float height = rover ? service_data.w : (INV_VIEW_MATRIX * vec4(VERTEX,1.)).y - service_data.w;
		float upward = wheel ? 0. : dot(NORMAL,VIEW_MATRIX[1].xyz);
		float cut = finish==1 ? .94 : (finish==2 ? .66 : .0);
		float scuff = 0.;
		float detail = 1.-smoothstep(.001,.006,span2);
		if (detail>0.) {
			vec3 used = paint;
			vec2 used_rm = rm;
			scuff = detail*weather_finish(used,used_rm,local_point,height,upward,
				edge,cavity,sqrt(span2*.5),cut,finish==5 || finish==8);
			paint = mix(paint,used,detail);
			rm = mix(rm,used_rm,detail);
		}
		brush *= 1.-scuff;
		skin *= 1.-scuff;
		nscale *= 1.-.4*scuff;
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
