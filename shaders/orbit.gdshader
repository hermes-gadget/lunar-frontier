shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

// All three authored surveys share metre coordinates, linear channels, north at the top.
uniform sampler2D highlands : filter_linear_mipmap, repeat_disable;
uniform sampler2D uplands : filter_linear_mipmap, repeat_disable;
uniform sampler2D terrace : filter_linear_mipmap, repeat_disable;
uniform sampler2D secondaries : filter_linear_mipmap, repeat_enable;
uniform sampler2D highlands_height : filter_linear, repeat_disable;
uniform sampler2D uplands_height : filter_linear, repeat_disable;
uniform sampler2D terrace_height : filter_linear, repeat_disable;
uniform sampler2D polar : filter_linear, repeat_disable;
// The distant ground uses gridded laser altimetry. Keep the local
// settlement and its crater neighbourhood on the authored height field.
uniform sampler2D polar_range_height : filter_linear, repeat_disable;
uniform sampler2D polar_range : filter_linear_mipmap, repeat_disable;
uniform sampler2D polar_cap_height : filter_linear, repeat_disable;
uniform sampler2D polar_cap : filter_linear_mipmap, repeat_disable;
uniform bool measured = false;
uniform bool live_region = false;
uniform float survey_radius = 3072.;
uniform float survey_span = 6145.;
uniform int shadow_samples = 17;
uniform float height_m = 110000.0;
uniform vec2 shell = vec2(136400.0,1.9);
uniform mat3 local_to_chart;
uniform vec3 chart_sun = vec3(.9435,.1461,.2975);

const float R = 1737400.0;
const vec2 AXIS = vec2(1.,0.);
varying vec3 chart_radial;
varying vec3 chart_view;

// Azimuthal equidistant coordinates at the Rook survey origin.
vec2 chart_point(vec3 p) {
	float s = max(length(p.xz),.0000001);
	return p.xz*(R*atan(s,p.y)/s);
}

float square_distance(vec2 p) {
	return max(abs(p.x),abs(p.y));
}

float boundary(vec2 p) {
	float a = max(.001,square_distance(p));
	float b = min(abs(p.x),abs(p.y))/a;
	return a*(1.+.2*b*b*b);
}

float measured_weight(float d) {
	if (!measured) return 0.;
	return smoothstep(12200.,36000.,d)*(1.-smoothstep(790000.,915000.,d));
}

float lola_height(vec2 p, float d) {
	float h = 0.;
	if (d < 100000.) h = textureLod(polar_range_height,.5+p/204800.,0.).r;
	if (d > 66000.) {
		float outer = textureLod(polar_cap_height,.5+p/1843200.,0.).r;
		h = mix(h,outer,smoothstep(66000.,100000.,d));
	}
	return h;
}

// Slopes were computed after projection, on exactly the same grid as
// the height that displaces the vertices and shadows the crater floors.
vec2 lola_slope(vec2 p, float d, float lod) {
	vec2 encoded = vec2(0.);
	if (d < 100000.) encoded = textureLod(polar_range,.5+p/204800.,max(0.,lod-8.64386)).rg;
	if (d > 66000.) {
		vec2 outer = textureLod(polar_cap,.5+p/1843200.,max(0.,lod-10.22882)).rg;
		encoded = mix(encoded,outer,smoothstep(66000.,100000.,d));
	}
	return (encoded*255.-128.)/160.;
}

vec4 decode_survey(vec4 encoded) {
	return vec4((encoded.rg - vec2(128.0/255.0))*1.52,encoded.b*(255.0/155.0),encoded.a);
}

// xy = east/south slope, z = reflectance, w = strength of fine relief.
// The broadest chart extends another 500 km beyond a 110 km high observer's
// horizon. Reflecting the very remote edge avoids an artificial straight wall.
vec4 survey(vec2 p, float lod, float d) {
	vec4 sample_m = vec4(0.);
	if (d > 86000.) {
		vec2 b = mod(.5+p/2359296.,2.);
		vec2 uv = 1.-abs(b-1.);
		sample_m = decode_survey(textureLod(highlands,uv,max(lod-9.58496,0.)));
		sample_m.xy *= sign(1.-b);
	}
	if (d > 7650. && d < 146000.) {
		vec4 valley = decode_survey(textureLod(uplands,.5+p/294912.,max(lod-7.16993,0.)));
		sample_m = mix(valley,sample_m,smoothstep(86000.,146000.,d));
	}
	if (d < 12200.) {
		vec4 pad = decode_survey(textureLod(terrace,.5+p/24576.,max(lod-4.,0.)));
		sample_m = mix(pad,sample_m,smoothstep(7650.,12200.,d));
	}
	float weight = measured_weight(d);
	if (weight > 0.) {
		vec2 grade = lola_slope(p,d,lod);
		sample_m.xy = mix(sample_m.xy,grade,weight);
		// Reflectance and sub-grid ejecta are still artist-authored.
		sample_m.z = mix(sample_m.z,1.,.46*weight);
		sample_m.w = mix(sample_m.w,.79,.75*weight);
	}
	return sample_m;
}

