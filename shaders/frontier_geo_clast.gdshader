shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/frontier_geo_relief.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dust : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 ws;
varying vec3 axis;
varying float skirt;

void vertex(){
	ws = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	occultation = IN_SHADOW_PASS ? 0. : sun_blocked(ws,CAMERA_POSITION_WORLD);
	skirt = smoothstep(-.24,.27,VERTEX.y);
}

void fragment(){
	vec3 f = abs(axis);
	f *= f;
	f *= f;
	f /= max(.001,f.x + f.y + f.z);
	vec3 tex = texture(grain, ws.zy * .93).rgb*f.x
			 + texture(grain, ws.xz * .93).rgb*f.y
			 + texture(grain, ws.xy * .93).rgb*f.z;
	vec3 detail = texture(dust, vec2(ws.x+ws.y*.25,ws.z-ws.y*.69)*.214).rgb;
	float bands = abs(sin((ws.y+.33*ws.x-.13*ws.z+detail.r*.075)*31.));
	float silica = (detail.r-.53) * .5 + (tex.b-.48) * .96 + pow(1.-bands,6.)*.09;
	float apron = (1.0-skirt)*smoothstep(.32,.68,detail.r+.19*(tex.z-.5));
	float foot = mix(.35,1.0,skirt);
	vec3 surface = normalize(axis + vec3(tex.x-.5,tex.y-.5,tex.x-tex.y)*.38);
	NORMAL = normalize((VIEW_MATRIX * vec4(surface,0.)).xyz);
	vec3 mantle=mix(COLOR.rgb,vec3(.162,.156,.15),apron*.58);
	ALBEDO = albedo_for_target(mantle * foot * (1. + silica));
	ROUGHNESS = .78 + detail.g*.18;
	grain_specular = .19;
	SPECULAR = grain_specular;
}
