package main

import "core:fmt"
import "core:log"
import "core:mem"
import "vendor:sdl2"

Camera :: struct {
	position:  Vec3,
	fov_angle: f32,
}

Render_Mode :: enum u8 {
	FILLED,
	SKELETON
}

Game_State :: struct {
	is_running:           bool,
	renderer:             ^sdl2.Renderer,
	window:               ^sdl2.Window,
	color_buffer:         Color_Buffer,
	color_buffer_texture: ^sdl2.Texture,
	window_width:         i32,
	window_height:        i32,
	camera:               Camera,
	previous_frame_time:  u32, //ms
	delta_time:           f32, //ms
	mesh:                 Mesh,
	triangles_to_render:  Triangles_To_Render,
	render_mode: Render_Mode
}


main :: proc() {

	// --- SETUP TRACKING ALLOCATOR ---
	when ODIN_DEBUG {
		context.logger = log.create_console_logger(lowest = .Debug)
		track: mem.Tracking_Allocator
		mem.tracking_allocator_init(&track, context.allocator)
		context.allocator = mem.tracking_allocator(&track)
		defer {
			if len(track.allocation_map) > 0 {
				log.errorf("=== %d MEMORY LEAKS DETECTED ===", len(track.allocation_map))
				for _, entry in track.allocation_map {
					log.errorf(
						"Leak at %v: %d bytes allocated here: %v",
						entry.memory,
						entry.size,
						entry.location,
					)
				}
			}
			if len(track.bad_free_array) > 0 {
				log.errorf("=== %d BAD FREES DETECTED ===", len(track.bad_free_array))
				for entry in track.bad_free_array {
					log.errorf("Bad free at %v: %v", entry.memory, entry.location)
				}
			}
			mem.tracking_allocator_destroy(&track)
		}
	}

	game_state := Game_State{}
	setup(&game_state)
	defer setup_destroy(&game_state)

	for game_state.is_running {
		create_arenas(&game_state)
		fps_delay_and_calculate_delta(&game_state)
		process_input(&game_state)
		update(&game_state)
		render(&game_state)

		// Free all temporary allocations(arenas)
		free_all(context.temp_allocator)
	}
}


setup :: proc(game_state: ^Game_State) {
	game_state.is_running = true
	game_state.render_mode = .FILLED
	game_state.camera = Camera {
		fov_angle = 640,
		position  = {0, 0, 0},
	}
	initialize_window(game_state)
	game_state.color_buffer = color_buffer_create(game_state)

	game_state.color_buffer_texture = sdl2.CreateTexture(
		game_state.renderer,
		.ARGB8888,
		.STREAMING,
		game_state.window_width,
		game_state.window_height,
	)

	game_state.previous_frame_time = sdl2.GetTicks()
}

setup_destroy :: proc(game_state: ^Game_State) {
	sdl2.DestroyTexture(game_state.color_buffer_texture)
	color_buffer_destroy(&game_state.color_buffer)
	sdl2.DestroyRenderer(game_state.renderer)
	sdl2.DestroyWindow(game_state.window)
	sdl2.Quit()
}

fps_delay_and_calculate_delta :: proc(game_state: ^Game_State) {
	time_to_wait := i32(game_state.previous_frame_time + FRAME_TARGET_TIME) - i32(sdl2.GetTicks())
	if time_to_wait > 0 && time_to_wait <= FRAME_TARGET_TIME {
		sdl2.Delay(u32(time_to_wait))
	}
	current_ticks := sdl2.GetTicks()
	game_state.delta_time = f32(current_ticks - game_state.previous_frame_time) / 1000
	game_state.previous_frame_time = current_ticks
}

process_input :: proc(game_state: ^Game_State) {
	event := sdl2.Event{}
	for sdl2.PollEvent(&event) {
		#partial switch event.type {
		case .QUIT:
			game_state.is_running = false
		case .KEYDOWN:
			#partial switch event.key.keysym.sym {
			case .ESCAPE:
				game_state.is_running = false
			case .F3: game_state.render_mode =  game_state.render_mode == .FILLED ? .SKELETON : .FILLED
			}
		}
	}
}

