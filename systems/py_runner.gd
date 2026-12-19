# systems/py_runner.gd
# مفسّر Python مصغّر — بيشغّل كود اللاعب جوه اللعبة بأمان.
# الأمان بالتصميم: المفسّر مالوش أي وصول لملفات ولا شبكة ولا نظام.
# مش بيعرف عنهم حاجة أصلاً، فمفيش حاجة تتقفل أصلاً.
extends RefCounted
class_name PyRunner
@warning_ignore_start("inference_on_variant")

const MAX_CODE_CHARS := 8000
const MAX_CODE_LINES := 300
const MAX_STEPS := 200000
const MAX_LOOP_ITER := 20000
const MAX_DEPTH := 60
const MAX_OUTPUT_LINES := 500
const MAX_LIST_LEN := 10000
const MAX_STR_LEN := 10000

const BANNED := ["import", "from", "open", "exec", "eval", "input", "compile",
	"globals", "locals", "__import__", "os", "sys", "socket", "subprocess",
	"exit", "quit", "getattr", "setattr", "delattr", "vars", "dir"]

var output: Array = []
var _failed := false
var _err_kind := ""
var _err_msg := ""
var _err_ar := ""
var _err_line := 0
var _steps := 0
var _depth := 0
var _tokens: Array = []
var _pos := 0
var _program: Array = []
var _globals: Dictionary = {}

# ---------------------------------------------------------------- public
func run(code: String) -> Dictionary:
	_reset()
	if not _precheck(code):
		return _result()
	if not _lex(code):
		return _result()
	if not _parse():
		return _result()
	_exec_block(_program, {"vars": {}, "parent": null})
	return _result()

func _reset() -> void:
	output = []
	_failed = false
	_err_kind = ""
	_err_msg = ""
	_err_ar = ""
	_err_line = 0
	_steps = 0
	_depth = 0
	_tokens = []
	_pos = 0
	_program = []
	_globals = {"vars": {}, "parent": null}

func _result() -> Dictionary:
	var err := ""
	if _failed:
		err = "%s: %s\n%s" % [_err_kind, _err_msg, _err_ar]
	return {
		"ok": not _failed,
		"output": output,
		"error": err,
		"error_kind": _err_kind,
		"error_line": _err_line,
		"error_ar": _err_ar,
	}

func _set_err(kind: String, msg: String, ar: String, line: int) -> void:
	if _failed:
		return
	_failed = true
	_err_kind = kind
	_err_msg = msg
	_err_ar = ar
	_err_line = line

# ---------------------------------------------------------------- gate
func _precheck(code: String) -> bool:
	if code.length() > MAX_CODE_CHARS:
		_set_err("CodeTooLong",
			"code is too long (%d characters, max %d)" % [code.length(), MAX_CODE_CHARS],
			"الكود أطول من المسموح (%d حرف) — قسّمه أو امسح الزيادة" % MAX_CODE_CHARS, 0)
		return false
	var nlines := code.split("\n").size()
	if nlines > MAX_CODE_LINES:
		_set_err("CodeTooLong",
			"too many lines (%d, max %d)" % [nlines, MAX_CODE_LINES],
			"عدد السطور أكبر من المسموح (%d سطر)" % MAX_CODE_LINES, 0)
		return false
	if code.find("__") != -1:
		_set_err("PermissionError", "'__' names are not available",
			"الأسماء اللي فيها «__» ممنوعة جوه اللعبة", 0)
		return false
	return true

# ---------------------------------------------------------------- lexer
func _lex(src: String) -> bool:
	var raw: Array = src.replace("\r\n", "\n").replace("\r", "\n").split("\n")
	var logical: Array = []
	var i := 0
	while i < raw.size():
		var line_txt := String(raw[i]).replace("\t", "    ")
		var line_no := i + 1
		var indent := 0
		while indent < line_txt.length() and line_txt[indent] == " ":
			indent += 1
		var rest := line_txt.substr(indent)
		var probe := rest.strip_edges()
		if probe == "" or probe.begins_with("#"):
			i += 1
			continue
		var toks: Array = []
		var depth := 0
		var ln := line_no
		var cur := rest
		while true:
			var r := _tok_line(cur, ln, depth)
			if r.has("error"):
				_set_err("SyntaxError", String(r["error"]), String(r["ar"]), ln)
				return false
			toks.append_array(r["tokens"])
			depth = int(r["depth"])
			if depth <= 0:
				break
			i += 1
			if i >= raw.size():
				_set_err("SyntaxError", "unexpected EOF while parsing",
					"قوس مفتوح ومش مقفول", ln)
				return false
			cur = String(raw[i]).replace("\t", "    ").strip_edges(false, true)
			ln = i + 1
		for t in toks:
			if String(t["t"]) == "NAME" and String(t["v"]) in BANNED:
				_set_err("PermissionError", "'%s' is not available in this sandbox" % String(t["v"]),
					"«%s» مش متاحة جوه اللعبة — الكود بيشتغل في بيئة مقفولة" % String(t["v"]), ln)
				return false
		logical.append({"indent": indent, "line": line_no, "toks": toks})
		i += 1
	if logical.is_empty():
		return true
	if int(logical[0]["indent"]) > 0:
		_set_err("IndentationError", "unexpected indent",
			"أول سطر مش مسموح يبدأ بمسافة بادئة", int(logical[0]["line"]))
		return false
	var stack: Array = [0]
	for l in logical:
		var ind := int(l["indent"])
		if ind > int(stack[stack.size() - 1]):
			stack.append(ind)
			_tokens.append({"t": "INDENT", "v": "", "line": int(l["line"])})
		elif ind < int(stack[stack.size() - 1]):
			while ind < int(stack[stack.size() - 1]):
				stack.pop_back()
				_tokens.append({"t": "DEDENT", "v": "", "line": int(l["line"])})
			if ind != int(stack[stack.size() - 1]):
				_set_err("IndentationError", "unindent does not match any outer indentation level",
					"المسافة البادئة مش مطابقة لأي مستوى فوقها", int(l["line"]))
				return false
		_tokens.append_array(l["toks"])
		_tokens.append({"t": "NL", "v": "", "line": int(l["line"])})
	while stack.size() > 1:
		stack.pop_back()
		_tokens.append({"t": "DEDENT", "v": "", "line": 0})
	_tokens.append({"t": "EOF", "v": "", "line": 0})
	return true

