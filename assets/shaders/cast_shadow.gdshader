shader_type canvas_item;

// Clean uniform warm-sepia directional silhouette cast shadow (normal alpha blend — zero GPU box artifacts!)
uniform vec4 shadow_color = vec4(0.11, 0.07, 0.04, 0.44);
uniform float frame_v_count = 4.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float local_v = fract(UV.y * max(1.0, frame_v_count));
	// Stronger crisp shadow near boots (local_v -> 1.0), softer penumbra toward head (local_v -> 0.0)
	float fade = mix(0.42, 1.0, clamp(local_v, 0.0, 1.0));
	COLOR = vec4(shadow_color.rgb, tex.a * shadow_color.a * fade);
}
