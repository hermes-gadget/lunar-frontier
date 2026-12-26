class_name LunarValley
extends Node3D

const Region = preload("res://scripts/world/region.gd")
const Terrain = preload("res://scripts/world/terrain.gd")
const Geology = preload("res://scripts/world/geology.gd")
const Lighting = preload("res://scripts/world/lighting.gd")
var region: Region
var terrain := Terrain.new()
var geology := Geology.new()
var lighting := Lighting.new()


func prepare(field: Region, quality: int) -> void:
	name = "RookHighlands"
	region = field
	add_child(terrain)
	terrain.setup(field, quality, true)
	add_child(geology)
	geology.prepare(field,quality)
	add_child(lighting)
	lighting.setup(terrain.material,quality,geology.material)


func update_view(eye: Vector3, traveler: Vector3) -> void:
	terrain.follow(eye, traveler)
	geology.refresh(traveler)