func _tok_line(text: String, line: int, start_depth: int = 0) -> Dictionary:
	var toks: Array = []
	var i := 0
	var n := text.length()
	var depth := start_depth
	while i < n:
		var c := text[i]
		if c == " ":
			i += 1
			continue
		if c == "#":
			break
		if c == "\"" or c == "'":
			var quote := c
			i += 1
			var s := ""
			var closed := false
			while i < n:
				var d := text[i]
				if d == "\\" and i + 1 < n:
					var e := text[i + 1]
					if e == "n":
						s += "\n"
					elif e == "t":
						s += "\t"
					elif e == "\\":
						s += "\\"
					elif e == "\"":
						s += "\""
					elif e == "'":
						s += "'"
					else:
						s += "\\" + e
					i += 2
					continue
				if d == quote:
					i += 1
					closed = true
					break
				s += d
				i += 1
			if not closed:
				return {"error": "unterminated string literal",
					"ar": "علامة تنصيص مفتوحة ومش مقفولة"}
			toks.append({"t": "STR", "v": s, "line": line})
			continue
		if c.is_valid_int() or (c == "." and i + 1 < n and text[i + 1].is_valid_int()):
			var start := i
			var is_float := false
			while i < n and text[i].is_valid_int():
				i += 1
			if i < n and text[i] == "." and i + 1 < n and text[i + 1].is_valid_int():
				is_float = true
				i += 1
				while i < n and text[i].is_valid_int():
					i += 1
			if i < n and (text[i] == "e" or text[i] == "E"):
				var save := i
				i += 1
				if i < n and (text[i] == "+" or text[i] == "-"):
					i += 1
				if i < n and text[i].is_valid_int():
					is_float = true
					while i < n and text[i].is_valid_int():
						i += 1
				else:
					i = save
			var lit := text.substr(start, i - start)
			if is_float:
				toks.append({"t": "NUM", "v": float(lit), "line": line})
			elif lit.length() > 18:
				toks.append({"t": "NUM", "v": float(lit), "line": line})
			else:
				toks.append({"t": "NUM", "v": int(lit), "line": line})
			continue
		if (c == "f" or c == "F") and i + 1 < n and (text[i + 1] == "\"" or text[i + 1] == "'"):
			var fq := text[i + 1]
			var fr := _scan_fstring(text, i + 2, fq)
			if fr.has("error"):
				return {"error": String(fr["error"]), "ar": String(fr["ar"])}
			toks.append({"t": "FSTR", "v": fr["segs"], "line": line})
			i = int(fr["end"])
			continue
		if _is_name_start(c):
			var s2 := i
			i += 1
			while i < n and _is_name_char(text[i]):
				i += 1
			toks.append({"t": "NAME", "v": text.substr(s2, i - s2), "line": line})
			continue
		var two := text.substr(i, 2)
		if two in ["==", "!=", "<=", ">=", "//", "**", "+=", "-=", "*=", "/=", "%="]:
			toks.append({"t": "OP", "v": two, "line": line})
			i += 2
			continue
		if c in ["+", "-", "*", "/", "%", "<", ">", "=", "(", ")", "[", "]", ",", ":", "."]:
			if c == "(" or c == "[":
				depth += 1
			elif c == ")" or c == "]":
				depth -= 1
				if depth < 0:
					return {"error": "unmatched '%s'" % c, "ar": "قوس مقفول من غير ما يكون مفتوح"}
			toks.append({"t": "OP", "v": c, "line": line})
			i += 1
			continue
		return {"error": "invalid character '%s'" % c,
			"ar": "فيه رمز مش مفهوم: " + c}
	return {"tokens": toks, "depth": depth}

func _scan_fstring(text: String, start: int, quote: String) -> Dictionary:
	var i := start
	var n := text.length()
	var segs: Array = []
	var lit := ""
	var closed := false
	while i < n:
		var d := text[i]
		if d == "\\" and i + 1 < n:
			var e := text[i + 1]
			if e == "n":
				lit += "\n"
			elif e == "t":
				lit += "\t"
			elif e == "\\":
				lit += "\\"
			elif e == quote:
				lit += quote
			else:
				lit += "\\" + e
			i += 2
			continue
		if d == quote:
			i += 1
			closed = true
			break
		if d == "{":
			if i + 1 < n and text[i + 1] == "{":
				lit += "{"
				i += 2
				continue
			var j := i + 1
			var depth := 1
			var expr_src := ""
			while j < n:
				var e2 := text[j]
				if e2 == "{":
					depth += 1
				elif e2 == "}":
					depth -= 1
					if depth == 0:
						break
				expr_src += e2
				j += 1
			if j >= n:
				return {"error": "f-string: expecting '}'",
					"ar": "قوس { } جوه النص مش مقفول"}
			if expr_src.strip_edges() == "":
				return {"error": "f-string: empty expression not allowed",
					"ar": "جوه { } لازم يكون فيه اسم متغير"}
			if lit != "":
				segs.append({"lit": lit})
				lit = ""
			segs.append({"expr": expr_src.strip_edges()})
			i = j + 1
			continue
		if d == "}":
			if i + 1 < n and text[i + 1] == "}":
				lit += "}"
				i += 2
				continue
			return {"error": "f-string: single '}' is not allowed",
				"ar": "قوس } لوحده مش مسموح — اكتب }}"}
		lit += d
		i += 1
	if not closed:
		return {"error": "unterminated f-string literal",
			"ar": "علامة تنصيص مفتوحة ومش مقفولة"}
	if lit != "":
		segs.append({"lit": lit})
	return {"segs": segs, "end": i}

func _is_name_start(c: String) -> bool:
	if c == "_":
		return true
	if c.unicode_at(0) >= 128:
		return true
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")

func _is_name_char(c: String) -> bool:
	if c == "_" or c.is_valid_int():
		return true
	if c.unicode_at(0) >= 128:
		return true
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z")

# ---------------------------------------------------------------- parser
func _parse() -> bool:
	_program = _parse_block()
	return not _failed

func _cur() -> Dictionary:
	if _pos >= _tokens.size():
		return {"t": "EOF", "v": "", "line": 0}
	return _tokens[_pos]

func _at(t: String) -> bool:
	return String(_cur()["t"]) == t

func _at_op(v: String) -> bool:
	var tk := _cur()
	return String(tk["t"]) == "OP" and String(tk["v"]) == v

func _at_name(v: String) -> bool:
	var tk := _cur()
	return String(tk["t"]) == "NAME" and String(tk["v"]) == v

func _advance() -> void:
	_pos += 1

func _skip_nl() -> void:
	while _at("NL"):
		_pos += 1

func _expect_op(v: String) -> bool:
	if _at_op(v):
		_advance()
		return true
	var hint := "ناقص «%s»" % v
	if v == ":":
		hint = "نسيت النقطتين (:) في آخر السطر"
	elif v == ")":
		hint = "قوس مقفول ناقص «)»"
	elif v == "]":
		hint = "قوس مربع ناقص «]»"
	_set_err("SyntaxError", "expected '%s'" % v, hint, int(_cur()["line"]))
	return false

func _expect_nl() -> bool:
	if _at("NL"):
		_advance()
		return true
	if _at("EOF") or _at("DEDENT"):
		return true
	_set_err("SyntaxError", "invalid syntax",
		"فيه حاجة زيادة في آخر السطر", int(_cur()["line"]))
	return false

func _parse_block() -> Array:
	var stmts: Array = []
	while true:
		_skip_nl()
		if _at("EOF") or _at("DEDENT"):
			break
		var s = _parse_stmt()
		if _failed:
			return stmts
		if s == null or (s is Dictionary and (s as Dictionary).is_empty()):
			break
		stmts.append(s)
	return stmts

func _parse_suite() -> Array:
	_skip_nl()
	if not _at("INDENT"):
		_set_err("IndentationError", "expected an indented block",
			"بعد النقطتين لازم سطر جديد بمسافة بادئة (٤ مسافات)", int(_cur()["line"]))
		return []
	_advance()
	var body := _parse_block()
	if _failed:
		return body
	if _at("DEDENT"):
		_advance()
	return body

