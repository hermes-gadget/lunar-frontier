shader_type spatial;
// Traverse gives every jacket two identification patches across three
// columns. Preserve the original UVs on the leg and equipment pockets.
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tape : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 badge;
uniform vec2 atlas = vec2(3., 11.);
void fragment() {
	vec2 uv = UV;
	vec4 dye;
	if (uv.y < 0.21) {
		float u = (fract(uv.x * 3.) - .01758) / .9492;
		float y = uv.y > .11 ? 143. + (uv.y - .12402) * (92. / .07568)
			: 6. + (uv.y - .004395) * (122. / .103515);
		dye = texture(tape, (badge + vec2((10. + 364. * u) / 384., y / 242.)) / atlas);
	} else {
		dye = texture(cloth, uv);
	}
	if (dye.a < .47) { discard; }
	ALBEDO = dye.rgb;
	ROUGHNESS = .72;
	METALLIC = .04;
}
