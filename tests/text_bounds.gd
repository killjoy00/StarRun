extends RefCounted
## Measure the entire text, even when the widget can clip or ellipsize it.
static func fits(node: Control) -> bool:
	if node.text.is_empty():
		return true
	var font := node.get_theme_font("font")
	var pts := node.get_theme_font_size("font_size")
	var box := node.size
	if node is Button:
		box -= node.get_theme_stylebox("normal").get_minimum_size()
	var flags := TextServer.BREAK_MANDATORY
	if node.autowrap_mode != TextServer.AUTOWRAP_OFF:
		flags |= TextServer.BREAK_WORD_BOUND
		if node.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART:
			flags |= TextServer.BREAK_ADAPTIVE
	var wrap: bool = node.autowrap_mode != TextServer.AUTOWRAP_OFF
	var extent := font.get_multiline_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,box.x if wrap else -1.0,pts,-1,flags)
	if node is Label and not wrap and node.get_minimum_size().x > node.size.x+2:
		return false
	if node is Label and node.get_line_count() > node.get_visible_line_count():
		return false
	return extent.x <= box.x+1 and extent.y <= box.y+1
