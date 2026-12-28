extends Node3D
## Visual rig. Angles in radians relative to the hull, facing -Z.
@onready var mask: MeshInstance3D = $Queen/Mask
@onready var left: MeshInstance3D = $Chariot/Carrier/EmitterL
@onready var right: MeshInstance3D = $Chariot/Carrier/EmitterR

func pose(yaw: float, left_yaw: float, right_yaw: float) -> void:
	mask.rotation.y = clampf(yaw, -.26, .26)
	left.rotation.y = clampf(left_yaw, -.32, .32)
	right.rotation.y = clampf(right_yaw, -.32, .32)
