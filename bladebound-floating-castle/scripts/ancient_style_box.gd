class_name AncientStyleBox
extends StyleBoxTexture
## 9-slice material panel style (UiKit procedural parchment/leather/
## wood texture) with StyleBoxFlat-style compatibility properties, so
## existing callers that mutate bg_color / border_color / corner
## radius keep working: bg_color tints the material (dark ribbon,
## red wax seal, pale parchment sheet), the rest are stored no-ops.
## NOTE: it is NOT a StyleBoxFlat — a caller declaring
## `-> StyleBoxFlat` must change that return type to StyleBox
## (crafting_screen.gd _detail_sheet_style, coordinator patch).
## StyleBoxFlat itself cannot be used: its C++ draw() bypasses the
## GDScript _draw virtual, so a flat subclass cannot draw a texture
## (verified Lane 7, Godot 4.3).

var _alpha := 1.0

var bg_color: Color:
	set(v):
		_alpha = v.a
		if v.r < 0.99 or v.g < 0.99 or v.b < 0.99:
			modulate_color = Color(minf(v.r * 1.9, 1.0),
				minf(v.g * 1.9, 1.0), minf(v.b * 1.9, 1.0), v.a)
		else:
			modulate_color = Color(1, 1, 1, v.a)
	get:
		return Color(modulate_color.r, modulate_color.g,
			modulate_color.b, _alpha)

var border_color := Color(0.66, 0.47, 0.24)


func _init(tex: Texture2D = null, margin := 34.0,
		alpha := 1.0) -> void:
	texture = tex
	texture_margin_left = margin
	texture_margin_right = margin
	texture_margin_top = margin
	texture_margin_bottom = margin
	_alpha = alpha
	modulate_color = Color(1, 1, 1, alpha)
	content_margin_left = margin + 2.0
	content_margin_right = margin + 2.0
	content_margin_top = margin - 2.0
	content_margin_bottom = margin - 2.0


func set_corner_radius_all(_radius: int) -> void:
	pass  # carved frame corners are baked into the texture


func set_border_width_all(_width: int) -> void:
	pass  # bronze inlay is baked into the texture
