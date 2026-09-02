package main

import "core:math"
matrix_4x4 :: matrix[4, 4]f32

matrix_4x4_identity :: matrix[4, 4]f32{
	1, 0, 0, 0,
	0, 1, 0, 0,
	0, 0, 1, 0,
	0, 0, 0, 1,
}

matrix_4x4_make_scale :: proc(sx, sy, sz: f32) -> matrix_4x4 {
	m := matrix_4x4_identity
	m[0, 0] = sx
	m[1, 1] = sy
	m[2, 2] = sz
	return m
}

matrix_4x4_make_translate :: proc(tx, ty, tz: f32) -> matrix_4x4 {
	m := matrix_4x4_identity
	m[0, 3] = tx
	m[1, 3] = ty
	m[2, 3] = tz
	return m
}

matrix_4x4_make_rotate_x :: proc(angle: f32) -> matrix_4x4 {
	c := math.cos(angle)
	s := math.sin(angle)
	m := matrix_4x4_identity
	m[1, 1] = c
	m[1, 2] = -s
	m[2, 1] = s
	m[2, 2] = c
	return m
}

matrix_4x4_make_rotate_y :: proc(angle: f32) -> matrix_4x4 {
	c := math.cos(angle)
	s := math.sin(angle)
	m := matrix_4x4_identity
	m[0, 0] = c
	m[0, 2] = s
	m[2, 0] = -s
	m[2, 2] = c
	return m
}

matrix_4x4_make_rotate_z :: proc(angle: f32) -> matrix_4x4 {
	c := math.cos(angle)
	s := math.sin(angle)
	m := matrix_4x4_identity
	m[0, 0] = c
	m[0, 1] = -s
	m[1, 0] = s
	m[1, 1] = c
	return m
}

matrix_4x4_make_perspective :: proc(fov, aspect_ratio, znear, zfar: f32) -> matrix_4x4 {
	m := matrix_4x4{}
	m[0, 0] = aspect_ratio * (1 / math.tan(fov / 2))
	m[1, 1] = 1 / math.tan(fov / 2)
	m[2, 2] = zfar / (zfar - znear)
	m[2, 3] = (-zfar * znear) / (zfar - znear)
	m[3, 2] = 1
	return m
}

matrix_4x4_mul_vec4_perspective :: proc(mat_perspective: matrix_4x4, v: Vec4) -> Vec4 {
	result := mat_perspective * v

	if result.w != 0 {
		result.x /= result.w
		result.y /= result.w
		result.z /= result.w
	}
	return result
}
