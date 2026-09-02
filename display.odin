package main

import "core:log"
import "core:math"
import "core:slice"
import "vendor:sdl2"

FPS :: 120
FRAME_TARGET_TIME :: 1000 / FPS //ms

// only used inside setup()
initialize_window :: proc(game_state: ^Game_State) {
	if (sdl2.Init(sdl2.INIT_EVERYTHING)) != 0 {
		log.panicf("error initializing sdl2: %v", sdl2.GetError())
	}
	display_mode := sdl2.DisplayMode{}
	sdl2.GetCurrentDisplayMode(0, &display_mode)

	game_state.window_width = display_mode.w
	game_state.window_height = display_mode.h

	window := sdl2.CreateWindow(
		nil,
		sdl2.WINDOWPOS_CENTERED,
		sdl2.WINDOWPOS_CENTERED,
		game_state.window_width,
		game_state.window_height,
		sdl2.WINDOW_FULLSCREEN,
	)
	if window == nil {
		log.panicf("error creating window: %v", sdl2.GetError())
	}
	renderer := sdl2.CreateRenderer(window, -1, {.ACCELERATED})
	if renderer == nil {
		log.panicf("error creating renderer: %v", sdl2.GetError())
	}
	game_state.window = window
	game_state.renderer = renderer
	// sdl2.SetWindowFullscreen(window, {.FULLSCREEN})
}

// AARRGGBB
Color :: u32

Color_Buffer :: struct {
	width:  i32,
	height: i32,
	buffer: []Color,
}

color_buffer_create :: proc(game_state: ^Game_State) -> Color_Buffer {
	return Color_Buffer {
		width = game_state.window_width,
		height = game_state.window_height,
		buffer = make([]Color, game_state.window_width * game_state.window_height),
	}
}
color_buffer_destroy :: proc(color_buffer: ^Color_Buffer) {
	delete(color_buffer.buffer)
}
// Inline helper for 2D coordinate lookup

color_buffer_get_color :: #force_inline proc(color_buffer: ^Color_Buffer, x, y: i32) -> ^Color {
	return &color_buffer.buffer[y * color_buffer.width + x]
}

// clear color buffer with color
color_buffer_clear :: proc(game_state: ^Game_State, color: Color) {
	slice.fill(game_state.color_buffer.buffer, color)
}

color_buffer_render :: proc(game_state: ^Game_State) {
	sdl2.UpdateTexture(
		game_state.color_buffer_texture,
		nil,
		raw_data(game_state.color_buffer.buffer),
		i32(game_state.color_buffer.width * size_of(Color)),
	)
	sdl2.RenderCopy(game_state.renderer, game_state.color_buffer_texture, nil, nil)
}

draw_pixel :: #force_inline proc(game_state: ^Game_State, x, y: i32, color: Color) {
	color_buffer := game_state.color_buffer
	x_in_range := x >= 0 && x < color_buffer.width
	y_in_range := y >= 0 && y < color_buffer.height

	if x_in_range && y_in_range {
		color_buffer.buffer[y * color_buffer.width + x] = color
	}
}

draw_grid :: proc(game_state: ^Game_State) {
	for y := 0; y < int(game_state.window_height); y += 30 {
		for x := 0; x < int(game_state.window_width); x += 30 {
			game_state.color_buffer.buffer[int(game_state.window_width) * y + x] = 0xff333333
		}
	}
}

draw_triangle :: proc(game_state: ^Game_State, triangle: [3]Vec2, color: Color) {
	draw_line(
		game_state,
		i32(triangle[0].x),
		i32(triangle[0].y),
		i32(triangle[1].x),
		i32(triangle[1].y),
		color,
	)
	draw_line(
		game_state,
		i32(triangle[1].x),
		i32(triangle[1].y),
		i32(triangle[2].x),
		i32(triangle[2].y),
		color,
	)
	draw_line(
		game_state,
		i32(triangle[2].x),
		i32(triangle[2].y),
		i32(triangle[0].x),
		i32(triangle[0].y),
		color,
	)
}

