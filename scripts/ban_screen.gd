class_name BanScreen
extends Control
## شاشة الحظر: نفس تصميم شاشة التقييد بوضع «ban»

signal logout
var demo := 0

func _ready() -> void:
	var s := preload("res://scripts/restrict_screen.gd").new()
	s.mode = "ban"
	s.demo = demo
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.proceed.connect(func(): logout.emit())
	add_child(s)
