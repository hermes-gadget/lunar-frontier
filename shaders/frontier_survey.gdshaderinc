// Highlight real exposed mineral silhouettes. Depth testing still hides buried
// portions and terrain in front of the return. Plain scenery uses another shader.
uniform vec4 survey_target = vec4(0.0);
uniform float survey_gain = 0.0;
vec3 survey_rim(vec3 world, vec3 normal_view, vec3 eye) {
	if (survey_gain <= 0.0) return vec3(0.0);
	float edge = abs(dot(normalize(normal_view), eye));
	float weight = 1.0 - smoothstep(0.17, 0.53, edge);
	float range = 1.0 - smoothstep(survey_target.w, survey_target.w + 0.45, distance(world, survey_target.xyz));
	return vec3(0.16, 1.0, 0.78) * (0.055 + 1.8 * weight) * survey_gain * range;
}
