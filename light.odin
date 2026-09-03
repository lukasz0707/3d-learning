package main

import "core:math"
Light :: struct {
	direction: Vec3,
}

light_apply_intensity :: proc(original_color: Color, percentage_factor: f32) -> Color {
	// Unpack 8-bit channels and extract alpha directly
	a := u32(original_color) & 0xFF000000
	r_channel := f32((u32(original_color) >> 16) & 0xFF)
	g_channel := f32((u32(original_color) >> 8) & 0xFF)
	b_channel := f32(u32(original_color) & 0xFF)
	// Scale components and clamp between 0 and 255
	r_scaled := u32(math.clamp(r_channel * percentage_factor, 0.0, 255.0))
	g_scaled := u32(math.clamp(g_channel * percentage_factor, 0.0, 255.0))
	b_scaled := u32(math.clamp(b_channel * percentage_factor, 0.0, 255.0))

	// Recombine into a single packed integer
	new_color := a | (r_scaled << 16) | (g_scaled << 8) | b_scaled
	return Color(new_color)
}
