// Signed distance across a mineral ribbon, in metres. Subtract the filtered
// edges so a seam narrower than a pixel keeps its share of the radiance.
float afterlight_ribbon(float d, float radius, float footprint) {
	float blur = max(.62*radius,.68*footprint);
	return smoothstep(-blur,blur,d+radius) - smoothstep(-blur,blur,d-radius);
}

vec3 afterlight(vec3 p, vec3 normal, float field, sampler2D broken) {
	// Breccia B holds the individual clasts, A the open joints. Blend the
	// same ten-metre projections as the wall, including the underside.
	vec3 w = normal*normal;
	w *= w;
	w /= max(.001,w.x+w.y+w.z);
	vec3 uv = p*.1;
	vec2 rock = texture(broken,uv.zy).ba*w.x
			  + texture(broken,uv.xz).ba*w.y
			  + texture(broken,uv.xy).ba*w.z;
	float joint = 1.-smoothstep(.46,.87,rock.y);
	float chip = rock.x-.523;

	// Two oblique cuts through the same stone. Broad plate movement tips
	// the bed, fine displaced shards roughen just the last few millimetres.
	vec2 tilt = vec2(p.x+.38*p.y-.57*p.z,p.z+.76*p.y+.23*p.x);
	// Mip 4 isolates decimetre-scale slip in the 2048 px tile.
	vec2 span = fwidth(tilt)*(.081*2048.);
	float plate = textureLod(broken,tilt*.081,log2(max(16.,max(span.x,span.y)))).b;
	float grit = texture(broken,vec2(p.z-.61*p.x,p.y+.34*p.x)*.267).b;
	float step_fault = abs(fract(dot(p,vec3(.274,-.105,.196)))-.5);
	// One folded bed can expose several dislocated lenses. Keep the
	// faults in world space as the pilot moves along the tube.
	float fold = sin(dot(p,vec3(.33,-.15,-.42))+3.1*(plate-.523));
	float height = dot(p,vec3(.21,1.,.33)) + .68*step_fault + .51*fold
				 + 1.03*(plate-.523) + .14*chip + .061*(grit-.523);
	float layer = floor(height/1.76+.5);
	// Irregular intervals and pinched ends. A small distance remains
	// between the edge of each fault and the next change of index.
	float offset = .5*sin(2.39996*layer+.41);
	float axis = dot(p,vec3(-.83,.17,.57));
	float shift = sin(axis+2.6*layer);
	float d = height - 1.76*layer - .56*offset - .18*shift;
	float footprint = max(.002,fwidth(height)+.18*fwidth(axis));

	// A branch opens along the shear and pinches out in the next slab.
	float crosscut = dot(p,vec3(.165,.076,-.293)) + .35*chip;
	float spread = fract(crosscut+.57*layer)-.5;
	float split = spread*(offset<0. ? -1. : 1.);
	float fork = afterlight_ribbon(d-split,.011+.008*joint,
					footprint+fwidth(crosscut)) * (1.-smoothstep(.08,.266,abs(spread)));

	float richness = smoothstep(.392,.619,grit+.58*chip+.23*(plate-.523));
	float pocket = smoothstep(.556,.72,rock.x+.45*(grit-.523)+.085*joint);
	float radius = .009+.021*richness+.019*joint+.014*pocket;
	float core = afterlight_ribbon(d,radius,footprint);
	float halo = afterlight_ribbon(d,.087+.055*richness,footprint);
	float bank = 1.-smoothstep(.058,.37,abs(d));
	float splinters = bank*joint*joint*(.24+.76*richness);
	float inclusions = pocket*max(core,.72*halo+.28*fork);
	float stain = halo*(.012+.044*richness)+bank*(.003+.012*joint);

	// Keep dark gaps in the rock. Only quartz lenses and newly exposed
	// fracture tips approach white, with the host mineral a deeper green.
	float fibre = (.061+.57*richness+.42*joint)*core + (.045+.28*richness)*fork;
	float pocket_end = smoothstep(-.56,.63,sin(dot(p,vec3(.65,-.13,-.48))+3.26*layer)
						+ .54*shift+1.83*(plate-.523));
	float radiance = field*(.77*stain+fibre+.76*splinters+.89*inclusions)*(.16+1.02*pocket_end);
	vec3 tint = mix(vec3(.125,.84,.86),vec3(.76,1.,.91),
					clamp(.14*richness+.71*inclusions+.51*joint,0.,1.));
	return tint*min(radiance,1.65);
}
