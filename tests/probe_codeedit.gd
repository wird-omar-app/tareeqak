extends SceneTree

func _init() -> void:
	var ce := CodeEdit.new()
	print("gutters_draw_line_numbers: ", "gutters_draw_line_numbers" in ce)
	print("syntax_highlighter: ", "syntax_highlighter" in ce)
	print("has add_keyword_color: ", ce.has_method("add_keyword_color"))
	var h := CodeHighlighter.new()
	print("ch.add_keyword_color: ", h.has_method("add_keyword_color"))
	print("ch.add_color_region: ", h.has_method("add_color_region"))
	print("ch.number_color: ", "number_color" in h)
	print("ch.function_color: ", "function_color" in h)
	print("ch.symbol_color: ", "symbol_color" in h)
	print("ch.keyword_color: ", "keyword_color" in h)
	print("ch.member_variable_color: ", "member_variable_color" in h)
	ce.free()
	quit(0)
