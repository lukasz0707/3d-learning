package main
import "core:math"
import "core:log"

Vec2 :: [2]f32
Vec3 :: [3]f32

//
// VEC2 IMPLEMENTATIONS
vec2_length :: proc(v: Vec2) -> f32 {
	return math.sqrt(v.x * v.x + v.y * v.y)
}

vec2_normalize :: proc(v : ^Vec2) {
	length := vec2_length(v^)
	if length <=0 {
		return
	}
	v^ /= length
}

//
// VEC3 IMPLEMENTATIONS
vec3_length :: proc(v: Vec3) -> f32 {
	return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
}
vec3_rotate_x :: proc(v: Vec3, angle: f32) -> Vec3 {
	rotated_vector := Vec3 {
		v.x,
		v.y * math.cos(angle) - v.z * math.sin(angle),
		v.y * math.sin(angle) + v.z * math.cos(angle),
	}
	return rotated_vector
}
vec3_rotate_y :: proc(v: Vec3, angle: f32) -> Vec3 {
	rotated_vector := Vec3 {
		v.x * math.cos(angle) + v.z * math.sin(angle),
		v.y,
		-v.x * math.sin(angle) + v.z * math.cos(angle),
	}
	return rotated_vector
}
vec3_rotate_z :: proc(v: Vec3, angle: f32) -> Vec3 {
	rotated_vector := Vec3 {
		v.x * math.cos(angle) - v.y * math.sin(angle),
		v.x * math.sin(angle) + v.y * math.cos(angle),
		v.z,
	}
	return rotated_vector
}

vec3_cross :: proc(a, b: Vec3) -> Vec3 {
	return Vec3{a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}
}

vec3_dot :: proc(a, b: Vec3) -> f32 {
	return (a.x * b.x) + (a.y * b.y) + (a.z * b.z)
}

vec3_normalize :: proc(v : ^Vec3) {
	length := vec3_length(v^)
	if length <=0 {
		return
	}
	v^ /= length
}

// Recieves 3d vector and returns projected 2d point
project :: proc(game_state: ^Game_State, point: Vec3) -> Vec2 {
	fov_angle := game_state.camera.fov_angle
	return Vec2{point.x * fov_angle / point.z, point.y * fov_angle / point.z}
}
