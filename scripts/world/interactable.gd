class_name Interactable
extends Area3D
## Something the player can look at and use. Lives on physics layer 3 ("interact").
## Set hold_time > 0 for hold-to-do actions (typing, clearing a jam, holding a button).

signal used(player: Node)
signal hold_progress(fraction: float)

@export var prompt := "Use"
@export var hold_time := 0.0
@export var enabled := true
@export var one_shot := false
@export var max_distance := 2.2

const LAYER := 4 # bit value for layer 3


static func create(parent: Node3D, size: Vector3, offset: Vector3, prompt_text: String, hold := 0.0) -> Interactable:
	var i := Interactable.new()
	i.prompt = prompt_text
	i.hold_time = hold
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	i.add_child(shape)
	parent.add_child(i)
	i.position = offset
	return i


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true


func use(player: Node) -> void:
	if not enabled:
		return
	used.emit(player)
	if one_shot:
		enabled = false
