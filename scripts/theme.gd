extends RefCounted
## Cores, tamanhos e tempos usados pelo jogo todo.

const INK := Color("0f1724")
const PANEL := Color(0.06, 0.09, 0.14, 0.68)
const PANEL_LINE := Color(1, 1, 1, 0.14)
const TEXT := Color("f4f7fb")
const MUTED := Color("9fb0c6")
const ACCENT := Color("ffb547")    # ações e missões
const GOOD := Color("3ee0a1")      # destino
const DANGER := Color("ff5d6c")

const RADIUS := 18
const FADE := 0.28

# Cenário: tons mais suaves que os do jogador, para dar contraste.
const GRASS_DARK := Color("4d7556")
const GRASS_LIGHT := Color("6a9066")
const TRUNK := Color("6b4f3a")
const LEAVES := [Color("3f7d5a"), Color("5a9160"), Color("7aa35c"), Color("c98a4b")]
const BUILDING_TINTS := [Color(1, 1, 1), Color(0.94, 0.9, 0.84), Color(0.84, 0.9, 0.96), Color(0.9, 0.86, 0.92), Color(0.86, 0.93, 0.86)]

static func box(color: Color, radius := RADIUS, line := PANEL_LINE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = line
	style.set_content_margin_all(14)
	style.anti_aliasing = true
	return style

static func ui_theme() -> Theme:
	var theme := Theme.new()
	theme.set_stylebox("normal", "Button", box(Color(0.12, 0.17, 0.26, 0.92)))
	theme.set_stylebox("hover", "Button", box(Color(0.18, 0.25, 0.37, 0.95)))
	theme.set_stylebox("pressed", "Button", box(ACCENT))
	theme.set_stylebox("disabled", "Button", box(Color(0.1, 0.12, 0.16, 0.5)))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", TEXT)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_font_size("font_size", "Button", 34)
	return theme
