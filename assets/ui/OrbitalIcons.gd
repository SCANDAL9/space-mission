class_name OrbitalIcons
extends RefCounted

## Crisp cached vector SVG-to-ImageTexture icons and hardware control glyphs
## (PS3 DualShock vs Keyboard) for Odisea Orbital UI.

static var _cache: Dictionary = {}

const SVG_SHAPES: Dictionary = {
	"nucleo": '<rect x="5" y="5" width="14" height="14" rx="2" fill="none" stroke="CURRENT" stroke-width="2"/><circle cx="12" cy="12" r="3" fill="CURRENT"/>',
	"propulsion": '<path d="M12 3l4 8H8l4-8zm-3 9h6l1 6-4 3-4-3 1-6z" fill="CURRENT"/>',
	"recursos": '<rect x="6" y="4" width="12" height="16" rx="3" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M9 9h6M9 14h6" stroke="CURRENT" stroke-width="2"/>',
	"energia": '<polygon points="13 2 5 14 11 14 10 22 19 10 13 10" fill="CURRENT"/>',
	"termica": '<path d="M12 3a3 3 0 0 0-3 3v7.2a4.5 4.5 0 1 0 6 0V6a3 3 0 0 0-3-3z" fill="none" stroke="CURRENT" stroke-width="2"/><circle cx="12" cy="16.5" r="2.2" fill="CURRENT"/>',
	"sensores": '<path d="M5 17a9 9 0 0 1 9-9M8 17a6 6 0 0 1 6-6" fill="none" stroke="CURRENT" stroke-width="2" stroke-linecap="round"/><circle cx="17" cy="17" r="2.5" fill="CURRENT"/>',
	"carga": '<path d="M4 12a8 8 0 0 1 16 0H4zm8 0v8" fill="none" stroke="CURRENT" stroke-width="2" stroke-linecap="round"/>',
	"iss": '<rect x="9" y="4" width="6" height="16" rx="1" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M3 9h6M15 9h6M3 15h6M15 15h6" stroke="CURRENT" stroke-width="2"/>',
	"ok": '<circle cx="12" cy="12" r="9" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M8 12.5l2.8 2.8L16.5 9" fill="none" stroke="CURRENT" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>',
	"warn": '<path d="M12 3L2 20h20L12 3z" fill="none" stroke="CURRENT" stroke-width="2" stroke-linejoin="round"/><path d="M12 9v5M12 17h.01" stroke="CURRENT" stroke-width="2.2" stroke-linecap="round"/>',
	"danger": '<circle cx="12" cy="12" r="9" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M9 9l6 6M15 9l-6 6" stroke="CURRENT" stroke-width="2.2" stroke-linecap="round"/>',
	"info": '<circle cx="12" cy="12" r="9" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M12 11v6M12 7.5h.01" stroke="CURRENT" stroke-width="2.2" stroke-linecap="round"/>',
	"lock": '<rect x="5" y="10" width="14" height="10" rx="2" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3" fill="none" stroke="CURRENT" stroke-width="2"/>',
	"pause": '<rect x="6" y="5" width="4" height="14" rx="1" fill="CURRENT"/><rect x="14" y="5" width="4" height="14" rx="1" fill="CURRENT"/>',
	"settings": '<circle cx="12" cy="12" r="3.5" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M18.4 5.6l-2.1 2.1M7.7 16.3l-2.1 2.1" stroke="CURRENT" stroke-width="2" stroke-linecap="round"/>',
	"undo": '<path d="M9 7L4 12l5 5M4 12h11a5 5 0 0 1 0 10h-2" fill="none" stroke="CURRENT" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>',
	"redo": '<path d="M15 7l5 5-5 5M20 12H9a5 5 0 0 0 0 10h2" fill="none" stroke="CURRENT" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>',
	"trash": '<path d="M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13" fill="none" stroke="CURRENT" stroke-width="2" stroke-linejoin="round"/>',
	"blueprint": '<rect x="4" y="4" width="16" height="16" rx="2" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M8 10h8M8 14h5" stroke="CURRENT" stroke-width="2" stroke-linecap="round"/>',
	"autopilot": '<circle cx="12" cy="12" r="8" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M12 7v5l3.5 2" fill="none" stroke="CURRENT" stroke-width="2" stroke-linecap="round"/>',
	"manual": '<circle cx="12" cy="12" r="9" fill="none" stroke="CURRENT" stroke-width="2"/><circle cx="12" cy="12" r="2.5" fill="CURRENT"/><path d="M12 3v4M3 12h4M21 12h-4" stroke="CURRENT" stroke-width="2"/>',
	"lang": '<circle cx="12" cy="12" r="9" fill="none" stroke="CURRENT" stroke-width="2"/><ellipse cx="12" cy="12" rx="4" ry="9" fill="none" stroke="CURRENT" stroke-width="1.7"/><path d="M3 12h18" stroke="CURRENT" stroke-width="1.7"/>',
	"rocket": '<path d="M12 2c3.5 3 5 7 5 11l-5 4-5-4c0-4 1.5-8 5-11z" fill="none" stroke="CURRENT" stroke-width="2"/><circle cx="12" cy="10" r="2" fill="CURRENT"/><path d="M7 13l-3 4h4M17 13l3 4h-4" stroke="CURRENT" stroke-width="1.8" stroke-linejoin="round"/>',
	"arrow": '<polygon points="12 2 21 20 12 16 3 20" fill="CURRENT"/>',
	"sas": '<circle cx="12" cy="12" r="8" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M12 4v16M4 12h16" stroke="CURRENT" stroke-width="1.5"/><circle cx="12" cy="12" r="2.8" fill="CURRENT"/>',
	"luna": '<circle cx="12" cy="12" r="8" fill="none" stroke="CURRENT" stroke-width="2"/><circle cx="9" cy="10" r="1.6" fill="CURRENT"/><circle cx="14.5" cy="13.5" r="2.1" fill="CURRENT"/>',
	"lado_oscuro": '<path d="M15 4a8 8 0 1 0 5 14 6.5 6.5 0 0 1-5-14z" fill="CURRENT"/>',
	"sol": '<circle cx="12" cy="12" r="5" fill="CURRENT"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M19.1 4.9L17 7M7 17l-2.1 2.1" stroke="CURRENT" stroke-width="2" stroke-linecap="round"/>',
	"marte": '<circle cx="12" cy="12" r="8" fill="none" stroke="CURRENT" stroke-width="2"/><path d="M6 10c3 1.5 9-1.5 12 0M7 15c3-1 7 1 10 0" stroke="CURRENT" stroke-width="1.7"/>',
	"ps3_cross": '<circle cx="12" cy="12" r="9.5" fill="#1E293B" stroke="#60A5FA" stroke-width="1.8"/><path d="M8.5 8.5l7 7M15.5 8.5l-7 7" stroke="#93C5FD" stroke-width="2.2" stroke-linecap="round"/>',
	"ps3_circle": '<circle cx="12" cy="12" r="9.5" fill="#1E293B" stroke="#F87171" stroke-width="1.8"/><circle cx="12" cy="12" r="4.5" fill="none" stroke="#FCA5A5" stroke-width="2"/>',
	"ps3_square": '<circle cx="12" cy="12" r="9.5" fill="#1E293B" stroke="#F472B6" stroke-width="1.8"/><rect x="8" y="8" width="8" height="8" fill="none" stroke="#F9A8D4" stroke-width="2"/>',
	"ps3_triangle": '<circle cx="12" cy="12" r="9.5" fill="#1E293B" stroke="#34D399" stroke-width="1.8"/><polygon points="12 7.2 16.5 15.5 7.5 15.5" fill="none" stroke="#6EE7B7" stroke-width="2" stroke-linejoin="round"/>'
}


static func get_icon(name_id: String, size_px: int = 20, color: Color = Color("#F1F5F9")) -> ImageTexture:
	var hex := color.to_html(false)
	var key := "%s_%d_%s" % [name_id, size_px, hex]
	if _cache.has(key):
		return _cache[key]
	var body: String = SVG_SHAPES.get(name_id, SVG_SHAPES["info"])
	var rendered := body.replace("CURRENT", "#" + hex)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24">%s</svg>' % [size_px, size_px, rendered]
	var img := Image.new()
	var err := img.load_svg_from_string(svg)
	if err != OK or img.is_empty():
		img = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
		img.fill(color)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
