shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;

// Kestrel S6 pressure glazing. Each quad owns its own 0..1 secondary UV
// rectangle. The outer laminate meets the existing opaque pressure seals.
varying flat vec2 metres;

void vertex() {
	metres = abs(NORMAL.x) > .98 ? vec2(.941,.772) :
		(abs(NORMAL.z) > .88 ? vec2(1.60,1.098) : vec2(.79,1.098));
}

void fragment() {
	vec2 pane = metres * UV2;
	vec2 edge = min(pane, metres - pane);
	float seam = min(edge.x, edge.y);
	float footprint = clamp(fwidth(seam),.0005,.09);
	float lamina = 1. - smoothstep(.047 - footprint, .072 + footprint, seam);
	float band = 1. - smoothstep(.067, .213, pane.y);
	float shade = 1. - smoothstep(.10, .365, pane.y);

	// A ceramic stop at the head of each pane protects the bonded seal.
	// Resolve individual dots up close and fall back to area coverage at
	// distance. Pixel coverage avoids moire across the sloped front glass.
	vec2 pitch = pane / .014;
	float px = max(length(dFdx(pitch)),length(dFdy(pitch)));
	float r = .415 * band;
	float rim = clamp(.5 * px,.02,.6);
	float dots = 1. - smoothstep(r-rim, r+rim, length(fract(pitch) - vec2(.5)));
	dots = mix(dots * smoothstep(.0, .05, r), 3.141593*r*r, smoothstep(.22,.79,px));
	float ceramic = max(lamina,dots * .88);

	// Keep the pilot's view clear through the inner antireflective coat.
	float mu = clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.);
	float fresnel = (1. - mu) * (1. - mu);
	float base = FRONT_FACING ? .236 : .062;
	vec3 outer = mix(vec3(.044,.084,.123),vec3(.065,.151,.169),fresnel);
	vec3 tint = FRONT_FACING ? outer : vec3(.026,.065,.096);
	// Copper bus and a narrow return conductor embedded in the frit.
	// No extra pane, depth pass or overlay across the sight line.
	float wire = min(abs(seam-.036),abs(seam-.0435));
	float traces = 1.-smoothstep(.00069,.00172+.36*footprint,wire);
	traces *= 1.-smoothstep(.0016,.009,footprint);
	ALBEDO = mix(tint*(1.-.58*shade),vec3(.016,.026,.035),ceramic);
	ALBEDO = mix(ALBEDO,OUTPUT_IS_SRGB ? vec3(.76,.49,.29) : vec3(.54,.205,.068),traces);
	ROUGHNESS = mix(mix(.157,.49,ceramic),.32,traces);
	METALLIC = mix(.125,.73,traces);
	SPECULAR = FRONT_FACING ? .39 : .074;
	ALPHA = mix(base + (FRONT_FACING ? .36 : .218)*fresnel + .19*shade, .93, ceramic);
}
