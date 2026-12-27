// The Sun can pass behind a ridge outside the last directional cascade.
// Modulate that light alone. Sky fill and local sources stay in linear space.
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D drift : filter_linear, repeat_enable;
uniform vec3 sun_vector = vec3(.85,.1,.51);
uniform float cascade_range = -1.;
varying float occultation;
varying float grain_specular;

float elevation(vec2 xz) {
	return textureLod(relief, xz / 16004.0 + 0.5, 0.0).r
		+ textureLod(drift,(xz+.5)/1024.,0.).r;
}

float sun_blocked(vec3 p, vec3 observer) {
	if (cascade_range < 0.) return 0.;
	float dist2 = dot(observer-p,observer-p);
	float near2 = cascade_range*cascade_range;
	if (dist2 < near2*.51) return 0.;
	float amount = 0.;
	float t = 138.;
	for (int i=0; i<20; i++) {
		vec3 sample_point = p + t*sun_vector;
		float rise = elevation(sample_point.xz) - sample_point.y;
		amount = max(amount, smoothstep(-.00463,.00463,rise/t));
		t *= 1.21;
	}
	// Overlap with the last cascade, where receiving light is already
	// blocked. The Sun must stay hidden all the way through its fade.
	return cascade_range>0. ? amount*smoothstep(near2*.51,near2*.75,dist2) : amount;
}

float schlick_fifth(float cosine) {
	float f=clamp(1.-cosine,0.,1.);
	return f*f*f*f*f;
}

void light() {
	float incident = max(dot(NORMAL,LIGHT),0.);
	float masking = LIGHT_IS_DIRECTIONAL ? 1.-occultation : 1.;
	float through = ATTENUATION*masking*incident;
	if (through>0.) {
		float facing=max(dot(NORMAL,VIEW),.0001);
		vec3 mid=normalize(LIGHT+VIEW);
		float alignment=max(0.,dot(mid,LIGHT));
		float h=clamp(dot(NORMAL,mid),0.,1.);
		vec3 irradiance=LIGHT_COLOR*(through/PI);
		// Diffuse backscatter at grazing angles and a broad GGX lobe.
		float edge=2.*alignment*alignment*ROUGHNESS-.5;
		float burley=(1.+edge*schlick_fifth(facing))*(1.+edge*schlick_fifth(incident));
		DIFFUSE_LIGHT+=irradiance*((1.-METALLIC)*burley);
		float alpha=ROUGHNESS*ROUGHNESS;
		float width=alpha*alpha;
		float denom=1.+h*h*(width-1.);
		float ggx=width/max(denom*denom,.00001);
		float masking_v=incident*mix(facing,1.,alpha);
		float masking_l=facing*mix(incident,1.,alpha);
		float visibility=.5/max(.0001,masking_v+masking_l);
		vec3 f0=mix(vec3(.16*grain_specular*grain_specular),ALBEDO,METALLIC);
		vec3 fresnel=mix(f0,vec3(1.),schlick_fifth(alignment));
		SPECULAR_LIGHT+=irradiance*fresnel*(SPECULAR_AMOUNT*ggx*visibility);
	}
}
