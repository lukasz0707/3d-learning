package main

import "core:fmt"
import "core:log"
import "core:math"
import "core:mem"
import "core:slice"
import "vendor:sdl2"

Camera :: struct {
	position:  Vec3,
	fov_angle: f32,
}

Render_Mode :: enum u8 {
	FILLED,
	SKELETON,
}

Render_Options :: struct {
	render_mode:      Render_Mode,
	backface_culling: bool,
	vertex_points:    bool,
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
	render_options:       Render_Options,
	projection_matrix:    matrix_4x4,
	light:                Light,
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
	game_state.render_options = Render_Options {
		backface_culling = true,
		render_mode      = .FILLED,
	}
	game_state.camera = Camera {
		fov_angle = math.PI / 3,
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

	mesh_populate(game_state)

	aspect_ratio := f32(game_state.window_height) / f32(game_state.window_width)
	znear: f32 = 0.1
	zfar: f32 = 100.0
	game_state.projection_matrix = matrix_4x4_make_perspective(
		game_state.camera.fov_angle,
		aspect_ratio,
		znear,
		zfar,
	)

	game_state.light.direction = {0, 0, 1}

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
			case .F3:
				game_state.render_options.render_mode =
					game_state.render_options.render_mode == .FILLED ? .SKELETON : .FILLED
			case .F2:
				game_state.render_options.backface_culling = !game_state.render_options.backface_culling
			case .F1:
				game_state.render_options.vertex_points = !game_state.render_options.vertex_points
			}
		}
	}
}

update :: proc(game_state: ^Game_State) {
	// cube_mesh_load_data(game_state)
	load_obj_file_data(game_state, "./assets/f22.obj")

	rotation_speed: f32 = 0.005

	game_state.mesh.rotation.x += rotation_speed
	// game_state.mesh.rotation.y += rotation_speed
	// game_state.mesh.rotation.z += rotation_speed
	// game_state.mesh.scale.x += 0.002
	// game_state.mesh.scale.y += 0.001
	// game_state.mesh.translation.x += 0.001
	game_state.mesh.translation.z = 5


	scale_matrix := matrix_4x4_make_scale(
		game_state.mesh.scale.x,
		game_state.mesh.scale.y,
		game_state.mesh.scale.z,
	)
	translation_matrix := matrix_4x4_make_translate(
		game_state.mesh.translation.x,
		game_state.mesh.translation.y,
		game_state.mesh.translation.z,
	)
	rotation_matrix_x := matrix_4x4_make_rotate_x(game_state.mesh.rotation.x)
	rotation_matrix_y := matrix_4x4_make_rotate_y(game_state.mesh.rotation.y)
	rotation_matrix_z := matrix_4x4_make_rotate_z(game_state.mesh.rotation.z)


	for face, i in game_state.mesh.faces {
		mesh_vertices := game_state.mesh.vertices
		face_vertices: [3]Vec3

		face_vertices[0] = mesh_vertices[face.face.x]
		face_vertices[1] = mesh_vertices[face.face.y]
		face_vertices[2] = mesh_vertices[face.face.z]

		transformed_vertices: [3]Vec3
		for vertice, j in face_vertices {
			world_matrix :=
				translation_matrix *
				rotation_matrix_z *
				rotation_matrix_y *
				rotation_matrix_x *
				scale_matrix
			transformed_vertex := world_matrix * vec4_from_vec3(vertice)
			// transformed_vertex = rotation_matrix_x * transformed_vertex
			// transformed_vertex = rotation_matrix_y * transformed_vertex
			// transformed_vertex = rotation_matrix_z * transformed_vertex
			// transformed_vertex = translation_matrix * transformed_vertex


			transformed_vertices[j] = vec3_from_vec4(transformed_vertex)
		}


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
		if game_state.render_options.backface_culling {
			// bypass the triangles that are looking away from the camera
			if dot_normal_camera <= 0 {
				continue
			}
		}
		light_intensity_factor := -vec3_dot(normal, game_state.light.direction)

		projected_triangle := Triangle {
			color = light_apply_intensity(face.color, light_intensity_factor),
		}
		// todo: add z index_ avg depth of vertices
		projected_triangle.avg_depth =
			(transformed_vertices[0].z + transformed_vertices[1].z + transformed_vertices[2].z) / 3
		for transformed_vertice, k in transformed_vertices {
			projected_point := matrix_4x4_mul_vec4_perspective(
				game_state.projection_matrix,
				vec4_from_vec3(transformed_vertice),
			)

			// scale into the view
			projected_point.x *= f32(game_state.window_width) / 2
			projected_point.y *= f32(game_state.window_height) / 2
			//translate to the middle of the screen
			projected_point.x += f32(game_state.window_width) / 2
			projected_point.y += f32(game_state.window_height) / 2

			projected_triangle.triangle[k] = projected_point.xy
		}
		append(&game_state.triangles_to_render, projected_triangle)
	}
	//TODO: Sort Triangles_To_Render by their abg_depth
	slice.sort_by(game_state.triangles_to_render[:], proc(a, b: Triangle) -> bool {
		return a.avg_depth > b.avg_depth
	})

}


render :: proc(game_state: ^Game_State) {
	color_buffer_clear(game_state, 0xff000000)
	draw_grid(game_state)

	render_triangle :=
		game_state.render_options.render_mode == .FILLED ? draw_filled_triangle : draw_triangle

	// loop all projected triangles and render them
	for triangle in game_state.triangles_to_render {
		// draw triangles
		render_triangle(game_state, triangle.triangle, triangle.color)

		if game_state.render_options.vertex_points {
			// draw vertex points
			draw_rect(
				game_state,
				i32(triangle.triangle[0].x),
				i32(triangle.triangle[0].y),
				3,
				3,
				triangle.color,
			)
			draw_rect(
				game_state,
				i32(triangle.triangle[1].x),
				i32(triangle.triangle[1].y),
				3,
				3,
				triangle.color,
			)
			draw_rect(
				game_state,
				i32(triangle.triangle[2].x),
				i32(triangle.triangle[2].y),
				3,
				3,
				triangle.color,
			)
		}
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
