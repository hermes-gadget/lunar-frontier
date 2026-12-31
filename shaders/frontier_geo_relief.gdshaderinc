// The Sun can pass behind a ridge outside the last directional cascade.
// Modulate that light alone. Sky fill and local sources stay in linear space.
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D drift : filter_linear, repeat_enable;
uniform sampler2D breccia : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_vector = vec3(.85,.1,.51);
uniform float cascade_range = -1.;
#include "res://shaders/solar_disc.gdshaderinc"
varying float occultation;
varying float grain_specular;
// Unperturbed surface in view space. The sun-facing area of a patch of
// powder is much more stable than the normal of a single grain.
varying vec3 grain_support;
// Visibility of broad indirect light. Unlike direct irradiance, reflected
// soil light is not tested by the directional shadow map.
varying float return_access;
// Hide the terrain return beneath cave roofs. Local lamps stay independent.
varying float sky_access;

float massif(vec2 xz) {
	return textureLod(relief, xz / 16004.0 + 0.5, 0.0).r;
}

float elevation(vec2 xz) {
	return massif(xz)
		+ textureLod(drift,(xz+.5)/1024.,0.).r;
}

// Half-angle of the 0.53 degree solar disc, in radians.
const float SOLAR_RADIUS = .004625;

float ridge_slope(vec3 p, float t) {
	vec3 q = p + t*sun_vector;
	// At 300 m the solar half-disc spans 1.39 m on the height field.
	// Keep the massif throughout and the one-metre drift layer nearby.
	float height = t < 300. ? elevation(q.xz) : massif(q.xz);
	return (height-q.y)/t;
}

float sun_blocked(vec3 p, vec3 observer) {
	if (cascade_range < 0.) return 0.;
	// Save the highest apparent ridge even when both neighbours clear
	// the disc. The 690 m bench crest lies between 641 m and 757 m.
	float peak = -1.;
	float best = 88.;
	float t = 88.;
	for (int i=0; i<28; i++) {
		float slope = ridge_slope(p,t);
		if (slope >= SOLAR_RADIUS) return 1.;
		if (slope > peak) {
			peak = slope;
			best = t;
		}
		t *= 1.18;
	}
	// Skip well clear sky. Otherwise halve the search on both sides of
	// the best sample, keeping the old maximum if neither improves it.
	if (peak < -.05) return 0.;
	float offset = .085*best;
	for (int i=0; i<4; i++) {
		float near_t = max(88.,best-offset);
		float far_t = best+offset;
		float a = ridge_slope(p,near_t);
		float b = ridge_slope(p,far_t);
		if (a > peak) {
			peak = a;
			best = near_t;
		}
		if (b > peak) {
			peak = b;
			best = far_t;
		}
		if (peak >= SOLAR_RADIUS) return 1.;
		offset *= .5;
	}
	return smoothstep(-SOLAR_RADIUS,SOLAR_RADIUS,peak);
}

// These are authored linear reflectances. Compatibility shades in the
// display colour space, including the products of procedural textures.
// Regional rock chemistry in survey metres. Broad overlapping ejection
// blankets leave Landing Bench in the unweathered central saddle. The
// same field colours the scree. It has no dependency on the active start.
vec4 lunar_provinces(vec2 p) {
	vec4 a = p.x - vec4(-4020.,3892.,3932.,-4212.);
	vec4 b = p.y - vec4(-3380.,-3300.,3680.,3812.);
	return vec4(1.) - smoothstep(vec4(0.68),vec4(1.), (a*a+b*b) / 13104400.);
}

vec3 parent_rock(vec4 field) {
	return vec3(1.)+vec3(.175,.143,.11)*field.x
		+vec3(-.091,.002,.077)*field.y
		+vec3(-.062,-.156,-.223)*field.z
		+vec3(-.227,-.211,-.145)*field.w;
}