_fill_flat_bottom_triangle :: proc(
	game_state: ^Game_State,
	x0, y0, x1, y1, x2, y2: i32,
	color: Color,
) {
	dy1 := f32(y1 - y0)
	dy2 := f32(y2 - y0)
	if dy1 == 0 || dy2 == 0 do return

	inv_slope_1 := f32(x1 - x0) / dy1
	inv_slope_2 := f32(x2 - x0) / dy2

	x_start := f32(x0)
	x_end := f32(x0)

	for y := y0; y <= y2; y += 1 {
		draw_line(game_state, i32(x_start), y, i32(x_end), y, color)
		x_start += inv_slope_1
		x_end += inv_slope_2
	}
}

_fill_flat_top_triangle :: proc(
	game_state: ^Game_State,
	x0, y0, x1, y1, x2, y2: i32,
	color: Color,
) {
	dy1 := f32(y2 - y0)
	dy2 := f32(y2 - y1)
	if dy1 == 0 || dy2 == 0 do return

	inv_slope_1 := f32(x2 - x0) / dy1
	inv_slope_2 := f32(x2 - x1) / dy2

	x_start := f32(x2)
	x_end := f32(x2)

	for y := y2; y >= y0; y -= 1 {
		draw_line(game_state, i32(x_start), y, i32(x_end), y, color)
		x_start -= inv_slope_1
		x_end -= inv_slope_2
	}
}

draw_filled_triangle :: proc(game_state: ^Game_State, triangle: [3]Vec2, color: Color) {
	x0 := i32(triangle[0].x)
	y0 := i32(triangle[0].y)
	x1 := i32(triangle[1].x)
	y1 := i32(triangle[1].y)
	x2 := i32(triangle[2].x)
	y2 := i32(triangle[2].y)

	// Sort by Y ascending (y0 < y1 < y2)
	if y0 > y1 {
		y0, y1 = y1, y0
		x0, x1 = x1, x0
	}
	if y1 > y2 {
		y1, y2 = y2, y1
		x1, x2 = x2, x1
	}
	if y0 > y1 {
		y0, y1 = y1, y0
		x0, x1 = x1, x0
	}

	if y1 == y2 {
		_fill_flat_bottom_triangle(game_state, x0, y0, x1, y1, x2, y2, color)
	} else if y0 == y1 {
		_fill_flat_top_triangle(game_state, x0, y0, x1, y1, x2, y2, color)
	} else {
		my := y1
		mx := (((x2 - x0) * (y1 - y0)) / (y2 - y0)) + x0

		_fill_flat_bottom_triangle(game_state, x0, y0, x1, y1, mx, my, color)
		_fill_flat_top_triangle(game_state, x1, y1, mx, my, x2, y2, color)
	}
}

draw_rect :: proc(game_state: ^Game_State, x, y: i32, width, height: i32, color: Color) {
	buffer_w := game_state.window_width
	buffer_h := game_state.window_height

	// Clamp bounds to prevent drawing outside the screen
	start_x := max(0, x)
	start_y := max(0, y)
	end_x := min(buffer_w, x + width)
	end_y := min(buffer_h, y + height)

	for y := start_y; y < end_y; y += 1 {
		for x := start_x; x < end_x; x += 1 {
			draw_pixel(game_state, i32(x), i32(y), color)
		}
	}
}

draw_line :: proc(game_state: ^Game_State, x0, y0: i32, x1, y1: i32, color: Color) {
	delta_x := x1 - x0
	delta_y := y1 - y0
	delta_x_abs := math.abs(delta_x)
	delta_y_abs := math.abs(delta_y)
	longest_side_length: i32 = delta_x_abs >= delta_y_abs ? delta_x_abs : delta_y_abs

	x_increment := f32(delta_x) / f32(longest_side_length)
	y_increment := f32(delta_y) / f32(longest_side_length)

	current_x := f32(x0)
	current_y := f32(y0)
	for i in 0 ..= longest_side_length {
		draw_pixel(game_state, i32(math.round(current_x)), i32(math.round(current_y)), color)
		current_x += x_increment
		current_y += y_increment
	}
}
