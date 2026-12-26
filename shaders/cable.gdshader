shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// 0 = isolated, 1 = connected with no local supply, 2 = energised.
// A standby lamp reports available bus power. No simulated flow direction.
uniform int circuit = 1;
const vec3 ICE = vec3(.055, .9, .79);
const vec3 AMBER = vec3(1., .264, .025);
const vec3 GASKET = vec3(.019, .024, .029);

float band(float d, float radius, float px) {
	return 1. - smoothstep(radius - px, radius + px, d);
}

void fragment() {
	float flag = UV2.y * 8.;
	float feature = floor(flag);
	float metal = clamp(UV2.x, 0., 1.);
	float rough = clamp(fract(flag), .15, .94);
	vec3 paint = COLOR.rgb;
	vec3 light = vec3(0.);
	bool live = circuit == 2;
	bool open = circuit == 0;
	vec3 signal_colour = open ? AMBER : ICE;
	if (feature >= 5.) {
		// Two woven tracer cords run the length of a jacket. UV.x is
		// circumferential fraction, UV.y is arc length in metres.
		float s = UV.y;
		float v = UV.x + .024 * sin(s * 2.1);
		float px = max(.001, fwidth(v));
		float py = max(.0001, fwidth(s));
		float strand = band(abs(fract(v + .51) - .5), .067, px);
		float pin = band(abs(fract(v - .026) - .5), .021, px);
		float stitch = band(abs(fract(v + .406) - .5), .012, px);
		paint = mix(paint, GASKET, max(strand, stitch));
		paint = mix(paint, vec3(.024, .192, .273), pin);
		// Suppress the close herringbone as soon as a pixel covers a rib.
		float grain = 1. - smoothstep(.0015, .0051, max(px * .3, py));
		if (grain > 0.) {
			float weft = sin(v * 131.947 + s * 453.) * sin(v * 131.947 - s * 453.);
			paint *= 1. + grain * weft * .224;
			rough += weft * .086 * grain;
		}
		// The carrier has a graphite boot and a durable ceramic ID ring.
		// An open lead shows spaced twin bands. A live lead has one wide strip.
		float d = abs(fract((s + .47) / 3.72) - .5) * 3.72;
		float shield = band(d, .117, py);
		float hoops = band(abs(d - .097), .006, py);
		float open_mark = band(abs(d - .054), .016, py);
		float bridge = band(d, .039, py);
		float marker = open ? open_mark : bridge;
		vec3 reflective = live ? vec3(.42, .75, .70) : open ? vec3(.94, .365, .067) : vec3(.39, .412, .428);
		paint = mix(paint, GASKET, shield);
		paint = mix(paint, vec3(.204, .24, .26), hoops);
		paint = mix(paint, reflective, marker);
		metal = mix(metal, .55, hoops);
		rough = mix(rough, .364, marker);
	} else if (feature >= 4.) {
		// A ring is visible from any bearing, including the back of the
		// contact block. A live collar reads as one bridge. Isolation
		// separates it into two bright bands with a graphite break.
		float d = abs(UV.y - .226);
		float py = max(.00048, fwidth(UV.y));
		float plate = band(d, .026, py);
		float lens = open ? band(abs(d - .017), .008, py) : band(d, .0195, py);
		vec3 body = open ? vec3(.83,.302,.047) : live ? vec3(.21,.67,.57) : vec3(.26,.295,.32);
		paint = mix(paint, GASKET, plate);
		paint = mix(paint, body, lens);
		light = (live || open) ? signal_colour * lens * .69 : vec3(0.);
	} else if (feature >= 1.) {
		bool strip = feature < 2.;
		bool blade = feature >= 2. && feature < 3.;
		bool dot = feature >= 3. && feature < 4.;
		bool lit = (strip && live) || (blade && open) || (dot && (open || live));
		// The closed knife is still physically present on an idle bus.
		paint = lit ? signal_colour * .67 : (circuit == 1 && !blade ? vec3(.23, .26, .28) : vec3(.009, .012, .014));
		light = lit ? signal_colour * 2.14 : vec3(0.);
	} else {
		// Fine turning marks on the ferrules, limited to near views.
		vec2 pixel = fwidth(UV);
		float fine = 1. - smoothstep(.0009, .0042, max(pixel.x, pixel.y));
		rough += .061 * metal * fine * sin(UV.y * 1340. + sin(UV.x * 146.));
	}
	if (OUTPUT_IS_SRGB) {
		paint = max(1.055 * pow(max(paint, vec3(0.)), vec3(.41666667)) - .055, vec3(0.));
	}
	ALBEDO = paint;
	EMISSION = light;
	ROUGHNESS = clamp(rough, .09, .99);
	METALLIC = metal;
}
