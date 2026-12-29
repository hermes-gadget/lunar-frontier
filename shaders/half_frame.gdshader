shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The two scene buffers never contain the HUD. Flow is at internal 3D
// resolution, in normalised viewport coordinates, from current to previous.
uniform sampler2D earlier : filter_linear, repeat_disable;
uniform sampler2D flow_map : filter_nearest, repeat_disable;

void fragment() {
	vec4 step_data=textureLod(flow_map,UV,0.);
	vec2 delta=step_data.xy*.5;
	vec3 next=textureLod(TEXTURE,UV-delta,0.).rgb;
	vec3 prev=textureLod(earlier,UV+delta,0.).rgb;
	// At a disocclusion use only the frame that saw the background.
	// Where both depths match, reject old glints or changed illumination.
	float keep=step_data.z;
	// Preserve fractional coverage at a newly resolved silhouette.
	if (step_data.w>.5 && keep<.99) keep*=1.-smoothstep(.18,.45,length(next-prev));
	COLOR=vec4(mix(next,prev,keep),1.);
}