vec3 albedo_for_target(vec3 linear) {
	if (!OUTPUT_IS_SRGB) return linear;
	linear=max(linear,vec3(0.));
	return mix(linear*12.92,1.055*pow(linear,vec3(1./2.4))-.055,step(vec3(.0031308),linear));
}

float schlick_fifth(float cosine) {
	float f=clamp(1.-cosine,0.,1.);
	return f*f*f*f*f;
}

// Each RG pair is a signed surface gradient in its own projection plane.
// Lift into world space before blending. Averaging R and G on their own
// would make a vertical chip catch light from the wrong direction.
vec3 fracture_weights(vec3 n) {
	vec3 w = n*n;
	w *= w;
	return w / max(.001, dot(w, vec3(1.)));
}

vec3 projected_slopes(vec2 x, vec2 y, vec2 z, vec3 w) {
	return vec3(0.,x.yx)*w.x + vec3(y.x,0.,y.y)*w.y + vec3(z,0.)*w.z;
}

vec2 fracture(vec3 p, vec3 w, out vec3 slope) {
	vec4 x = texture(breccia,p.zy);
	vec4 y = texture(breccia,p.xz);
	vec4 z = texture(breccia,p.xy);
	slope = projected_slopes(x.rg-.5,y.rg-.5,z.rg-.5,w);
	return x.ba*w.x + y.ba*w.y + z.ba*w.z;
}

vec3 tangent_slope(vec3 slope, vec3 n) {
	return slope - n*dot(slope,n);
}

// A MultiMesh may stretch each deposit differently. The node's normal
// matrix cannot account for every instance's scale. The authored bases
// are orthogonal, so divide out the squared column lengths before rotation.
vec3 deposit_normal(mat3 basis, vec3 n) {
	vec3 scale2 = vec3(dot(basis[0],basis[0]),dot(basis[1],basis[1]),dot(basis[2],basis[2]));
	return normalize(basis*(n/max(scale2,vec3(.000001))));
}