// Retain live earthworks during the climb, then hand over to the filtered
// regional chart before the one-metre field falls below the camera footprint.
float polar_weight(float d) {
	return (1.-smoothstep(.775*survey_radius,survey_radius,d))*(1.-smoothstep(1400.,7500.,height_m));
}

float local_height(vec2 p) {
	return textureLod(polar,.5+p/survey_span,0.).r;
}

// Height data stays in half precision with no mipchain. Even the strike point of
// a distant shadow uses the same receiver elevation as the blocker sample.
float mountain(vec2 p) {
	float d = boundary(p);
	float weight = measured_weight(d);
	if (weight>=1.) return lola_height(p,d);
	float h = 0.;
	if (d > 86000.) {
		vec2 uv = 1.-abs(mod(.5+p/2359296.,2.)-1.);
		h = textureLod(highlands_height,uv,0.).r;
	}
	if (d > 7650. && d < 146000.) {
		float valley = textureLod(uplands_height,.5+p/294912.,0.).r;
		h = mix(valley,h,smoothstep(86000.,146000.,d));
	}
	if (d < 12200.) {
		float pad = textureLod(terrace_height,.5+p/24576.,0.).r;
		h = mix(pad,h,smoothstep(7650.,12200.,d));
	}
	if (weight>0.) h = mix(h,lola_height(p,d),weight);
	d = square_distance(p);
	if (live_region && height_m < 7500. && d < survey_radius) {
		h = mix(h,local_height(p),polar_weight(d));
	}
	return h;
}

// Subsequent impacts below the survey grid. Each octave is anchored in metres,
// so the same secondary craters stay fixed as the eye crosses the charts.
vec3 ejecta(vec2 p, float lod, float cell, vec2 axis, vec2 offset) {
	mat2 turn = mat2(axis,vec2(-axis.y,axis.x));
	vec2 uv = turn*p/(1024.*cell) + offset;
	float level = max(0.,lod-log2(cell));
	vec4 extra = textureLod(secondaries,uv,level);
	vec2 slope = transpose(turn)*(extra.rg-vec2(128./255.))*.84;
	float tint = (extra.b-128./255.)*.49 + (extra.a-180./255.)*.12;
	return vec3(slope,tint);
}

void vertex() {
	// Log-spaced rings tighten around nadir, while the opposite edge is
	// safely beyond the limb, even for the highest peaks in the chart.
	float a = shell.x*(exp(VERTEX.y*shell.y)-1.)/R;
	vec3 radial = vec3(VERTEX.x*sin(a),cos(a),VERTEX.z*sin(a));
	chart_radial = local_to_chart*radial;
	float relief = mountain(chart_point(chart_radial));
	float half_sine = sin(.5*a);
	vec3 p = vec3(radial.x*(R+relief),relief*radial.y-height_m-2.*R*half_sine*half_sine,
			radial.z*(R+relief));

	// Lunar coordinates never enter the camera's world. Retain perspective W
	// exactly and put only the depth inside a thin reverse-Z band at infinity.
	// Camera near/far stay appropriate to the metre-scale foreground vehicles.
	vec4 eye = MODELVIEW_MATRIX*vec4(p,1.);
	chart_view = local_to_chart*(transpose(mat3(MODELVIEW_MATRIX))*(-eye.xyz));
	vec4 clip = PROJECTION_MATRIX*eye;
	clip.z = clip.w*(CLIP_SPACE_FAR + .00000055 + .000008*shell.x/(shell.x+max(-eye.z,0.)));
	POSITION = clip;
	VERTEX = p;
}

// Visibility to a finite solar disc. Trace towards the Sun on the chart
// tangent, allowing for the drop of the intervening ground on the sphere.
float shadow(vec2 p, float elevation, vec2 path, float slope, float cell, float pixel) {
	float run = max(2.,max(cell,pixel*.30));
	float factor = exp(log(111000./run)/float(shadow_samples-1));
	float visibility = 1.;
	for (int i = 0; i < 24; i++) {
		if (i >= shadow_samples) {
			break;
		}
		float ray = elevation + run*(slope + run*(.5/R));
		float clearance = ray-mountain(p+path*run);
		float radius = .00464*run + cell*.017 + pixel*.036;
		visibility = min(visibility,smoothstep(-radius,radius,clearance+.28*radius));
		if (visibility < .001) {
			break;
		}
		run *= factor;
	}
	return visibility;
}

