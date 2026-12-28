extends RefCounted
## Shared lettering.

static func wide(weight := 600) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load("res://fonts/jost-latin-%d-normal.woff2" % weight)
	font.spacing_glyph = 10
	return font
