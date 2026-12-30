shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Same Deck iron UVs, normal and packed roughness/metal as the stock tread.
// The two vec2 pairs describe a support centre and half-size in room XZ.
uniform vec4 paint : source_color;
uniform vec2 material_rm;
uniform float relief;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D packed_map : hint_default_white, filter_linear_mipmap;
uniform vec2 tile;
uniform vec4 foot0 = vec4(20.,20.,0.,0.);
uniform vec4 foot1 = vec4(20.,20.,0.,0.);
uniform vec4 foot2 = vec4(20.,20.,0.,0.);
uniform vec4 foot3 = vec4(20.,20.,0.,0.);
varying vec3 room;

void vertex() {
	room = vec3(tile + VERTEX.xz, NORMAL.y);
}

float contact(vec2 p, vec4 foot) {
	vec2 q = max(abs(p - foot.xy) - foot.zw, vec2(0.));
	return dot(q,q);
}

void fragment() {
	vec2 p = room.xy;
	float d2 = min(min(contact(p,foot0), contact(p,foot1)),
		min(contact(p,foot2), contact(p,foot3)));
	// Narrow umbra under the support, softer loss of bounced light beyond.
	float shade = .39*(1.-smoothstep(.0,.0064,d2)) + .24*(1.-smoothstep(.0,.0784,d2));
	// Walls are inset by 145 mm plus half the liner thickness. Keep the
	// two-metre pass-throughs clear even when the powered leaves are open.
	vec2 a = abs(p);
	float wall = smoothstep(3.39,3.74,max(a.x,a.y))*smoothstep(.9,1.09,min(a.x,a.y));
	float face = smoothstep(.7,.96,room.z)*(1.-smoothstep(5.,7.,length(VERTEX)));
	AO = 1.-face*max(.41*wall,shade);
	AO_LIGHT_AFFECT = .62;
	vec2 rm = texture(packed_map, UV).gb * material_rm;
	ALBEDO = paint.rgb;
	ROUGHNESS = rm.x;
	METALLIC = rm.y;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
}