func _parse_stmt():
	_skip_nl()
	var tk := _cur()
	var line := int(tk["line"])
	if String(tk["t"]) == "NAME":
		var kw := String(tk["v"])
		if kw == "if":
			return _parse_if()
		if kw == "while":
			return _parse_while()
		if kw == "for":
			return _parse_for()
		if kw == "def":
			return _parse_def()
		if kw == "return":
			_advance()
			var rv: Variant = null
			if not (_at("NL") or _at("EOF") or _at("DEDENT")):
				rv = _parse_expr()
				if _failed:
					return null
			_expect_nl()
			return {"k": "return", "e": rv, "line": line}
		if kw == "break":
			_advance()
			_expect_nl()
			return {"k": "break", "line": line}
		if kw == "continue":
			_advance()
			_expect_nl()
			return {"k": "continue", "line": line}
		if kw == "pass":
			_advance()
			_expect_nl()
			return {"k": "pass", "line": line}
		if kw == "elif" or kw == "else":
			_set_err("SyntaxError", "invalid syntax",
				"«%s» من غير «if» قبلها" % kw, line)
			return null
	var e = _parse_expr()
	if _failed:
		return null
	if _at_op("=") or _at_op("+=") or _at_op("-=") or _at_op("*=") or _at_op("/=") or _at_op("%="):
		var op := String(_cur()["v"])
		var aline := int(_cur()["line"])
		_advance()
		var val = _parse_expr()
		if _failed:
			return null
		var target: Dictionary = e
		var kk := String(target.get("k", ""))
		if kk != "name" and kk != "index":
			_set_err("SyntaxError", "cannot assign to expression",
				"الشمال من «=» لازم يكون اسم متغير أو عنصر في قائمة", aline)
			return null
		_expect_nl()
		return {"k": "assign", "op": op, "target": target, "value": val, "line": aline}
	_expect_nl()
	return {"k": "expr", "e": e, "line": line}

func _parse_if():
	var line := int(_cur()["line"])
	_advance()
	var branches: Array = []
	var cond = _parse_expr()
	if _failed:
		return null
	if not _expect_op(":"):
		return null
	var body := _parse_suite()
	if _failed:
		return null
	branches.append({"cond": cond, "body": body})
	var orelse: Array = []
	while true:
		var save := _pos
		_skip_nl()
		if _at_name("elif"):
			_advance()
			var c2 = _parse_expr()
			if _failed:
				return null
			if not _expect_op(":"):
				return null
			var b2 := _parse_suite()
			if _failed:
				return null
			branches.append({"cond": c2, "body": b2})
			continue
		if _at_name("else"):
			_advance()
			if not _expect_op(":"):
				return null
			orelse = _parse_suite()
			if _failed:
				return null
		else:
			_pos = save
		break
	return {"k": "if", "branches": branches, "orelse": orelse, "line": line}

func _parse_while():
	var line := int(_cur()["line"])
	_advance()
	var cond = _parse_expr()
	if _failed:
		return null
	if not _expect_op(":"):
		return null
	var body := _parse_suite()
	if _failed:
		return null
	return {"k": "while", "cond": cond, "body": body, "line": line}

func _parse_for():
	var line := int(_cur()["line"])
	_advance()
	if not _at("NAME"):
		_set_err("SyntaxError", "invalid syntax", "بعد «for» لازم اسم متغير", line)
		return null
	var vname := String(_cur()["v"])
	_advance()
	if not _at_name("in"):
		_set_err("SyntaxError", "expected 'in'", "نسيت كلمة «in» في حلقة for", line)
		return null
	_advance()
	var it = _parse_expr()
	if _failed:
		return null
	if not _expect_op(":"):
		return null
	var body := _parse_suite()
	if _failed:
		return null
	return {"k": "for", "var": vname, "iter": it, "body": body, "line": line}

func _parse_def():
	var line := int(_cur()["line"])
	_advance()
	if not _at("NAME"):
		_set_err("SyntaxError", "invalid syntax", "بعد «def» لازم اسم الدالة", line)
		return null
	var fname := String(_cur()["v"])
	_advance()
	if not _expect_op("("):
		return null
	var params: Array = []
	if not _at_op(")"):
		while true:
			if not _at("NAME"):
				_set_err("SyntaxError", "invalid syntax", "اسم الباراميتر ناقص", line)
				return null
			params.append(String(_cur()["v"]))
			_advance()
			if _at_op(","):
				_advance()
				continue
			break
	if not _expect_op(")"):
		return null
	if not _expect_op(":"):
		return null
	var body := _parse_suite()
	if _failed:
		return null
	return {"k": "def", "name": fname, "params": params, "body": body, "line": line}

func _parse_embedded(src: String, line: int):
	var sv_tokens: Array = _tokens
	var sv_pos := _pos
	var sv_failed := _failed
	var sv_kind := _err_kind
	var sv_msg := _err_msg
	var sv_ar := _err_ar
	var sv_line := _err_line
	_tokens = []
	_pos = 0
	_failed = false
	_err_kind = ""
	_err_msg = ""
	_err_ar = ""
	_err_line = 0
	var ok := _lex(src)
	var node = null
	if ok:
		node = _parse_expr()
		if not _failed and not (_at("EOF") or _at("NL")):
			_set_err("SyntaxError", "invalid syntax in f-string",
				"التعبير جوه { } مش مفهوم", line)
	var sub_msg := _err_msg
	var sub_ar := _err_ar
	ok = not _failed
	_tokens = sv_tokens
	_pos = sv_pos
	_failed = sv_failed
	_err_kind = sv_kind
	_err_msg = sv_msg
	_err_ar = sv_ar
	_err_line = sv_line
	if not ok:
		_set_err("SyntaxError", sub_msg, sub_ar, line)
		return null
	return node

# ---------------------------------------------------------------- expressions
func _parse_expr():
	return _parse_or()

func _parse_or():
	var left = _parse_and()
	while not _failed and _at_name("or"):
		var ln := int(_cur()["line"])
		_advance()
		var right = _parse_and()
		left = {"k": "boolop", "op": "or", "l": left, "r": right, "line": ln}
	return left

func _parse_and():
	var left = _parse_not()
	while not _failed and _at_name("and"):
		var ln := int(_cur()["line"])
		_advance()
		var right = _parse_not()
		left = {"k": "boolop", "op": "and", "l": left, "r": right, "line": ln}
	return left

func _parse_not():
	if _at_name("not"):
		var ln := int(_cur()["line"])
		_advance()
		var e = _parse_not()
		return {"k": "unary", "op": "not", "e": e, "line": ln}
	return _parse_cmp()

func _parse_cmp():
	var left = _parse_add()
	while not _failed:
		var op := ""
		var ln := int(_cur()["line"])
		if _at_op("=="):
			op = "=="
		elif _at_op("!="):
			op = "!="
		elif _at_op("<="):
			op = "<="
		elif _at_op(">="):
			op = ">="
		elif _at_op("<"):
			op = "<"
		elif _at_op(">"):
			op = ">"
		elif _at_name("in"):
			op = "in"
		else:
			break
		_advance()
		var right = _parse_add()
		left = {"k": "cmp", "op": op, "l": left, "r": right, "line": ln}
	return left

func _parse_add():
	var left = _parse_mul()
	while not _failed:
		var op := ""
		var ln := int(_cur()["line"])
		if _at_op("+"):
			op = "+"
		elif _at_op("-"):
			op = "-"
		else:
			break
		_advance()
		var right = _parse_mul()
		left = {"k": "bin", "op": op, "l": left, "r": right, "line": ln}
	return left

func _parse_mul():
	var left = _parse_unary()
	while not _failed:
		var op := ""
		var ln := int(_cur()["line"])
		if _at_op("*"):
			op = "*"
		elif _at_op("/"):
			op = "/"
		elif _at_op("//"):
			op = "//"
		elif _at_op("%"):
			op = "%"
		else:
			break
		_advance()
		var right = _parse_unary()
		left = {"k": "bin", "op": op, "l": left, "r": right, "line": ln}
	return left

