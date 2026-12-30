shader_type canvas_item;
render_mode unshaded, blend_disabled;

// The two scene buffers never contain the HUD. Flow is at internal 3D
// resolution, in normalised viewport coordinates, from current to previous.
uniform sampler2D earlier : filter_linear, repeat_disable;
uniform sampler2D flow_map : filter_nearest, repeat_disable;
uniform mat3 to_before;
uniform mat3 to_after;

float margin_at(vec2 uv,vec2 size) {
	vec2 margin=min(uv,vec2(1.)-uv)*size;
	return min(margin.x,margin.y);
}

void fragment() {
	// Average rays in the camera's basis. Halfway between two projected
	// pixels is several pixels outside the true midpoint in a fast turn.
	// Sample the linear flow field at its native midpoint, keeping only
	// parallax and moving surfaces in the residual displacement.
	vec3 origin=to_before*vec3(UV,1.);
	vec3 destination=to_after*vec3(UV,1.);
	vec2 a=origin.xy/max(origin.z,.001);
	vec2 b=destination.xy/max(destination.z,.001);
	vec2 centre=(a+b)*.5;
	vec4 step_data=textureLod(flow_map,centre,0.);
	// A fixed foreground is at the same raster coordinate in both
	// exposures, not at the mean projection of the turning background.
	bool mounted=textureLod(flow_map,UV,0.).w<0.;
	if (mounted) {
		a=UV;
		b=UV;
		step_data=vec4(0.,0.,.5,1.);
	} else if (step_data.w<0.) {
		step_data=vec4(a-b,.5,1.);
	}
	vec2 residual=(step_data.xy-(a-b))*.5;
	float pixels=length(residual*vec2(textureSize(flow_map,0)));
	residual*=smoothstep(.24,.75,pixels);
	// The flow scatter rejects extreme velocities. Rotation remains
	// defined even where only one of the two endpoint views has colour.
	if (length(a-b)>.26 && length(step_data.xy)<.0001) residual=vec2(0.);
	vec2 pa=a+residual;
	vec2 pb=b-residual;
	vec3 next=textureLod(TEXTURE,pb,0.).rgb;
	vec3 prev=textureLod(earlier,pa,0.).rgb;
	// At a disocclusion use only the frame that saw the background.
	// Where both depths match, reject old glints or changed illumination.
	float keep=step_data.z;
	// Preserve fractional coverage at a newly resolved silhouette.
	if (step_data.w>.5 && keep<.99) keep*=1.-smoothstep(.18,.45,length(next-prev));
	// Sample footprints extend half a texel. Prefer the full footprint
	// when the other endpoint would only repeat the border of its image.
	vec2 size=vec2(textureSize(TEXTURE,0));
	float ma=margin_at(pa,size);
	float mb=margin_at(pb,size);
	if (min(ma,mb)<.499 && abs(ma-mb)>.001) keep=step(mb,ma);
	if (!mounted && ma>=.499 && mb>=.499) {
		// The background can be occluded by the hand in just one view.
		if (textureLod(flow_map,pa,0.).w<0.) keep=0.;
		else if (textureLod(flow_map,pb,0.).w<0.) keep=1.;
	}
	COLOR=vec4(mix(next,prev,keep),1.);
}
