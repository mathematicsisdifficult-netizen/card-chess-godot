class_name FloatingText
extends Label

## 데미지(-3), 치유(+3), 상태 변화 등을 전장 위에 띄우는 플로팅 텍스트 연출.

static var speed_scale: float = 1.0


static func _dur(sec: float) -> float:
	return maxf(0.02, sec / maxf(0.25, speed_scale))


static func spawn(parent: Node, global_pos: Vector2, text_value: String, color: Color, font_size: int = 28, min_life: float = 0.5, alternate_side: bool = false) -> void:
	var ft := FloatingText.new()
	ft.text = text_value
	ft.add_theme_font_size_override("font_size", font_size)
	ft.add_theme_color_override("font_color", color)
	ft.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.95))
	ft.add_theme_constant_override("outline_size", 6)
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ft.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ft.custom_minimum_size = Vector2(76, 40)
	ft.z_index = 400
	ft.mouse_filter = Control.MOUSE_FILTER_IGNORE

	parent.add_child(ft)
	ft.global_position = global_pos + Vector2(-38 + (18 if alternate_side else 0), -20)
	ft.scale = Vector2(0.5, 0.5)
	ft.pivot_offset = Vector2(38, 20)

	var tw := ft.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ft, "scale", Vector2(1.12, 1.12), _dur(0.12)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ft, "global_position", ft.global_position + Vector2(0, -54), maxf(_dur(0.50), min_life)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ft, "modulate:a", 0.0, _dur(0.24)).set_delay(maxf(_dur(0.50), min_life))
	tw.chain().tween_callback(ft.queue_free)


static func spawn_impact(
	parent: Node,
	global_pos: Vector2,
	text_value: String = "쾅!",
	color: Color = Color(1.0, 0.94, 0.44),
	font_size: int = 40
) -> void:
	var ft := FloatingText.new()
	ft.text = text_value
	ft.add_theme_font_size_override("font_size", font_size)
	ft.add_theme_color_override("font_color", color)
	ft.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.03, 0.98))
	ft.add_theme_constant_override("outline_size", 8)
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ft.z_index = 430
	ft.mouse_filter = Control.MOUSE_FILTER_IGNORE

	parent.add_child(ft)
	var half := Vector2(48, 24)
	ft.global_position = global_pos - half
	ft.pivot_offset = half
	ft.scale = Vector2(0.4, 0.4)
	ft.rotation = randf_range(-0.12, 0.12)

	var tw := ft.create_tween()
	tw.tween_property(ft, "scale", Vector2(1.35, 1.35), _dur(0.08)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ft, "global_position", ft.global_position + Vector2(0, -14), _dur(0.08)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ft, "scale", Vector2(1.0, 1.0), _dur(0.09)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(_dur(0.08))
	tw.tween_property(ft, "modulate:a", 0.0, _dur(0.16)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ft, "global_position", ft.global_position + Vector2(0, -30), _dur(0.16))
	tw.tween_callback(ft.queue_free)