void light() {
	float slope = dot(NORMAL,LIGHT);
	float incident = max(slope,0.);
	// Only the broad return is diffuse-only. Its direction can coincide
	// with the Sun at the edge of a valley, so never compare their angles.
	bool reflected = LIGHT_IS_DIRECTIONAL && SPECULAR_AMOUNT<.001;
	float masking = LIGHT_IS_DIRECTIONAL ? 1.-occultation : 1.;
	float visibility_sun = ATTENUATION;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	if (LIGHT_IS_DIRECTIONAL && !reflected) {
		if (lf_trace_eye.w>1.5) {
			vec3 base=mix(vec3(.16*grain_specular*grain_specular),ALBEDO,METALLIC);
			vec3 f=base+(1.-base)*schlick_fifth(clamp(dot(NORMAL,VIEW),0.,1.));
			LocalRadiance local_light=local_radiance(INV_VIEW_MATRIX,INV_PROJECTION_MATRIX,
					VIEWPORT_SIZE,SCREEN_UV,FRAGCOORD.z,normalize(grain_support),f,ROUGHNESS);
			DIFFUSE_LIGHT+=local_light.diffuse*(LIGHT_COLOR/PI);
			SPECULAR_LIGHT+=local_light.reflected*(LIGHT_COLOR/PI);
		}
		visibility_sun = sun_disc(visibility_sun,INV_VIEW_MATRIX,VIEWPORT_SIZE,SCREEN_UV);
	}
#endif
	// On Compatibility a coarse PCF tap can already exceed the visible
	// sliver of Sun. min() would discard the filter until its very last
	// tap. Weight the visible disc by the local shadow coverage instead.
	// Keep overlapping PCSS and ray-traced penumbrae single on Forward+.
	float through = visibility_sun;
	if (LIGHT_IS_DIRECTIONAL) {
		through = OUTPUT_IS_SRGB ? visibility_sun*masking : min(visibility_sun,masking);
	}
	// Average the clamped cosine over a narrow range of grain slopes
	// near the terminator. Keep the actual visibility, nearby lamps and
	// specular normal. Compatibility loses more precision near black.
	float diffuse = incident;
	if (LIGHT_IS_DIRECTIONAL && !reflected && through>0.) {
		float bed = dot(grain_support,LIGHT);
		float detail = mix(.54,1.,smoothstep(.003,.225,abs(bed)));
		float x = mix(bed,slope,detail);
		float radius = OUTPUT_IS_SRGB ? .046 : .026;
		float rim = max(0.,radius-abs(x));
		diffuse = max(x,0.) + rim*rim*(.25/radius);
		diffuse *= smoothstep(-.125,-.017,bed);
	}
	if (reflected) {
		// Keep the directional gradient across fine grains and facets.
		// A broad Lambert lobe with a smooth terminator avoids a second
		// sharp shadow edge when the polar Sun itself is hidden.
		float broad = .5*(sqrt(slope*slope+.024)+slope);
		float wall = sky_access*return_access;
		// Both renderers reduce the accumulated diffuse lobe by the
		// metallic fraction after this function. Apply it only once.
		DIFFUSE_LIGHT += LIGHT_COLOR*(wall*broad/PI);
	} else if (through>0. && diffuse>0.) {
		float facing=max(dot(NORMAL,VIEW),.0001);
		vec3 sum=LIGHT+VIEW;
		vec3 mid=sum*inversesqrt(max(dot(sum,sum),.000001));
		float alignment=max(0.,dot(mid,LIGHT));
		float h=clamp(dot(NORMAL,mid),0.,1.);
		vec3 irradiance=LIGHT_COLOR*(through/PI);
		// Powder is a porous scattering medium. Blend the rough diffuse
		// lobe with a bounded Lommel-Seeliger term and a small opposition
		// surge. Keep metals, fresh glass and work lamps on regular PBR.
		float edge=2.*alignment*alignment*ROUGHNESS-.5;
		float burley=(1.+edge*schlick_fifth(facing))*(1.+edge*schlick_fifth(incident));
		float powder=smoothstep(.52,.88,ROUGHNESS)*(1.-METALLIC);
		if (LIGHT_IS_DIRECTIONAL) {
			float phase=clamp(dot(LIGHT,VIEW),-1.,1.);
			float backscatter=1.+.19*phase+.24/(1.+96.*(1.-phase));
			float grains=(.55+.40/(.22+incident+facing))*backscatter;
			burley=mix(burley,grains,powder*.87);
		}
		vec3 scatter=irradiance*(burley*diffuse);
#ifdef LF_MINERAL_FACETS
		// Preserve the hue of high-reflectance facets on a limited-range
		// target. Roll off all three channels by the same factor before
		// the blue and green channels both hit the buffer ceiling.
		if (OUTPUT_IS_SRGB && LIGHT_IS_DIRECTIONAL) {
			vec3 colour=scatter*ALBEDO*(1.-METALLIC);
			float peak=max(colour.x,max(colour.y,colour.z));
			float high=max(0.,peak-.53);
			scatter*=1.-high*high/((high+.34)*max(peak,.53));
		}
#endif
		DIFFUSE_LIGHT+=scatter;
		float alpha=ROUGHNESS*ROUGHNESS;
		float width=alpha*alpha;
		float denom=1.+h*h*(width-1.);
		float ggx=width/max(denom*denom,.00001);
		float masking_v=incident*mix(facing,1.,alpha);
		float masking_l=facing*mix(incident,1.,alpha);
		float visibility=.5/max(.0001,masking_v+masking_l);
		vec3 f0=mix(vec3(.16*grain_specular*grain_specular),ALBEDO,METALLIC);
		vec3 fresnel=mix(f0,vec3(1.),schlick_fifth(alignment));
		// A loose bed masks grazing reflections between grains.
		float horizon=mix(1.,smoothstep(.015,.22,min(facing,incident)),powder*.76);
		SPECULAR_LIGHT+=irradiance*fresnel*(SPECULAR_AMOUNT*ggx*visibility*horizon*min(incident,diffuse));
	}
}
