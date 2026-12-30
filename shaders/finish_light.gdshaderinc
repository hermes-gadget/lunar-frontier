// Forward+ opaque fabricated surfaces. Preserve the engine's image-based
// reflections. Evaluate direct light separately so the solar trace never
// touches the torch, work lamps, screen emission or the terrain return.
#include "res://shaders/solar_disc.gdshaderinc"
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
// Specular, clear finish, anisotropy. The normal map is already resolved
// by the renderer when the light function runs.
varying vec3 finish_weights;
varying vec3 finish_axis;

float fifth(float d) {
	float v=clamp(1.-d,0.,1.);
	return v*v*v*v*v;
}

float distribution(float a, float h) {
	float q=1.+h*h*(a*a-1.);
	return a*a/max(q*q,.000001);
}

void light() {
	float nl=dot(NORMAL,LIGHT);
	float nv=clamp(dot(NORMAL,VIEW),.0001,1.);
	float spec=finish_weights.x;
	vec3 f0=mix(vec3(.16*spec*spec),ALBEDO,METALLIC);
	bool bounced=LIGHT_IS_DIRECTIONAL && SPECULAR_AMOUNT<.001;
	if (lf_trace_eye.w>1.5 && LIGHT_IS_DIRECTIONAL && !bounced) {
		vec3 f=f0+(1.-f0)*fifth(nv);
		LocalRadiance local_light=local_radiance(INV_VIEW_MATRIX,INV_PROJECTION_MATRIX,
				VIEWPORT_SIZE,SCREEN_UV,FRAGCOORD.z,NORMAL,f,ROUGHNESS);
		DIFFUSE_LIGHT+=local_light.diffuse*(LIGHT_COLOR/PI);
		SPECULAR_LIGHT+=local_light.reflected*(LIGHT_COLOR/PI);
	}
	if (bounced) {
		// The apparent illuminated slope subtends a broad angle. Even
		// brushed alloy receives a soft band here, never a second Sun.
		float lobe=.5*(nl+sqrt(nl*nl+.046));
		float sheen=max(0.,dot(reflect(-VIEW,NORMAL),LIGHT));
		DIFFUSE_LIGHT+=LIGHT_COLOR*(lobe/PI);
		SPECULAR_LIGHT+=LIGHT_COLOR*f0*((.075+.59*sheen*sheen)*lobe/PI);
	} else if (LIGHT_IS_AREA) {
		vec3 flux=LIGHT_COLOR*ATTENUATION;
		DIFFUSE_LIGHT+=flux*LIGHT_AREA_DIFFUSE_MULTIPLIER;
		SPECULAR_LIGHT+=flux*LIGHT_AREA_SPECULAR_MULTIPLIER;
	} else if (nl>0.) {
		float beam=ATTENUATION;
		if (LIGHT_IS_DIRECTIONAL) beam=sun_disc(beam,INV_VIEW_MATRIX,VIEWPORT_SIZE,SCREEN_UV);
		if (beam>0.) {
			vec3 two=LIGHT+VIEW;
			vec3 m=two*inversesqrt(max(.000001,dot(two,two)));
			float hm=clamp(dot(NORMAL,m),0.,1.);
			float lm=clamp(dot(LIGHT,m),0.,1.);
			float edge=2.*lm*lm*ROUGHNESS-.5;
			float diffuse=(1.+edge*fifth(nv))*(1.+edge*fifth(nl));
			float a=max(.044,ROUGHNESS*ROUGHNESS);
			float d=distribution(a,hm);
			float brush=finish_weights.z;
			if (brush>.001) {
				vec3 t=finish_axis-NORMAL*dot(NORMAL,finish_axis);
				t*=inversesqrt(max(.0001,dot(t,t)));
				float spread=sqrt(max(.12,1.-.9*brush));
				float along=dot(m,t)*spread;
				float across=dot(m,cross(NORMAL,t))/spread;
				float q=along*along+across*across+hm*hm*a*a;
				d=mix(d,a*a/max(q*q,.000001),dot(t,t));
			}
			float vis=.5/max(.0001,nl*mix(nv,1.,a)+nv*mix(nl,1.,a));
			vec3 f=f0+(1.-f0)*fifth(lm);
			float coat=.25*finish_weights.y*(.04+.96*fifth(lm));
			vec3 glossy=f*d*vis*(1.-coat);
			if (coat>0.) glossy+=vec3(coat*distribution(.15,hm)*.5/(nl+nv));
			vec3 flux=LIGHT_COLOR*(beam*nl/PI);
			DIFFUSE_LIGHT+=flux*(diffuse*(1.-coat));
			SPECULAR_LIGHT+=flux*glossy*SPECULAR_AMOUNT;
		}
	}
}
#endif
