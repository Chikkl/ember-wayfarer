shader_type canvas_item;
render_mode unshaded;

// The base and organic patches read one shared, globally aligned weight grid.
uniform sampler2D biome_weights : filter_linear, repeat_disable;
uniform sampler2D meadow_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D heath_detail : filter_linear_mipmap, repeat_enable;
uniform vec3 meadow_mean;
uniform vec3 forest_mean;
uniform vec3 stone_mean;
uniform vec3 heath_mean;
uniform vec2 forest_phase;
uniform vec2 stone_phase;
uniform vec2 heath_phase;
uniform float period_px = 192.0;
uniform float detail_strength = 0.66;
varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec3 base = texture(TEXTURE, UV).rgb;
	vec4 weights = texture(biome_weights, UV);
	vec2 global_uv = world_point / period_px;
	vec3 meadow = texture(meadow_detail, global_uv).rgb - meadow_mean;
	vec3 forest = texture(forest_detail, global_uv + forest_phase / period_px).rgb - forest_mean;
	vec3 stone = texture(stone_detail, global_uv + stone_phase / period_px).rgb - stone_mean;
	vec3 heath = texture(heath_detail, global_uv + heath_phase / period_px).rgb - heath_mean;
	vec3 detail = meadow * weights.x + forest * weights.y
		+ stone * weights.z + heath * weights.w;
	COLOR = vec4(clamp(base + detail * detail_strength, 0.0, 1.0), 1.0);
}
