extends RefCounted
## Shared lettering.

static func wide(weight := 600, spacing := 10) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load("res://fonts/jost-latin-%d-normal.woff2" % weight)
	font.spacing_glyph = spacing
	return font