func _parse_unary():
	var ln := int(_cur()["line"])
	if _at_op("-"):
		_advance()
		var e = _parse_unary()
		return {"k": "unary", "op": "-", "e": e, "line": ln}
	if _at_op("+"):
		_advance()
		var e2 = _parse_unary()
		return {"k": "unary", "op": "+", "e": e2, "line": ln}
	return _parse_power()

func _parse_power():
	var base = _parse_postfix()
	if not _failed and _at_op("**"):
		var ln := int(_cur()["line"])
		_advance()
		var exp = _parse_unary()
		return {"k": "bin", "op": "**", "l": base, "r": exp, "line": ln}
	return base

func _parse_postfix():
	var e = _parse_atom()
	if _failed:
		return null
	while not _failed:
		if _at_op("("):
			var ln := int(_cur()["line"])
			_advance()
			var args: Array = []
			if not _at_op(")"):
				while true:
					args.append(_parse_expr())
					if _failed:
						return null
					if _at_op(","):
						_advance()
						continue
					break
			if not _expect_op(")"):
				return null
			e = {"k": "call", "fn": e, "args": args, "line": ln}
			continue
		if _at_op("["):
			var ln2 := int(_cur()["line"])
			_advance()
			var idx = _parse_expr()
			if _failed:
				return null
			if not _expect_op("]"):
				return null
			e = {"k": "index", "obj": e, "idx": idx, "line": ln2}
			continue
		if _at_op("."):
			var ln3 := int(_cur()["line"])
			_advance()
			if not _at("NAME"):
				_set_err("SyntaxError", "invalid syntax", "بعد النقطة لازم اسم", ln3)
				return null
			var mname := String(_cur()["v"])
			_advance()
			if not _at_op("("):
				_set_err("SyntaxError", "invalid syntax",
					"«%s» لازم بعدها أقواس" % mname, ln3)
				return null
			_advance()
			var margs: Array = []
			if not _at_op(")"):
				while true:
					margs.append(_parse_expr())
					if _failed:
						return null
					if _at_op(","):
						_advance()
						continue
					break
			if not _expect_op(")"):
				return null
			e = {"k": "method", "obj": e, "name": mname, "args": margs, "line": ln3}
			continue
		break
	return e

func _parse_atom():
	var tk := _cur()
	var t := String(tk["t"])
	var line := int(tk["line"])
	if t == "NUM":
		_advance()
		return {"k": "const", "v": tk["v"], "line": line}
	if t == "STR":
		_advance()
		return {"k": "const", "v": tk["v"], "line": line}
	if t == "FSTR":
		_advance()
		var parts: Array = []
		for seg in (tk["v"] as Array):
			if (seg as Dictionary).has("lit"):
				parts.append({"k": "const", "v": String(seg["lit"]), "line": line})
			else:
				var sub = _parse_embedded(String(seg["expr"]), line)
				if _failed:
					return null
				parts.append(sub)
		return {"k": "fstr", "parts": parts, "line": line}
	if t == "NAME":
		var nm := String(tk["v"])
		if nm == "True":
			_advance()
			return {"k": "const", "v": true, "line": line}
		if nm == "False":
			_advance()
			return {"k": "const", "v": false, "line": line}
		if nm == "None":
			_advance()
			return {"k": "const", "v": null, "line": line}
		if nm in ["if", "else", "elif", "for", "while", "def", "return",
				"and", "or", "not", "in", "pass", "break", "continue"]:
			_set_err("SyntaxError", "invalid syntax",
				"كلمة «%s» مش في مكانها الصح" % nm, line)
			return null
		_advance()
		return {"k": "name", "id": nm, "line": line}
	if t == "OP" and String(tk["v"]) == "(":
		_advance()
		var e = _parse_expr()
		if _failed:
			return null
		if not _expect_op(")"):
			return null
		return e
	if t == "OP" and String(tk["v"]) == "[":
		_advance()
		var items: Array = []
		if not _at_op("]"):
			while true:
				items.append(_parse_expr())
				if _failed:
					return null
				if _at_op(","):
					_advance()
					continue
				break
		if not _expect_op("]"):
			return null
		return {"k": "list", "items": items, "line": line}
	if t == "EOF" or t == "NL" or t == "DEDENT":
		_set_err("SyntaxError", "invalid syntax",
			"السطر ناقص — فيه حاجة مش مكتوبة", line)
		return null
	_set_err("SyntaxError", "invalid syntax",
		"حاجة مش مفهومة: %s" % String(tk["v"]), line)
	return null

# ---------------------------------------------------------------- evaluator
func _nf() -> Dictionary:
	return {"flow": "", "value": null}

func _tick(line: int) -> void:
	_steps += 1
	if _steps > MAX_STEPS:
		_set_err("RuntimeError", "step limit exceeded",
			"الكود لفّ كتير أوي — قلّل الحلقات أو خلّي ليها شرط توقف", line)

func _exec_block(stmts: Array, env) -> Dictionary:
	for s in stmts:
		if _failed:
			return _nf()
		var r := _exec_stmt(s, env)
		if _failed:
			return _nf()
		if String(r.get("flow", "")) != "":
			return r
	return _nf()

func _exec_stmt(s, env) -> Dictionary:
	if _failed or s == null:
		return _nf()
	var k := String(s.get("k", ""))
	var line := int(s.get("line", 0))
	_tick(line)
	if _failed:
		return _nf()
	match k:
		"expr":
			_eval(s["e"], env)
			return _nf()
		"assign":
			return _exec_assign(s, env)
		"def":
			(env as Dictionary)["vars"][String(s["name"])] = {"__func": s, "env": env}
			return _nf()
		"if":
			for br in s["branches"]:
				var c = _eval(br["cond"], env)
				if _failed:
					return _nf()
				if _truthy(c):
					return _exec_block(br["body"], env)
			if (s["orelse"] as Array).size() > 0:
				return _exec_block(s["orelse"], env)
			return _nf()
		"while":
			var iters := 0
			while true:
				var c2 = _eval(s["cond"], env)
				if _failed:
					return _nf()
				if not _truthy(c2):
					break
				iters += 1
				if iters > MAX_LOOP_ITER:
					_set_err("RuntimeError", "loop ran more than %d times" % MAX_LOOP_ITER,
						"الحلقة لفّت أكتر من %d مرة — لازم توقفها بشرط" % MAX_LOOP_ITER, line)
					return _nf()
				_tick(line)
				if _failed:
					return _nf()
				var r := _exec_block(s["body"], env)
				if _failed:
					return _nf()
				var f := String(r.get("flow", ""))
				if f == "break":
					break
				if f == "return":
					return r
			return _nf()
		"for":
			var seq = _eval(s["iter"], env)
			if _failed:
				return _nf()
			var items: Array = _iter_items(seq, line)
			if _failed:
				return _nf()
			if items.size() > MAX_LOOP_ITER:
				_set_err("RuntimeError", "loop ran more than %d times" % MAX_LOOP_ITER,
					"الحلقة بتلف على %d عنصر — أكتر من المسموح (%d)" % [items.size(), MAX_LOOP_ITER], line)
				return _nf()
			for item in items:
				_tick(line)
				if _failed:
					return _nf()
				(env as Dictionary)["vars"][String(s["var"])] = item
				var r2 := _exec_block(s["body"], env)
				if _failed:
					return _nf()
				var f2 := String(r2.get("flow", ""))
				if f2 == "break":
					break
				if f2 == "return":
					return r2
			return _nf()
		"return":
			var rv: Variant = null
			if s["e"] != null:
				rv = _eval(s["e"], env)
				if _failed:
					return _nf()
			return {"flow": "return", "value": rv}
		"break":
			return {"flow": "break", "value": null}
		"continue":
			return {"flow": "continue", "value": null}
		"pass":
			return _nf()
	_set_err("RuntimeError", "unsupported statement", "جملة مش مدعومة", line)
	return _nf()

