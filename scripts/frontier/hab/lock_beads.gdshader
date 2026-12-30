shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform vec4 glass : source_color;
uniform float dew;
varying vec2 local;

void vertex() {
	local = VERTEX.xy-vec2(0.,.352);
}

void fragment() {
	// Millimetre drops pin to the moving pane, not the lock frame.
	vec2 region = abs(local);
	float edge = smoothstep(.124,.222,max(region.x,region.y));
	float pixel = length(fwidth(local));
	vec2 grid = local*86.;
	vec2 cell = floor(grid);
	vec3 h = fract(cell.xyx*vec3(.127,.173,.149));
	h += dot(h,h.zyx+27.91);
	h = fract(h.xzy*h.yzx);
	vec2 d = fract(grid)-.5+.53*(h.xy-.5);
	d.y *= .78;
	float size = .038+.185*h.z*h.z;
	float aa = clamp(pixel*46.,.012,.34);
	float drop = (1.-smoothstep(size-aa,size+aa,length(d)))*(1.-smoothstep(.002,.008,pixel));
	float damp = edge*dew;
	vec3 slope = TANGENT*d.x+BINORMAL*d.y;
	NORMAL = normalize(NORMAL+slope*drop*damp*2.8);
	ALBEDO = mix(glass.rgb,vec3(.61,.75,.76),damp*(.31+.45*drop));
	ROUGHNESS = .225+damp*(.31-.36*drop);
	SPECULAR = .32+.18*drop*damp;
	ALPHA = glass.a+damp*(.17+.33*drop);
}
