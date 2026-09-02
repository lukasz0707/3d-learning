package main
import "core:math"

Vec2 :: [2]f32
Vec3 :: [3]f32
Vec4 :: [4]f32

//
// VEC2 IMPLEMENTATIONS
vec2_length :: proc(v: Vec2) -> f32 {
	return math.sqrt(v.x * v.x + v.y * v.y)
}

vec2_normalize :: proc(v: ^Vec2) {
	length := vec2_length(v^)
	if length <= 0 {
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

vec3_normalize :: proc(v: ^Vec3) {
	length := vec3_length(v^)
	if length <= 0 {
		return
	}
	v^ /= length
}

vec3_from_vec4 :: proc(v: Vec4) -> Vec3 {
	return v.xyz
}

//
// VEC4 IMPLEMENTATIONS
vec4_from_vec3 :: proc(v: Vec3) -> Vec4 {
	return {v.x, v.y, v.z, 1}
}
