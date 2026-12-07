shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform vec2 edge_curve;
uniform float center_bulge;
uniform bool animate_tracking = true;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
}

vec3 phosphor_light(vec3 color) {
	float peak = max(color.r, max(color.g, color.b));
	return color * smoothstep(0.28, 0.78, peak);
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	vec2 glass = centered * (1.0 + edge_curve * centered.yx * centered.yx);

	// Magnify the middle of the picture and return to the original scale at the glass edge.
	vec2 interior = max(1.0 - glass * glass, 0.0);
	float image_scale = 1.0 - center_bulge * interior.x * interior.y;
	vec2 curved = glass * image_scale;
	vec2 tube_uv = curved * 0.5 + 0.5;

	// Round the glass corners independently of the image curvature.
	vec2 tube_half_size = vec2(16.0 / 9.0, 1.0);
	float corner_radius = 0.035;
	vec2 corner = abs(glass) * tube_half_size - tube_half_size + corner_radius;
	float edge = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - corner_radius;
	float edge_width = max(fwidth(edge), 0.0001);
	float tube = 1.0 - smoothstep(-edge_width, edge_width, edge);

	float clock = animate_tracking ? TIME : 0.0;
	float tracking = 0.0;
	float tracking_noise = 0.0;
	float dropout = 0.0;
	if (animate_tracking) {
		float band_y = fract(clock * 0.13);
		float band = smoothstep(band_y - 0.05, band_y - 0.012, tube_uv.y);
		band *= 1.0 - smoothstep(band_y + 0.004, band_y + 0.023, tube_uv.y);
		float bottom = smoothstep(0.95, 1.0, tube_uv.y);
		float row = floor(tube_uv.y * 216.0);
		float frame = floor(clock * 20.0);
		float row_noise = grain(vec2(row, frame));
		float streak_x = 0.5 + grain(vec2(row + 37.0, frame));
		float streak = 1.0 - smoothstep(0.035, 0.16, abs(tube_uv.x - streak_x));
		tracking = 0.0004 * sin(tube_uv.y * 62.0 + clock * 3.1);
		tracking += (0.0045 * band + 0.0024 * bottom) * row_noise;
		tracking_noise = 0.035 * band + 0.018 * bottom;
		dropout = 0.075 * band * streak * smoothstep(0.36, 0.49, row_noise);
	}

	vec2 separation = vec2(0.00045 + 0.00050 * abs(curved.x), 0.0);
	vec2 tape_uv = tube_uv + vec2(tracking, 0.0);
	vec2 screen_min = 0.5 * TEXTURE_PIXEL_SIZE;
	vec2 screen_max = 1.0 - screen_min;
	vec2 source = clamp(tape_uv, screen_min, screen_max);
	vec2 red_uv = clamp(tape_uv + separation, screen_min, screen_max);
	vec2 blue_uv = clamp(tape_uv - separation, screen_min, screen_max);
	vec3 color = texture(TEXTURE, source).rgb;
	vec3 right_sample = texture(TEXTURE, red_uv).rgb;
	vec3 left_sample = texture(TEXTURE, blue_uv).rgb;
	color.r = mix(color.r, right_sample.r, 0.35);
	color.b = mix(color.b, left_sample.b, 0.35);

	// Let bright phosphors bleed into nearby pixels, including across scanlines.
	vec2 glow_x = vec2(1.75 * TEXTURE_PIXEL_SIZE.x, 0.0);
	vec2 glow_y = vec2(0.0, 1.75 * TEXTURE_PIXEL_SIZE.y);
	vec3 glow = phosphor_light(texture(TEXTURE, clamp(source + glow_x, screen_min, screen_max)).rgb);
	glow += phosphor_light(texture(TEXTURE, clamp(source - glow_x, screen_min, screen_max)).rgb);
	glow += phosphor_light(texture(TEXTURE, clamp(source + glow_y, screen_min, screen_max)).rgb);
	glow += phosphor_light(texture(TEXTURE, clamp(source - glow_y, screen_min, screen_max)).rgb);

	// Fade the scanlines and phosphor stripes before they alias at smaller viewport sizes.
	float brightness = dot(color, vec3(0.2126, 0.7152, 0.0722));
	float scan_phase = tube_uv.y * 216.0;
	float scan_strength = 1.0 - smoothstep(0.34, 0.54, fwidth(scan_phase));
	float beam_gap = 0.5 + 0.5 * cos(TAU * scan_phase);
	float scanline = 1.0 - mix(0.18, 0.07, brightness) * scan_strength * beam_gap * beam_gap;
	float phosphor_phase = tube_uv.x * 288.0;
	float phosphor_strength = 1.0 - smoothstep(0.25, 0.48, fwidth(phosphor_phase));
	vec3 phosphor = 1.0 + 0.05 * phosphor_strength * cos(TAU * (phosphor_phase + vec3(0.0, 0.3333, 0.6667)));
	float vignette = 1.0 - 0.08 * dot(centered * 0.72, centered * 0.72);
	vec2 grain_cell = floor(tube_uv * vec2(576.0, 324.0));
	float noise = grain(grain_cell + vec2(floor(clock * 22.0) * 37.0, 0.0));
	color = color * phosphor * scanline;
	color += 0.075 * glow * (1.0 - clamp(color, vec3(0.0), vec3(1.0)));
	float grain_amount = animate_tracking ? 0.018 + tracking_noise : 0.010;
	color = color * vignette + noise * grain_amount + dropout;
	COLOR = vec4(mix(vec3(0.009, 0.011, 0.018), color, tube), 1.0);
}
