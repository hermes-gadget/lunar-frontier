shader_type spatial;
// Only the name panels in art/tanker/insignia.py and
// art/coupler/inscriptions.py change on the contract carrier.
uniform sampler2D labels : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D freight : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool coupling;
varying vec2 panel;
varying float replace_name;

void vertex() {
	vec4 plate = coupling ? vec4(12., 841., 505., 76.) : vec4(1032., 16., 990., 157.);
	vec2 xy = UV * (coupling ? 1024. : 2048.) - plate.xy;
	panel = xy / plate.zw;
	replace_name = float(all(greaterThanEqual(xy, vec2(-1.))) && all(lessThanEqual(xy, plate.zw + 1.)));
}

void fragment() {
	vec4 ink = texture(labels, UV);
	if (replace_name > 0.5) {
		ink = texture(freight, panel);
		if (coupling) {
			ink = vec4(mix(vec3(.012, .021, .028), vec3(.94, .94, .8), ink.a), 1.);
		}
	}
	ALBEDO = ink.rgb;
	ALPHA = ink.a;
	ALPHA_SCISSOR_THRESHOLD = .48;
	METALLIC = .04;
	ROUGHNESS = .5;
}
