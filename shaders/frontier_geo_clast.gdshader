shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/frontier_geo_relief.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dust : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int surface_detail = 2;
varying vec3 stone;
varying vec3 axis;
varying float clearance;
varying flat vec3 basis_x;
varying flat vec3 basis_y;
varying flat float splinter;
varying flat vec3 source_rock;

void vertex() {
	// Use local metres so a tumbling chip carries its fractures with it.
	// In Forward+ the fragment model matrix omits the MultiMesh transform.
	float width = max(.001,length(MODEL_MATRIX[0].xyz));
	splinter = (1.-smoothstep(.18,.39,width))*step(2.,INSTANCE_CUSTOM.x);
	source_rock = parent_rock(lunar_provinces(MODEL_MATRIX[3].xz));
	stone = VERTEX*width + COLOR.rgb*7.31;
	axis = NORMAL;
	clearance = (MODEL_MATRIX*vec4(VERTEX,0.)).y/width;
	basis_x = normalize(MODELVIEW_NORMAL_MATRIX[0]);
	basis_y = normalize(MODELVIEW_NORMAL_MATRIX[1]);
	// A streamed gravel chip recedes to its own buried centre before
	// recycling. Use the observing camera in both light and colour passes.
	// Solid obstacles and flying spall carry no distance in this channel.
	float size = 1.;
	if (INSTANCE_CUSTOM.x > 2.) {
		float reach = INSTANCE_CUSTOM.x;
		float d = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xz,MODEL_MATRIX[3].xz);
		size = 1.-smoothstep(.72*reach,reach,d);
		VERTEX *= size;
	}
	vec3 ws = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Physical clasts start at 0.51 m. Follow the survey even when the
	// block is pitched across a slope. Chips and spall skip both lookups.
	if (!IN_SHADOW_PASS && width > .42) {
		clearance = (ws.y-elevation(ws.xz))/width;
	}
	occultation = (IN_SHADOW_PASS || size <= 0.) ? 0. : sun_blocked(ws,CAMERA_POSITION_WORLD);
	sky_access = 1.;
}

void fragment() {
	// Interpolate distance before evaluating the contact gradient so the
	// lowest mesh and Compatibility (without decals) keep a defined foot.
	float edge = min(.045,.35*fwidth(clearance));
	float skirt = smoothstep(-.012-edge,.214+edge,clearance);
	vec3 n = normalize(axis);
	vec3 w = fracture_weights(n);
	vec3 slope;
	vec2 rock = fracture(stone*.48,w,slope);
	vec3 detail = texture(dust,vec2(stone.x+stone.y*.25,stone.z-stone.y*.69)*.214).rgb;
	float bedding = dot(stone,vec3(.33,1.,-.13))*12.7+detail.r*1.37+rock.x*.61;
	float band = 1.-smoothstep(.026,.26,abs(sin(bedding)));
	band *= 1.-smoothstep(.1,1.23,fwidth(bedding));
	float chip = .524;
	vec3 pits = vec3(0.);
	if (surface_detail >= 2) {
		vec3 x = texture(grain,stone.zy*.93).rgb;
		vec3 y = texture(grain,stone.xz*.93).rgb;
		vec3 z = texture(grain,stone.xy*.93).rgb;
		chip = dot(vec3(x.b,y.b,z.b),w);
		pits = projected_slopes(x.rg-.498,y.rg-.498,z.rg-.498,w);
	}
	float apron = (1.-skirt)*smoothstep(.26,.64,detail.r+.19*(chip-.524));
	float mantle = smoothstep(.36,.91,n.y)*smoothstep(.25,.64,detail.g+.24*(rock.x-.52));
	float plaster = max(.74*apron,.51*mantle);
	float silica = (detail.r-.522)*.67+(rock.x-.523)*1.84+(chip-.524)*.92+band*.15;
	vec3 surface = n+tangent_slope(slope*.81+pits*.28,n)*(1.-plaster*.62);
	mat3 orientation = mat3(basis_x,basis_y,cross(basis_x,basis_y));
	grain_support = orientation*n;
	NORMAL = normalize(orientation*surface);
	vec3 stone_color = mix(COLOR.rgb*.81,vec3(.162,.156,.15),plaster);
	// A fresh split reveals feldspar on one oblique facet. This is
	// reflectance, so the edge still goes dark without a source.
	float facing = dot(n,vec3(.620,.710,-.334));
	float width = min(.27,.52*fwidth(facing));
	float fracture_face = smoothstep(.59-width,.84+width,facing+.31*(detail.r-.52));
	stone_color = mix(stone_color,vec3(.394,.375,.338),fracture_face*splinter*skirt*.78);
	ALBEDO = albedo_for_target(stone_color*source_rock*mix(.39,1.,skirt)*max(.25,1.+silica)*mix(.45,1.,rock.y));
	AO = mix(.57-.21*splinter,1.,skirt)*rock.y;
	return_access = AO*mix(.63,1.,skirt);
	ROUGHNESS = clamp(.74+(detail.g-.41)*.26+plaster*.28-.11*band,.51,.99);
	grain_specular = .24+.054*band-.085*plaster;
	SPECULAR = grain_specular;
}