func _exec_assign(s, env) -> Dictionary:
	var target: Dictionary = s["target"]
	var op := String(s["op"])
	var val = _eval(s["value"], env)
	if _failed:
		return _nf()
	var line := int(s.get("line", 0))
	if op != "=":
		var old = _read_target(target, env)
		if _failed:
			return _nf()
		val = _arith(op.substr(0, 1), old, val, line)
		if _failed:
			return _nf()
	if String(target["k"]) == "name":
		_env_set(env, String(target["id"]), val)
	else:
		var obj = _eval(target["obj"], env)
		if _failed:
			return _nf()
		var idx = _eval(target["idx"], env)
		if _failed:
			return _nf()
		_index_set(obj, idx, val, line)
	return _nf()

func _read_target(target: Dictionary, env):
	if String(target["k"]) == "name":
		return _eval_name(target, env)
	var obj = _eval(target["obj"], env)
	if _failed:
		return null
	var idx = _eval(target["idx"], env)
	if _failed:
		return null
	return _index_get(obj, idx, int(target.get("line", 0)))

func _env_set(env, name: String, val) -> void:
	var e = env
	while e != null:
		if (e as Dictionary)["vars"].has(name):
			(e as Dictionary)["vars"][name] = val
			return
		e = (e as Dictionary).get("parent")
	(env as Dictionary)["vars"][name] = val

func _env_get(env, name: String) -> Dictionary:
	var e = env
	while e != null:
		var vs: Dictionary = (e as Dictionary)["vars"]
		if vs.has(name):
			return {"ok": true, "v": vs[name]}
		e = (e as Dictionary).get("parent")
	return {"ok": false, "v": null}

func _eval_name(node, env):
	var nm := String(node["id"])
	var g := _env_get(env, nm)
	if bool(g["ok"]):
		return g["v"]
	if _BUILTINS.has(nm):
		return {"__builtin": nm}
	_set_err("NameError", "name '%s' is not defined" % nm,
		"«%s» مش متعرّف — عرّفه الأول أو راجع الإملاء" % nm, int(node.get("line", 0)))
	return null

func _eval(node, env):
	if _failed or node == null:
		return null
	var k := String(node.get("k", ""))
	var line := int(node.get("line", 0))
	match k:
		"const":
			return node["v"]
		"fstr":
			var out_s := ""
			for part in node["parts"]:
				var pv = _eval(part, env)
				if _failed:
					return null
				out_s += _py_str(pv)
				if out_s.length() > MAX_STR_LEN:
					_set_err("RuntimeError", "string too long", "النص بقى أطول من المسموح", line)
					return null
			return out_s
		"name":
			return _eval_name(node, env)
		"list":
			var arr: Array = []
			for it in node["items"]:
				arr.append(_eval(it, env))
				if _failed:
					return null
				if arr.size() > MAX_LIST_LEN:
					_set_err("RuntimeError", "list too long", "القائمة أكبر من المسموح", line)
					return null
			return arr
		"bin":
			var l = _eval(node["l"], env)
			if _failed:
				return null
			var r = _eval(node["r"], env)
			if _failed:
				return null
			return _arith(String(node["op"]), l, r, line)
		"cmp":
			var l2 = _eval(node["l"], env)
			if _failed:
				return null
			var r2 = _eval(node["r"], env)
			if _failed:
				return null
			return _cmp(String(node["op"]), l2, r2, line)
		"boolop":
			var l3 = _eval(node["l"], env)
			if _failed:
				return null
			if String(node["op"]) == "and":
				if not _truthy(l3):
					return l3
				return _eval(node["r"], env)
			if _truthy(l3):
				return l3
			return _eval(node["r"], env)
		"unary":
			var v = _eval(node["e"], env)
			if _failed:
				return null
			var op := String(node["op"])
			if op == "not":
				return not _truthy(v)
			if not _is_num(v):
				_set_err("TypeError", "bad operand type for unary %s: '%s'" % [op, _pytype(v)],
					"العملية دي بتشتغل على الأرقام بس", line)
				return null
			if op == "-":
				if v is int or v is bool:
					return -int(_num(v))
				return -_num(v)
			if v is int or v is bool:
				return int(_num(v))
			return _num(v)
		"call":
			var fnv = _eval(node["fn"], env)
			if _failed:
				return null
			var args: Array = []
			for a in node["args"]:
				args.append(_eval(a, env))
				if _failed:
					return null
			return _call(fnv, args, line)
		"method":
			var obj = _eval(node["obj"], env)
			if _failed:
				return null
			var margs: Array = []
			for a2 in node["args"]:
				margs.append(_eval(a2, env))
				if _failed:
					return null
			return _method(obj, String(node["name"]), margs, line)
		"index":
			var o = _eval(node["obj"], env)
			if _failed:
				return null
			var ix = _eval(node["idx"], env)
			if _failed:
				return null
			return _index_get(o, ix, line)
	_set_err("RuntimeError", "unsupported expression", "تعبير مش مدعوم", line)
	return null

# ---------------------------------------------------------------- operators
func _is_num(v) -> bool:
	return v is int or v is float or v is bool

func _num(v) -> float:
	if v is bool:
		return 1.0 if v else 0.0
	return float(v)

func _pytype(v) -> String:
	if v == null:
		return "NoneType"
	if v is bool:
		return "bool"
	if v is int:
		return "int"
	if v is float:
		return "float"
	if v is String:
		return "str"
	if v is Array:
		return "list"
	if v is Dictionary:
		if (v as Dictionary).has("__builtin") or (v as Dictionary).has("__func"):
			return "function"
		return "dict"
	return "object"

func _ar_type(t: String) -> String:
	match t:
		"int", "float":
			return "رقم"
		"str":
			return "نص"
		"list":
			return "قائمة"
		"bool":
			return "صح/غلط"
		"NoneType":
			return "None"
		_:
			return t

func _truthy(v) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int:
		return v != 0
	if v is float:
		return v != 0.0
	if v is String:
		return v != ""
	if v is Array:
		return (v as Array).size() > 0
	return true

func _num_add(l, r):
	if l is bool or r is bool:
		return _num(l) + _num(r)
	if l is int and r is int:
		return int(l) + int(r)
	return float(l) + float(r)

