shader_type spatial;
render_mode specular_schlick_ggx;

// FairleadFrame carries two interleaved lamp circuits in one H8_Lamp
// surface. Its last two clear strips face +Z. The others face the aprons.
uniform bool rear_on;
uniform bool apron_on;
uniform float strip_z = 3.5;
varying flat float rear;

void vertex() {
	rear = step(strip_z, VERTEX.z);
}

void fragment() {
	bool lit = rear > 0.5 ? rear_on : apron_on;
	// Match the original linear H8_Lamp values and the parked lens glass.
	vec3 lens = vec3(1.0, 0.964686, 0.846873);
	ALBEDO = lit ? lens : vec3(0.061246, 0.078187, 0.097587);
	METALLIC = 0.03;
	ROUGHNESS = 0.24;
	EMISSION = lit ? lens * 3.5 : vec3(0.0);
}
