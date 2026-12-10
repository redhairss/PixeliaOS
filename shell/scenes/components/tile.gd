@tool
class_name Tile
extends Button
## A project or game tile. EDGE border; accent border + shadow when focused
## (or when `button_pressed` on a toggle tile, for "selected").
## With an icon: icon left, text right (project tiles).
## Without one: text sits at the bottom (game tiles).

@export var title: String = "Tile":
	set(value):
		title = value
		_refresh()
@export var subtitle: String = "":
	set(value):
		subtitle = value
		_refresh()
@export var tile_icon: Texture2D:
	set(value):
		tile_icon = value
		_refresh()
## Icon size on screen. Keep it a whole multiple of the art's pixel size
## (project icons are 48x48 art: use 48, 96, 144).
@export var tile_icon_size: int = 96:
	set(value):
		tile_icon_size = value
		_refresh()
## Show as selected (accent border + shadow) even without focus, e.g. the
## project whose details are shown. Uses the tile style's "pressed" look.
@export var selected: bool = false:
	set(value):
		selected = value
		_refresh()
## Show the accent ▶ on the right while selected (Projects list).
@export var arrow_when_selected: bool = false:
	set(value):
		arrow_when_selected = value
		_refresh()
## Small text (game tiles) instead of large (project tiles).
@export var compact: bool = false:
	set(value):
		compact = value
		_refresh()


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	var icon_rect: TextureRect = %Icon
	icon_rect.texture = tile_icon
	icon_rect.visible = tile_icon != null
	icon_rect.custom_minimum_size = Vector2(tile_icon_size, tile_icon_size)
	%Text.alignment = BoxContainer.ALIGNMENT_CENTER if tile_icon else BoxContainer.ALIGNMENT_END
	%Row.alignment = BoxContainer.ALIGNMENT_BEGIN
	%Title.text = title
	%Sub.text = subtitle
	%Sub.visible = subtitle != ""
	%Title.theme_type_variation = &"GameTitle" if compact else &"TileTitle"
	%Sub.theme_type_variation = &"GameSub" if compact else &"TileSub"
	%Arrow.visible = selected and arrow_when_selected
	set_selected_look(self, selected)


## Give any button its style's "pressed" look (accent border + shadow) while
## `on`. Used for "selected" items that aren't focused.
static func set_selected_look(button: Button, on: bool) -> void:
	for state: StringName in [&"normal", &"hover"]:
		if on:
			button.add_theme_stylebox_override(state, button.get_theme_stylebox(&"pressed"))
		else:
			button.remove_theme_stylebox_override(state)
