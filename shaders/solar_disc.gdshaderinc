// The expedition owns a single presentation camera. Ignore the root
// lens's trace on reflection captures, the rear camera and downlinks.
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
global uniform vec4 lf_trace_eye;
global uniform vec3 lf_trace_axis;
global uniform sampler2D lf_trace_clear : hint_default_white, filter_nearest, repeat_disable;

float sun_disc(float visibility, mat4 eye, vec2 extent, vec2 uv) {
	if (lf_trace_eye.w>0. && distance(eye[3].xyz,lf_trace_eye.xyz)<1.25
			&& dot(eye[2].xyz,lf_trace_axis)>.985
			&& all(equal(ivec2(extent),textureSize(lf_trace_clear,0)))) {
		// A caster crossing the edge of a cascade may affect both
		// estimates. Never attenuate the same penumbra twice.
		return min(visibility,textureLod(lf_trace_clear,uv,0.).r);
	}
	return visibility;
}

global uniform sampler2D lf_trace_return : hint_default_black, filter_nearest, repeat_disable;

struct LocalRadiance {
	vec3 diffuse;
	vec3 reflected;
};

vec3 guide_normal(float code) {
	vec2 e = vec2(mod(code,32.),floor(code/32.))*(2./31.)-1.;
	vec3 n = vec3(e,1.-abs(e.x)-abs(e.y));
	float t = max(0.,-n.z);
	n.xy += mix(vec2(t),vec2(-t),greaterThanEqual(n.xy,vec2(0.)));
	return normalize(n);
}

// Bilateral reconstruction in the actual receiver's shading pass. The
// two alphas are range and geometric normal. Never share a radiance tap
// across an unrelated wall, equipment silhouette or steep normal break.
LocalRadiance local_radiance(mat4 eye, mat4 inverse_clip, vec2 extent, vec2 uv,
		float z, vec3 n, vec3 fresnel, float width) {
	LocalRadiance result = LocalRadiance(vec3(0.),vec3(0.));
	if (distance(eye[3].xyz,lf_trace_eye.xyz)>=1.25 || dot(eye[2].xyz,lf_trace_axis)<=.985
			|| any(notEqual(ivec2(extent),textureSize(lf_trace_clear,0)))) return result;
	ivec2 size = textureSize(lf_trace_return,0);
	if (size.x<2) return result;
	size.x /= 2;
	vec4 view = inverse_clip*vec4(uv*2.-1.,z,1.);
	float d = length(view.xyz)/max(.0000001,view.w);
	if (d>=28.) return result;
	vec3 normal = mat3(eye)*n;
	vec2 cell = uv*vec2(size)-.5;
	float sum = 0.;
	for (int i=0;i<4;i++) {
		ivec2 tap = ivec2(floor(cell))+ivec2(i%2,i/2);
		ivec2 at = clamp(tap,ivec2(0),size-ivec2(1));
		vec4 soil = texelFetch(lf_trace_return,at,0);
		vec4 image = texelFetch(lf_trace_return,at+ivec2(size.x,0),0);
		float offset = abs(d-soil.a)/(.006+.012*d);
		float cosine = dot(normal,guide_normal(image.a));
		vec2 delta = cell-vec2(tap);
		float w = exp(-1.45*dot(delta,delta)-.75*offset*offset)*smoothstep(.65,.97,cosine);
		result.diffuse += w*soil.rgb;
		result.reflected += w*image.rgb;
		sum += w;
	}
	// Suppress isolated samples and account for the existing low-frequency
	// sky return. Smooth materials admit more directional radiance.
	float scale = 1./max(.55,sum);
	result.diffuse *= .56*scale;
	result.reflected *= fresnel*((1.-smoothstep(.12,.68,width))*.82*scale);
	return result;
}
#endif
