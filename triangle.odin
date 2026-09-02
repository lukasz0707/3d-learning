package main

Face :: struct {
	face:  [3]i32,
	color: Color,
}

Triangle :: struct {
	triangle:  [3]Vec2,
	color:     Color,
	avg_depth: f32,
}

// Triangles_To_Render :: [N_MESH_FACES]Triangle
Triangles_To_Render :: [dynamic]Triangle

//TODO: Implement