update :: proc(game_state: ^Game_State) {
	// cube_mesh_load_data(game_state)
	load_obj_file_data(game_state, "./assets/cube.obj")

	rotation_speed: f32 = 1.0

	game_state.mesh.rotation.x += rotation_speed * game_state.delta_time
	game_state.mesh.rotation.y += rotation_speed * game_state.delta_time
	game_state.mesh.rotation.z += rotation_speed * game_state.delta_time

	for face, i in game_state.mesh.faces {
		mesh_vertices := game_state.mesh.vertices
		face_vertices: [3]Vec3

		face_vertices[0] = mesh_vertices[face.x]
		face_vertices[1] = mesh_vertices[face.y]
		face_vertices[2] = mesh_vertices[face.z]

		transformed_vertices : [3]Vec3
		for vertice, j in face_vertices {
			transformed_vertex := vec3_rotate_x(vertice, game_state.mesh.rotation.x)
			transformed_vertex = vec3_rotate_y(transformed_vertex, game_state.mesh.rotation.y)
			transformed_vertex = vec3_rotate_z(transformed_vertex, game_state.mesh.rotation.z)

			// Translate the vertex away from the camera
			transformed_vertex.z += 5
			transformed_vertices[j] = transformed_vertex
		}
		// TODO: Check BACKFACE CULLING
		vec_a := transformed_vertices[0] //     A
		vec_b := transformed_vertices[1] //    / \
		vec_c := transformed_vertices[2] //   C---B

		vec_ab := vec_b - vec_a
		vec_ac := vec_c - vec_a
		vec3_normalize(&vec_ab)
		vec3_normalize(&vec_ac)

		// Compute the face normal using cross product to find perpendicular
		normal := vec3_cross(vec_ab, vec_ac)
		vec3_normalize(&normal)

		// Find the vector between a point in the triangle and the camera origin
		camera_ray := game_state.camera.position - vec_a

		// calculate how alligned is camera ray and normal
		dot_normal_camera := vec3_dot(normal, camera_ray)
		// bypass the triangles that are looking away from the camera
		if dot_normal_camera <= 0 {
			continue
		}

		projected_triangle := Triangle{}
		for transformed_vertice, k in transformed_vertices {
			projected_point := project(game_state, transformed_vertice)

			// Scale and translate to the middle of the screen
			projected_point.x += f32(game_state.window_width) / 2
			projected_point.y += f32(game_state.window_height) / 2

			projected_triangle[k] = projected_point

		}
		append(&game_state.triangles_to_render, projected_triangle)
	}

	// for i in 0 ..< N_POINTS {
	// 	point := game_state.cube_points[i]
	// 	transformed_point := vec3_rotate_y(point, game_state.camera.rotation.y)
	// 	transformed_point = vec3_rotate_x(transformed_point, game_state.camera.rotation.x)
	// 	transformed_point = vec3_rotate_z(transformed_point, game_state.camera.rotation.z)

	// 	// Translate the points away from the camera
	// 	transformed_point.z -= game_state.camera.position.z
	// 	// Project the current point
	// 	projected_point := project(game_state, transformed_point)
	// 	// Save the projected 2d vector in the aray of projected points
	// 	game_state.projected_points[i] = projected_point
	// }
}


render :: proc(game_state: ^Game_State) {
	color_buffer_clear(game_state, 0xff000000)
	draw_grid(game_state)

	render_triangle := game_state.render_mode == .FILLED ? draw_filled_triangle : draw_triangle

	// loop all projected triangles and render them
	for triangle in game_state.triangles_to_render {
		// draw vertex points
		draw_rect(game_state, i32(triangle[0].x), i32(triangle[0].y), 3, 3, 0xFF00FF00)
		draw_rect(game_state, i32(triangle[1].x), i32(triangle[1].y), 3, 3, 0xFF00FF00)
		draw_rect(game_state, i32(triangle[2].x), i32(triangle[2].y), 3, 3, 0xFF00FF00)

		// draw unfilled triangles
		render_triangle(
			game_state,
			triangle,
			0xFF00FF00,
		)
	}


	color_buffer_render(game_state)

	sdl2.RenderPresent(game_state.renderer)
}

// used to create dynamic arrays on arenas that will be cleared on every frame
create_arenas :: proc(game_state: ^Game_State) {
	game_state.triangles_to_render = make_dynamic_array_len_cap(
		[dynamic]Triangle,
		0,
		128,
		context.temp_allocator,
	)

	game_state.mesh.faces = make_dynamic_array_len_cap(
		[dynamic]Face,
		0,
		128,
		context.temp_allocator,
	)
	game_state.mesh.vertices = make_dynamic_array_len_cap(
		[dynamic]Vec3,
		0,
		128,
		context.temp_allocator,
	)
}
