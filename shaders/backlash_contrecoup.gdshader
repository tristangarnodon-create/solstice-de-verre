shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float time_slow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	vec2 center = uv - vec2(0.5);
	float dist = length(center);
	float vig = smoothstep(0.28, 0.85, dist);
	// Effet visuel Contrecoup (voile pâle + pulsation ambre/glace) + ralenti Heure Blanche
	vec3 backlash_col = mix(vec3(0.86, 0.88, 0.94), vec3(0.08, 0.10, 0.16), vig);
	float a = vig * intensity * 0.65 + intensity * 0.15;
	vec3 slow_col = vec3(0.45, 0.72, 0.95);
	float sa = vig * time_slow * 0.45;
	vec3 final_col = mix(backlash_col, slow_col, clamp(time_slow, 0.0, 1.0));
	COLOR = vec4(final_col, clamp(a + sa, 0.0, 0.78));
}