func _arith(op: String, l, r, line: int):
	var lt := _pytype(l)
	var rt := _pytype(r)
	if op == "+":
		if _is_num(l) and _is_num(r):
			return _num_add(l, r)
		if l is String and r is String:
			if String(l).length() + String(r).length() > MAX_STR_LEN:
				_set_err("RuntimeError", "string too long", "النص بقى أطول من المسموح", line)
				return null
			return String(l) + String(r)
		if l is Array and r is Array:
			var a: Array = (l as Array).duplicate()
			a.append_array(r as Array)
			if a.size() > MAX_LIST_LEN:
				_set_err("RuntimeError", "list too long", "القائمة أكبر من المسموح", line)
				return null
			return a
		_set_err("TypeError", "unsupported operand type(s) for +: '%s' and '%s'" % [lt, rt],
			"مش ينفع تجمع %s مع %s — حوّل واحد منهم بـstr() أو int()" % [_ar_type(lt), _ar_type(rt)], line)
		return null
	if op == "-":
		if _is_num(l) and _is_num(r):
			if (l is int or l is bool) and (r is int or r is bool):
				return int(_num(l)) - int(_num(r))
			return _num(l) - _num(r)
		_set_err("TypeError", "unsupported operand type(s) for -: '%s' and '%s'" % [lt, rt],
			"الطرح للأرقام بس", line)
		return null
	if op == "*":
		if _is_num(l) and _is_num(r):
			if (l is int or l is bool) and (r is int or r is bool):
				return int(_num(l)) * int(_num(r))
			return _num(l) * _num(r)
		if l is String and _is_num(r):
			var n := int(_num(r))
			if n < 0:
				n = 0
			if String(l).length() * n > MAX_STR_LEN:
				_set_err("RuntimeError", "string too long", "النص بقى أطول من المسموح", line)
				return null
			return String(l).repeat(n)
		if l is Array and _is_num(r):
			var n2 := int(_num(r))
			if n2 < 0:
				n2 = 0
			if (l as Array).size() * n2 > MAX_LIST_LEN:
				_set_err("RuntimeError", "list too long", "القائمة أكبر من المسموح", line)
				return null
			var out: Array = []
			for i in n2:
				out.append_array(l as Array)
			return out
		_set_err("TypeError", "can't multiply sequence by non-int of type '%s'" % rt,
			"الضرب هنا للأرقام بس", line)
		return null
	if op == "/":
		if not (_is_num(l) and _is_num(r)):
			_set_err("TypeError", "unsupported operand type(s) for /: '%s' and '%s'" % [lt, rt],
				"القسمة للأرقام بس", line)
			return null
		if _num(r) == 0.0:
			_set_err("ZeroDivisionError", "division by zero",
				"مش ينفع تقسم على صفر", line)
			return null
		return _num(l) / _num(r)
	if op == "//":
		if not (_is_num(l) and _is_num(r)):
			_set_err("TypeError", "unsupported operand type(s) for //: '%s' and '%s'" % [lt, rt],
				"القسمة للأرقام بس", line)
			return null
		if _num(r) == 0.0:
			_set_err("ZeroDivisionError", "integer division or modulo by zero",
				"مش ينفع تقسم على صفر", line)
			return null
		var q := floor(_num(l) / _num(r))
		if (l is int or l is bool) and (r is int or r is bool):
			return int(q)
		return q
	if op == "%":
		if not (_is_num(l) and _is_num(r)):
			_set_err("TypeError", "unsupported operand type(s) for %%: '%s' and '%s'" % [lt, rt],
				"باقي القسمة للأرقام بس", line)
			return null
		if _num(r) == 0.0:
			_set_err("ZeroDivisionError", "integer division or modulo by zero",
				"مش ينفع تقسم على صفر", line)
			return null
		var m: float = _num(l) - floor(_num(l) / _num(r)) * _num(r)
		if (l is int or l is bool) and (r is int or r is bool):
			return int(m)
		return m
	if op == "**":
		if not (_is_num(l) and _is_num(r)):
			_set_err("TypeError", "unsupported operand type(s) for **: '%s' and '%s'" % [lt, rt],
				"الأس للأرقام بس", line)
			return null
		var e := _num(r)
		if abs(e) > 512.0:
			_set_err("RuntimeError", "exponent too large", "الأس كبير أوي", line)
			return null
		var p := pow(_num(l), e)
		if not is_finite(p):
			_set_err("OverflowError", "result too large", "الناتج أكبر من المسموح", line)
			return null
		if (l is int or l is bool) and (r is int or r is bool) and e >= 0.0:
			return int(p)
		return p
	_set_err("RuntimeError", "unknown operator", "عملية مش معروفة", line)
	return null

func _cmp(op: String, l, r, line: int):
	if op == "==":
		return _py_eq(l, r)
	if op == "!=":
		return not _py_eq(l, r)
	if op == "in":
		if l is String and r is String:
			return String(r).contains(String(l))
		if r is Array:
			for it in (r as Array):
				if _py_eq(l, it):
					return true
			return false
		_set_err("TypeError", "argument of type '%s' is not iterable" % _pytype(r),
			"«in» بتحتاج قائمة أو نص على اليمين", line)
		return null
	if _is_num(l) and _is_num(r):
		var a := _num(l)
		var b := _num(r)
		match op:
			"<":
				return a < b
			"<=":
				return a <= b
			">":
				return a > b
			">=":
				return a >= b
	elif l is String and r is String:
		var sa := String(l)
		var sb := String(r)
		match op:
			"<":
				return sa < sb
			"<=":
				return sa <= sb
			">":
				return sa > sb
			">=":
				return sa >= sb
	else:
		_set_err("TypeError", "'%s' not supported between instances of '%s' and '%s'" % [op, _pytype(l), _pytype(r)],
			"مش ينفع تقارن %s مع %s" % [_ar_type(_pytype(l)), _ar_type(_pytype(r))], line)
		return null
	_set_err("RuntimeError", "unknown comparison", "مقارنة مش معروفة", line)
	return null

func _py_eq(l, r) -> bool:
	if l == null and r == null:
		return true
	if l == null or r == null:
		return false
	if _is_num(l) and _is_num(r):
		return _num(l) == _num(r)
	if l is String and r is String:
		return String(l) == String(r)
	if l is Array and r is Array:
		if (l as Array).size() != (r as Array).size():
			return false
		for i in (l as Array).size():
			if not _py_eq((l as Array)[i], (r as Array)[i]):
				return false
		return true
	return false

func _index_get(obj, idx, line: int):
	if obj is Array:
		if not (_is_num(idx)) or (idx is float and float(idx) != floor(float(idx))):
			_set_err("TypeError", "list indices must be integers", "الفهرس لازم يكون رقم صحيح", line)
			return null
		var a: Array = obj
		var i := int(_num(idx))
		if i < 0:
			i += a.size()
		if i < 0 or i >= a.size():
			_set_err("IndexError", "list index out of range",
				"الفهرس %d برّه القائمة — طولها %d" % [int(_num(idx)), a.size()], line)
			return null
		return a[i]
	if obj is String:
		if not _is_num(idx):
			_set_err("TypeError", "string indices must be integers", "فهرس النص لازم يكون رقم صحيح", line)
			return null
		var s := String(obj)
		var j := int(_num(idx))
		if j < 0:
			j += s.length()
		if j < 0 or j >= s.length():
			_set_err("IndexError", "string index out of range",
				"الحرف %d برّه النص — طوله %d" % [int(_num(idx)), s.length()], line)
			return null
		return s[j]
	_set_err("TypeError", "'%s' object is not subscriptable" % _pytype(obj),
		"ده مش ينفع تاخد منه عنصر بالأقواس المربعة", line)
	return null

func _index_set(obj, idx, val, line: int) -> void:
	if obj is Array:
		var a: Array = obj
		var i := int(_num(idx))
		if i < 0:
			i += a.size()
		if i < 0 or i >= a.size():
			_set_err("IndexError", "list assignment index out of range",
				"مفيش عنصر بالرقم ده في القائمة", line)
			return
		a[i] = val
		return
	_set_err("TypeError", "'%s' object does not support item assignment" % _pytype(obj),
		"مش ينفع تعدّل عنصر جوه ده", line)