void fragment() {
	vec3 u = normalize(chart_radial);
	vec3 v = normalize(chart_view);
	vec2 p = chart_point(u);
	float d = boundary(p);
	// Near the limb, one pixel can cover kilometres along the view and
	// only metres across it. Bound that anisotropy so the foreshortened
	// crater ridges do not flash between mip levels during a tracking cut.
	float dx = length(dFdx(p));
	float dy = length(dFdy(p));
	float major = max(dx,dy);
	float minor = max(min(dx,dy),major*.18);
	float footprint = clamp(sqrt(major*minor),1.,15000.);
	float lod = min(12.,log2(footprint)-.2);
	vec4 land = survey(p,lod,d);
	float near_edge = smoothstep(7650.,12200.,d);
	float wide_edge = smoothstep(86000.,146000.,d);
	float cell = mix(mix(16.,144.,near_edge),768.,wide_edge);
	cell = mix(cell,mix(400.,1200.,smoothstep(66000.,100000.,d)),measured_weight(d));
	d = square_distance(p);
	if (live_region && height_m < 7500. && d < survey_radius) {
		float span = clamp(.73*footprint,1.25,13.);
		float weight = polar_weight(d);
		vec2 grad = vec2(local_height(p+AXIS*span)-local_height(p-AXIS*span),
				local_height(p+AXIS.yx*span)-local_height(p-AXIS.yx*span))/(2.*span);
		land.xy = mix(land.xy,grad,weight);
		land.w = mix(land.w,.77,weight);
		cell = mix(cell,span*1.3,weight);
	}

	vec3 fine = vec3(0.);
	if (wide_edge > 0.) {
		fine += wide_edge*ejecta(p,lod,102.,vec2(.8,.6),vec2(.13,.31));
	}
	if (near_edge > 0. && lod < 10.) {
		fine += (1.-smoothstep(9.,10.,lod))*near_edge*.74*ejecta(p,lod,21.,vec2(-.28,.96),vec2(.74,.19));
	}
	if (lod < 7.5) {
		fine += (1.-smoothstep(6.5,7.5,lod))*.65*ejecta(p,lod,3.41,vec2(.384615,-.923077),vec2(.37,.89));
	}
	if (lod < 4.7) {
		fine += (1.-smoothstep(3.7,4.7,lod))*.46*ejecta(p,lod,.71,vec2(-.6,-.8),vec2(.81,.43));
	}
	land.xy += fine.xy*land.w;
	land.z *= 1.+fine.z*land.w;

	// Correct the chart gradient for arc length away from Rook. This keeps
	// distant rims facing the same Sun that lights the vehicles at the dock.
	float s = length(u.xz);
	vec2 along = s > .0000001 ? u.xz/s : AXIS;
	vec2 side = vec2(-along.y,along.x);
	float stretch = s > .0000001 ? atan(s,u.y)/s : 1.;
	vec3 radial = vec3(along.x*u.y,-s,along.y*u.y);
	vec3 lateral = vec3(side.x,0.,side.y);
	vec3 n = normalize(u-dot(land.xy,along)*radial-dot(land.xy,side)*stretch*lateral);
	float horizon = dot(u,chart_sun);
	float nl = max(0.,dot(n,chart_sun));
	float nv = max(.065,dot(n,v));
	float direct = 0.;
	if (horizon > -.058 && nl > 0.) {
		float visible = 1.;
		if (horizon < .65) {
			float reciprocal = inversesqrt(max(.001,1.-horizon*horizon));
			vec2 track = (dot(chart_sun,radial)*along+dot(chart_sun,lateral)*side*stretch)*reciprocal;
			visible = shadow(p,mountain(p),track,horizon*reciprocal,cell,footprint);
		}
		float phase = max(0.,.5+.5*dot(v,chart_sun));
		float scatter = .67+.48*phase+.32*pow(phase,20.);
		direct = visible*scatter*(.285*nl/(nl+nv)+.162*nl);
	}
	vec3 bounce = vec3(.0031,.0035,.00445)*smoothstep(-.28,.18,horizon);
	vec3 linear = land.z*(bounce + vec3(1.,.969,.939)*direct);
	// Compatibility writes unshaded colour directly into an sRGB target.
	if (OUTPUT_IS_SRGB) {
		linear = mix(linear*12.92,1.055*pow(linear,vec3(1./2.4))-.055,
				step(vec3(.0031308),linear));
	}
	ALBEDO = linear;
}
