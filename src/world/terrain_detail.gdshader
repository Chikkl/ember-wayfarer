shader_type canvas_item;
render_mode unshaded;

// The weight texture has exactly the same lattice/UVs as the baked base.
// Global world coordinates avoid restarting the detail at chunk boundaries.
uniform sampler2D biome_weights : filter_linear, repeat_disable;
uniform sampler2D meadow_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D woodland_detail : filter_linear_mipmap, repeat_enable;
uniform vec3 meadow_mean;
uniform vec3 woodland_mean;
uniform float period_px = 384.0;
uniform float detail_strength = 0.65;
varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec3 base = texture(TEXTURE, UV).rgb;
	vec2 weights = texture(biome_weights, UV).rg;
	vec2 global_uv = world_point / period_px;
	vec3 meadow = texture(meadow_detail, global_uv).rgb - meadow_mean;
	vec3 woodland = texture(woodland_detail, global_uv + vec2(103.0, 59.0) / period_px).rgb - woodland_mean;
	// Stone and heath do not receive their own textures in this prototype.
	// Their mixed meadow/forest membership still gives a soft transition.
	vec3 detail = meadow * weights.x + woodland * weights.y;
	COLOR = vec4(clamp(base + detail * detail_strength, 0.0, 1.0), 1.0);
}