func _iter_items(seq, line: int) -> Array:
	if seq is Array:
		return (seq as Array).duplicate()
	if seq is String:
		var out: Array = []
		for i in String(seq).length():
			out.append(String(seq)[i])
		return out
	_set_err("TypeError", "'%s' object is not iterable" % _pytype(seq),
		"مش ينفع تلف على ده بـfor — محتاج قائمة أو نص", line)
	return []

# ---------------------------------------------------------------- calls
func _call(fn, args: Array, line: int):
	if fn is Dictionary:
		var d: Dictionary = fn
		if d.has("__builtin"):
			return _builtin(String(d["__builtin"]), args, line)
		if d.has("__func"):
			return _call_user(d, args, line)
	_set_err("TypeError", "'%s' object is not callable" % _pytype(fn),
		"ده مش دالة — الأقواس بعد اسم دالة بس", line)
	return null

func _call_user(fn: Dictionary, args: Array, line: int):
	var node: Dictionary = fn["__func"]
	var params: Array = node["params"]
	var fname := String(node["name"])
	if args.size() != params.size():
		_set_err("TypeError", "%s() takes %d positional argument(s) but %d were given" % [fname, params.size(), args.size()],
			"الدالة «%s» بتاخد %d باراميتر وانت باعت %d" % [fname, params.size(), args.size()], line)
		return null
	_depth += 1
	if _depth > MAX_DEPTH:
		_set_err("RecursionError", "maximum recursion depth exceeded",
			"الدالة بتنادي نفسها من غير ما تقف — ضيف شرط يوقفها", line)
		_depth -= 1
		return null
	var env := {"vars": {}, "parent": fn["env"]}
	for i in params.size():
		env["vars"][String(params[i])] = args[i]
	var r := _exec_block(node["body"], env)
	_depth -= 1
	if _failed:
		return null
	if String(r.get("flow", "")) == "return":
		return r.get("value")
	return null

const _BUILTINS := {
	"print": true, "str": true, "int": true, "float": true, "len": true,
	"range": true, "abs": true, "min": true, "max": true, "sum": true,
	"round": true, "sorted": true, "list": true, "bool": true,
}

func _builtin(name: String, args: Array, line: int):
	match name:
		"print":
			if output.size() >= MAX_OUTPUT_LINES:
				_set_err("RuntimeError", "too much output",
					"الكود بيطبع أكتر من %d سطر — قلّل الطباعة" % MAX_OUTPUT_LINES, line)
				return null
			var parts: Array = []
			for a in args:
				parts.append(_py_str(a))
			output.append(" ".join(parts))
			return null
		"str":
			if args.size() != 1:
				_set_err("TypeError", "str() takes exactly one argument", "str() بتاخد قيمة واحدة", line)
				return null
			return _py_str(args[0])
		"int":
			if args.size() != 1:
				_set_err("TypeError", "int() takes exactly one argument", "int() بتاخد قيمة واحدة", line)
				return null
			var v = args[0]
			if v is bool:
				return 1 if v else 0
			if v is int:
				return v
			if v is float:
				return int(v)
			if v is String:
				var s := String(v).strip_edges()
				if s.is_valid_int():
					return int(s)
				if s.is_valid_float():
					return int(float(s))
				_set_err("ValueError", "invalid literal for int() with base 10: '%s'" % String(v),
					"«%s» مش رقم — int() بتاخد رقم أو نص فيه رقم" % String(v), line)
				return null
			_set_err("TypeError", "int() argument must be a number or a string", "int() بتاخد رقم أو نص", line)
			return null
		"float":
			if args.size() != 1:
				_set_err("TypeError", "float() takes exactly one argument", "float() بتاخد قيمة واحدة", line)
				return null
			var v2 = args[0]
			if _is_num(v2):
				return _num(v2)
			if v2 is String:
				var s2 := String(v2).strip_edges()
				if s2.is_valid_float():
					return float(s2)
				_set_err("ValueError", "could not convert string to float: '%s'" % String(v2),
					"«%s» مش رقم" % String(v2), line)
				return null
			_set_err("TypeError", "float() argument must be a number or a string", "float() بتاخد رقم أو نص", line)
			return null
		"bool":
			if args.size() != 1:
				_set_err("TypeError", "bool() takes exactly one argument", "bool() بتاخد قيمة واحدة", line)
				return null
			return _truthy(args[0])
		"len":
			if args.size() != 1:
				_set_err("TypeError", "len() takes exactly one argument", "len() بتاخد قيمة واحدة", line)
				return null
			if args[0] is String:
				return String(args[0]).length()
			if args[0] is Array:
				return (args[0] as Array).size()
			_set_err("TypeError", "object of type '%s' has no len()" % _pytype(args[0]),
				"len() بتشتغل على نص أو قائمة", line)
			return null
		"range":
			if args.size() < 1 or args.size() > 3:
				_set_err("TypeError", "range expected 1 to 3 arguments, got %d" % args.size(),
					"range() بتاخد من ١ لـ٣ أرقام", line)
				return null
			for a2 in args:
				if not _is_num(a2):
					_set_err("TypeError", "'%s' object cannot be interpreted as an integer" % _pytype(a2),
						"range() بتاخد أرقام صحيحة بس", line)
					return null
			var start := 0
			var stop := 0
			var step := 1
			if args.size() == 1:
				stop = int(_num(args[0]))
			elif args.size() == 2:
				start = int(_num(args[0]))
				stop = int(_num(args[1]))
			else:
				start = int(_num(args[0]))
				stop = int(_num(args[1]))
				step = int(_num(args[2]))
			if step == 0:
				_set_err("ValueError", "range() arg 3 must not be zero",
					"خطوة range() مش ينفع تكون صفر", line)
				return null
			var out: Array = []
			var i := start
			var guard := 0
			while (step > 0 and i < stop) or (step < 0 and i > stop):
				out.append(i)
				i += step
				guard += 1
				if guard > MAX_LIST_LEN:
					_set_err("RuntimeError", "range too large", "range() بتعمل قائمة كبيرة أوي", line)
					return null
			return out
		"abs":
			if args.size() != 1 or not _is_num(args[0]):
				_set_err("TypeError", "abs() takes one number", "abs() بتاخد رقم واحد", line)
				return null
			if args[0] is int or args[0] is bool:
				return absi(int(_num(args[0])))
			return absf(_num(args[0]))
		"min", "max":
			if args.size() == 0:
				_set_err("TypeError", "%s() expected at least 1 argument, got 0" % name,
					"%s() محتاجة قيمة واحدة على الأقل" % name, line)
				return null
			var seq: Array = args
			if args.size() == 1 and args[0] is Array:
				seq = args[0]
			if seq.size() == 0:
				_set_err("ValueError", "%s() arg is an empty sequence" % name,
					"%s() على قائمة فاضية" % name, line)
				return null
			var best = seq[0]
			for it in seq:
				var c: Variant = _cmp("<" if name == "min" else ">", it, best, line)
				if _failed:
					return null
				if _truthy(c):
					best = it
			return best
		"sum":
			if args.size() != 1 or not (args[0] is Array):
				_set_err("TypeError", "sum() takes one list", "sum() بتاخد قائمة واحدة", line)
				return null
			var tot: Variant = 0
			for it2 in (args[0] as Array):
				tot = _arith("+", tot, it2, line)
				if _failed:
					return null
			return tot
		"round":
			if args.size() != 1 or not _is_num(args[0]):
				_set_err("TypeError", "round() takes one number", "round() بتاخد رقم واحد", line)
				return null
			var x := _num(args[0])
			return int(floor(x + 0.5)) if x >= 0.0 else -int(floor(-x + 0.5))
		"sorted":
			if args.size() != 1 or not (args[0] is Array):
				_set_err("TypeError", "sorted() takes one list", "sorted() بتاخد قائمة واحدة", line)
				return null
			var arr: Array = (args[0] as Array).duplicate()
			var n := arr.size()
			for i2 in range(n):
				for j in range(0, n - i2 - 1):
					var c2: Variant = _cmp(">", arr[j], arr[j + 1], line)
					if _failed:
						return null
					if _truthy(c2):
						var t = arr[j]
						arr[j] = arr[j + 1]
						arr[j + 1] = t
			return arr
		"list":
			if args.size() == 0:
				return []
			if args[0] is Array:
				return (args[0] as Array).duplicate()
			if args[0] is String:
				var out2: Array = []
				for i3 in String(args[0]).length():
					out2.append(String(args[0])[i3])
				return out2
			_set_err("TypeError", "'%s' object is not iterable" % _pytype(args[0]),
				"list() بتاخد قائمة أو نص", line)
			return null
	_set_err("NameError", "name '%s' is not defined" % name, "دالة مش معروفة", line)
	return null

