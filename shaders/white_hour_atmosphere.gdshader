shader_type canvas_item;

uniform float white_hour : hint_range(0.0, 1.0) = 1.0;
uniform float mist_strength : hint_range(0.0, 1.0) = 0.24;
uniform float eco_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float r2 = dot(uv - vec2(0.5), uv - vec2(0.5));
	float vig = smoothstep(0.18, 0.72, r2);

	if (eco_mode > 0.5) {
		vec3 tint = mix(vec3(0.95, 0.88, 0.78), vec3(0.10, 0.18, 0.34), white_hour);
		COLOR = vec4(tint, vig * (0.10 + 0.12 * white_hour));
	} else {
		float t = TIME * 0.14;
		float w1 = sin(uv.x * 5.2 + t + sin(uv.y * 3.4 - t * 0.7));
		float w2 = cos(uv.y * 6.8 - t * 0.85 + cos(uv.x * 4.1 + t * 0.6));
		float mist = clamp((w1 * 0.5 + w2 * 0.5) * 0.5 + 0.5, 0.0, 1.0);
		float band = smoothstep(0.32, 0.88, mist) * smoothstep(0.05, 0.92, uv.y);

		vec3 night_col = vec3(0.24, 0.44, 0.76);
		vec3 day_col = vec3(0.98, 0.86, 0.68);
		vec3 tint = mix(day_col, night_col, white_hour);

		float breath = 0.85 + 0.15 * sin(TIME * 1.1);
		float alpha = (band * mist_strength * (0.35 + 0.65 * white_hour) + vig * (0.08 + 0.14 * white_hour)) * breath;
		COLOR = vec4(tint, clamp(alpha, 0.0, 0.36));
	}
}
