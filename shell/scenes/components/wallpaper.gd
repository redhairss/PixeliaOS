class_name Wallpaper
extends TextureRect
## Screen background. Shows App's chosen wallpaper at 1:1 (whole-number
## scale), bottom-centered; "plain" shows the NIGHT ground behind it.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_mode = TextureRect.STRETCH_KEEP
	App.wallpaper_changed.connect(_apply)
	_apply(App.wallpaper)


func _apply(id: String) -> void:
	var path: String = App.WALLPAPERS.get(id, "")
	texture = load(path) if path != "" else null