# ---------------------------------------------------------------- methods
func _method(obj, name: String, args: Array, line: int):
	if obj is Array:
		var a: Array = obj
		match name:
			"append":
				if args.size() != 1:
					_set_err("TypeError", "append() takes exactly one argument", "append() بتاخد عنصر واحد", line)
					return null
				if a.size() >= MAX_LIST_LEN:
					_set_err("RuntimeError", "list too long", "القائمة أكبر من المسموح", line)
					return null
				a.append(args[0])
				return null
			"pop":
				if a.size() == 0:
					_set_err("IndexError", "pop from empty list", "القائمة فاضية — مفيش حاجة تتشال", line)
					return null
				if args.size() == 0:
					return a.pop_back()
				var i := int(_num(args[0]))
				if i < 0:
					i += a.size()
				if i < 0 or i >= a.size():
					_set_err("IndexError", "pop index out of range", "الفهرس برّه القائمة", line)
					return null
				return a.pop_at(i)
			"insert":
				if args.size() != 2:
					_set_err("TypeError", "insert() takes exactly 2 arguments", "insert() بتاخد مكان وعنصر", line)
					return null
				var k := int(_num(args[0]))
				if k < 0:
					k = 0
				if k > a.size():
					k = a.size()
				a.insert(k, args[1])
				return null
			"remove":
				if args.size() != 1:
					_set_err("TypeError", "remove() takes exactly one argument", "remove() بتاخد عنصر واحد", line)
					return null
				for i2 in a.size():
					if _py_eq(a[i2], args[0]):
						a.remove_at(i2)
						return null
				_set_err("ValueError", "list.remove(x): x not in list", "العنصر ده مش موجود في القائمة", line)
				return null
			"count":
				var c := 0
				for it in a:
					if _py_eq(it, args[0]):
						c += 1
				return c
			"index":
				for i3 in a.size():
					if _py_eq(a[i3], args[0]):
						return i3
				_set_err("ValueError", "%r is not in list" % args[0], "العنصر مش موجود في القائمة", line)
				return null
			"reverse":
				a.reverse()
				return null
			"clear":
				a.clear()
				return null
			"extend":
				if args.size() != 1 or not (args[0] is Array):
					_set_err("TypeError", "extend() takes one list", "extend() بتاخد قائمة", line)
					return null
				a.append_array(args[0] as Array)
				return null
			"sort":
				var n := a.size()
				for i4 in range(n):
					for j in range(0, n - i4 - 1):
						var cc: Variant = _cmp(">", a[j], a[j + 1], line)
						if _failed:
							return null
						if _truthy(cc):
							var t = a[j]
							a[j] = a[j + 1]
							a[j + 1] = t
				return null
	if obj is String:
		var s := String(obj)
		match name:
			"upper":
				return s.to_upper()
			"lower":
				return s.to_lower()
			"strip":
				return s.strip_edges()
			"replace":
				if args.size() != 2:
					_set_err("TypeError", "replace() takes exactly 2 arguments", "replace() بتاخد القديم والجديد", line)
					return null
				return s.replace(String(args[0]), String(args[1]))
			"split":
				if args.size() == 0:
					return _split_ws(s)
				var sep := String(args[0])
				if sep == "":
					var out: Array = []
					for i in s.length():
						out.append(s[i])
					return out
				return Array(s.split(sep))
			"join":
				if args.size() != 1 or not (args[0] is Array):
					_set_err("TypeError", "join() takes one list", "join() بتاخد قائمة", line)
					return null
				var parts: Array = []
				for it2 in (args[0] as Array):
					if not (it2 is String):
						_set_err("TypeError", "sequence item: expected str instance, %s found" % _pytype(it2),
							"join() بتشتغل على نصوص بس", line)
						return null
					parts.append(String(it2))
				return s.join(parts)
			"count":
				if args.size() != 1:
					_set_err("TypeError", "count() takes exactly one argument", "count() بتاخد نص واحد", line)
					return null
				var sub := String(args[0])
				if sub == "":
					return s.length() + 1
				var c2 := 0
				var at := 0
				while true:
					var f := s.find(sub, at)
					if f == -1:
						break
					c2 += 1
					at = f + sub.length()
				return c2
			"find":
				if args.size() != 1:
					_set_err("TypeError", "find() takes exactly one argument", "find() بتاخد نص واحد", line)
					return null
				return s.find(String(args[0]))
			"startswith":
				return s.begins_with(String(args[0]))
			"endswith":
				return s.ends_with(String(args[0]))
			"isdigit":
				return s.is_valid_int()
			"title":
				return s.capitalize()
	_set_err("AttributeError", "'%s' object has no attribute '%s'" % [_pytype(obj), name],
		"«%s» مش متاحة على %s" % [name, _ar_type(_pytype(obj))], line)
	return null

func _split_ws(s: String) -> Array:
	var out: Array = []
	var cur := ""
	for i in s.length():
		var c := s[i]
		if c == " " or c == "\t" or c == "\n":
			if cur != "":
				out.append(cur)
				cur = ""
		else:
			cur += c
	if cur != "":
		out.append(cur)
	return out

# ---------------------------------------------------------------- values
func _py_str(v) -> String:
	if v == null:
		return "None"
	if v is bool:
		return "True" if v else "False"
	if v is int:
		return str(v)
	if v is float:
		if is_nan(v):
			return "nan"
		if is_inf(v):
			return "inf" if v > 0 else "-inf"
		var s := String.num(v, 10)
		if not s.contains(".") and not s.contains("e"):
			s += ".0"
		return s
	if v is String:
		return v
	if v is Array:
		var parts: Array = []
		for it in (v as Array):
			parts.append(_py_repr(it))
		return "[" + ", ".join(parts) + "]"
	if v is Dictionary:
		return "<function>"
	return str(v)

func _py_repr(v) -> String:
	if v is String:
		return "'" + String(v) + "'"
	return _py_str(v)
