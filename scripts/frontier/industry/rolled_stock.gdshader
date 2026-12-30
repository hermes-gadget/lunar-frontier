shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/finish_light.gdshaderinc"
#include "res://scripts/frontier/industry/field_wear.gdshaderinc"

// The fittings kit batches many different sizes into one MultiMesh.
// Measure each extrusion after scaling. Its reveal, counterbores and
// rolled ends stay the same physical size as the valve or pipe grows.
uniform vec4 pigment : source_color;
uniform vec2 base_rm;
uniform bool slab;
varying flat vec3 stock_size;
varying flat vec3 axis_x;
varying flat vec3 axis_y;
varying flat vec3 axis_z;
varying vec3 metres;
varying vec3 face;

void vertex() {
	stock_size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz));
	// Only the vertex stage has the complete MultiMesh transform.
	// Pass a unit view-space frame without nonuniform instance scale.
	mat3 frame = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	axis_x = normalize(frame[0]);
	axis_y = normalize(frame[1]);
	axis_z = normalize(frame[2]);
	metres = VERTEX * stock_size;
	face = NORMAL;
}

void fragment() {
	vec3 tint = pigment.rgb;
	vec2 rm = base_rm;
	float px = max(.0003, max(length(dFdx(metres)),length(dFdy(metres))));
	float near_view = 1.-smoothstep(.006,.034,px);
	float cavity = 0.;
	vec3 slope = vec3(0.);
	vec3 margin = .5*stock_size-abs(metres);
	if (slab) {
		vec3 sides = 1.-abs(face);
		vec3 inset = margin + abs(face)*20.;
		float edge = min(inset.x,min(inset.y,inset.z));
		// Short rolled lip, with a dark joint just inside the edge.
		vec3 bevel = 1.-smoothstep(vec3(.0),vec3(.007+px*.28),inset);
		slope = sign(metres)*bevel*.52;
		vec3 panel = stock_size+abs(face)*20.;
		float shortest = min(panel.x,min(panel.y,panel.z));
		float cover = smoothstep(.18,.31,shortest);
		float reveal = 1.-smoothstep(.001,.003+.38*px,abs(edge-.013));
		vec3 to_pin = (margin-.039)*sides;
		float d = length(to_pin);
		float seat = 1.-smoothstep(.012,.015+.35*px,d);
		float head = 1.-smoothstep(.009,.011+.30*px,d);
		float keyway = 1.-smoothstep(.002,.004+.30*px,d);
		float stud = head*cover*near_view;
		tint = mix(tint,OUTPUT_IS_SRGB ? vec3(.71,.72,.73) : vec3(.46,.47,.49),stud);
		rm = mix(rm,vec2(.37,.74),stud);
		cavity = cover * (.35*reveal + .64*max(seat-head,keyway));
		slope -= sign(metres)*to_pin*head*cover*37.;
	} else {
		float rim = max(0.,margin.y);
		float sleeve = smoothstep(.035,.12,stock_size.x)*smoothstep(.18,.41,stock_size.y);
		float band = abs(rim-.037)-.009;
		float score = 1.-smoothstep(.001,.003+.29*px,abs(band));
		float wall = 1.-abs(face.y);
		cavity = wall*score*sleeve*.43;
		slope.y = sign(metres.y)*wall*(1.-smoothstep(.0,.006+.2*px,rim))*.46;
		// Shallow turning marks around the shaft collapse to an even
		// roughness instead of aliasing at a grazing view.
		float cut = sin(metres.y*TAU/.006) * (1.-smoothstep(.0009,.003,px));
		rm.x += wall * cut * .038;
	}
	if (service_data.x > 0.) {
		float height = (INV_VIEW_MATRIX * vec4(VERTEX,1.)).y - service_data.w;
		weather_finish(tint,rm,metres,height,dot(NORMAL,VIEW_MATRIX[1].xyz),
			clamp(2.*length(slope),0.,1.)*near_view,cavity*near_view,px,.71,false);
	}
	vec3 turn = mat3(axis_x,axis_y,axis_z) * slope;
	NORMAL = normalize(NORMAL + turn*near_view);
	ALBEDO = tint*(1.-cavity*near_view);
	METALLIC = rm.y;
	ROUGHNESS = rm.x + .06*(1.-near_view);
	AO = 1.-.25*cavity*near_view;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	finish_weights = vec3(.5,0.,0.);
	finish_axis = vec3(0.);
#endif
}
