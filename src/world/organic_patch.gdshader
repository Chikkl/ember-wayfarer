shader_type canvas_item;
render_mode unshaded;

// This lattice is identical to the base terrain's global sample positions.
// It is local to each resident chunk, including both shared boundary samples.
uniform sampler2D biome_weights : filter_linear, repeat_disable;
uniform vec2 chunk_origin;
uniform float lattice_step = 16.0;
uniform float lattice_size = 33.0;
varying vec2 world_point;
varying vec4 patch_style;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	// Draw command modulate encodes one-hot RGB family flags, or black for
	// heath, with separate alpha opacity.
	// Keep them separate from the actual artist texture sampled in fragment().
	patch_style = COLOR;
}

void fragment() {
	vec2 field_uv = ((world_point - chunk_origin) / lattice_step + vec2(0.5)) / lattice_size;
	vec4 membership = texture(biome_weights, field_uv);
	float weight = dot(membership.rgb, patch_style.rgb)
		+ membership.a * (1.0 - dot(patch_style.rgb, vec3(1.0)));
	vec4 art = texture(TEXTURE, UV);
	COLOR = vec4(art.rgb, art.a * patch_style.a * clamp(weight, 0.0, 1.0));
}
