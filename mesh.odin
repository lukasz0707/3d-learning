package main

import "core:log"
import "core:os"
import "core:strconv"
import "core:strings"
N_CUBE_VERTICES :: 8
CUBE_VERTICES :: [N_CUBE_VERTICES]Vec3 {
	{-1, -1, -1},
	{-1, 1, -1},
	{1, 1, -1},
	{1, -1, -1},
	{1, 1, 1},
	{1, -1, 1},
	{-1, 1, 1},
	{-1, -1, 1},
}

N_CUBE_FACES :: 6 * 2 // 6 cube faces, 2 triangles per face
CUBE_FACES :: [N_CUBE_FACES]Face {
	// front
	{{0, 1, 2}, 0xFFFFFFFF},
	{{0, 2, 3}, 0xFFFFFFFF},
	// right
	{{3, 2, 4}, 0xFFFFFFFF},
	{{3, 4, 5}, 0xFFFFFFFF},
	// back
	{{5, 4, 6}, 0xFFFFFFFF},
	{{5, 6, 7}, 0xFFFFFFFF},
	// left
	{{7, 6, 1}, 0xFFFFFFFF},
	{{7, 1, 0}, 0xFFFFFFFF},
	// top
	{{1, 6, 4}, 0xFFFFFFFF},
	{{1, 4, 2}, 0xFFFFFFFF},
	// bottom
	{{5, 7, 0}, 0xFFFFFFFF},
	{{5, 0, 3}, 0xFFFFFFFF},
}

Mesh :: struct {
	vertices:    [dynamic]Vec3,
	faces:       [dynamic]Face,
	rotation:    Vec3,
	scale:       Vec3,
	translation: Vec3,
}
// no free required, handled by free_all
mesh_populate :: proc(
	game_state: ^Game_State,
	rotation: Vec3 = {0, 0, 0},
	scale: Vec3 = {1, 1, 1},
	translation: Vec3 = {0, 0, 0},
) {
	game_state.mesh.rotation = rotation
	game_state.mesh.scale = scale
	game_state.mesh.translation = translation
}

cube_mesh_load_data :: proc(game_state: ^Game_State) {
	for vertice in CUBE_VERTICES {
		append(&game_state.mesh.vertices, vertice)
	}
	for face in CUBE_FACES {
		append(&game_state.mesh.faces, face)
	}
}

load_obj_file_data :: proc(game_state: ^Game_State, filepath: string) -> bool {
	data, err := os.read_entire_file_from_path(filepath, context.temp_allocator)
	if err != nil {
		log.panic("Failed to read file", filepath, ":", err)
	}
	content := string(data)

	for line in strings.split_lines_iterator(&content) {
		trimmed := strings.trim_space(line)
		if len(trimmed) == 0 || strings.has_prefix(trimmed, "#") {
			continue
		}
		tokens := strings.fields(trimmed, context.temp_allocator)
		if len(tokens) == 0 do continue

		// Parse Vertices: "v -1.0 1.0 0.0"
		if tokens[0] == "v" && len(tokens) >= 4 {
			v: Vec3
			ok: bool
			if v.x, ok = strconv.parse_f32(tokens[1]); !ok do log.panic("failed to parse_f32")
			if v.y, ok = strconv.parse_f32(tokens[2]); !ok do log.panic("failed to parse_f32")
			if v.z, ok = strconv.parse_f32(tokens[3]); !ok do log.panic("failed to parse_f32")
			append(&game_state.mesh.vertices, v)
		}
		// Parse Faces: "f 1/1/1 2/2/1 3/3/1" or "f 1 2 3"
		if tokens[0] == "f" && len(tokens) >= 4 {
			f: Face
			idx: [3]i64
			ok: bool

			if idx[0], ok = _parse_obj_vertex_index(tokens[1]); !ok do log.panic("_parse_obj_vertex_index")
			if idx[1], ok = _parse_obj_vertex_index(tokens[2]); !ok do log.panic("_parse_obj_vertex_index")
			if idx[2], ok = _parse_obj_vertex_index(tokens[3]); !ok do log.panic("_parse_obj_vertex_index")

			// KEY CONVERSION: OBJ is 1-based, Odin arrays are 0-based
			f.face.x = i32(idx[0]) - 1
			f.face.y = i32(idx[1]) - 1
			f.face.z = i32(idx[2]) - 1
			f.color = 0xFFFFFFFF

			append(&game_state.mesh.faces, f)
		}
	}
	return true
}

// Helper procedure to extract the vertex index before any '/'
_parse_obj_vertex_index :: proc(token: string) -> (i64, bool) {
	parts := strings.split(token, "/", context.temp_allocator)
	if len(parts) == 0 {
		return 0, false
	}
	val, ok := strconv.parse_i64(parts[0])
	if !ok {
		log.debug("failed to parse_int")
		return 0, false
	}
	return val, true
}
