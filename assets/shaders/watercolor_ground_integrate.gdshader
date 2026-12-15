shader_type canvas_item;

// Unified Ink-and-Watercolor Sprite Ground Integration Shader
// Softens harsh digital blacks into warm sepia watercolor ink, integrates per-scene ambient light,
// adds subtle bottom-up floor bounce light on boots/legs, and unifies sprites into painted backdrops.

uniform vec3 ambient_tint : source_color = vec3(1.02, 0.98, 0.92);
uniform vec3 ground_bounce_color : source_color = vec3(0.95, 0.86, 0.72);
uniform float ground_bounce_strength : hint_range(0.0, 0.45) = 0.16;
uniform vec3 ink_lift_color : source_color = vec3(0.16, 0.11, 0.08);
uniform float ink_lift_strength : hint_range(0.0, 0.35) = 0.14;
uniform float frame_v_count = 4.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}
	vec3 col = tex.rgb;

	// 1. Lift pure digital blacks gently into warm watercolor sepia ink
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float dark_mask = smoothstep(0.32, 0.02, luma);
	col = mix(col, max(col, ink_lift_color), dark_mask * ink_lift_strength);

	// 2. Apply scene's ambient sunlight / hearth firelight color grade
	col *= ambient_tint;

	// 3. Bottom-up warm cobblestone / wood floor bounce light on boots and lower hem
	float local_v = fract(UV.y * frame_v_count);
	float foot_band = smoothstep(0.68, 0.98, local_v);
	col = mix(col, col * 0.72 + ground_bounce_color * 0.34, foot_band * ground_bounce_strength);

	COLOR = vec4(col, tex.a) * COLOR;
}
