extends RefCounted
# منفّذ بايثون مصغّر: بيشتغل على مجموعة أوامر محددة جوه اللعبة.
# مفيش أي وصول لنظام التليون ولا ملفاته ولا الشبكة: مفيش import ومفيش فايلات.

const MAX_STEPS := 300000
const MAX_SECONDS := 2.0
const MAX_OUTPUT_LINES := 200
const MAX_LIST := 10000
const MAX_STRING := 4000

var tokens: Array = []
var pos := 0
var env: Dictionary = {}
var output: Array = []
var error_msg := ""
var error_line := 0
var steps := 0
var started_ms := 0
var program: Array = []

func run(code: String) -> Dictionary:
	output = []
	error_msg = ""
	error_line = 0
	steps = 0
	env = {}
	program = []
	started_ms = Time.get_ticks_msec()
	var tk := _tokenize(code)
	if error_msg != "":
		return _result()
	tokens = tk
	pos = 0
	program = _parse_program()
	if error_msg != "":
		return _result()
	_exec_block(program)
	return _result()

func _result() -> Dictionary:
	return {
		"ok": error_msg == "",
		"error": error_msg,
		"line": error_line,
		"output": output,
	}

func _fail(msg: String, line: int = -1) -> void:
	if error_msg == "":
		error_msg = msg
		error_line = line if line >= 0 else (tokens[pos]["line"] if pos < tokens.size() else 0)

func _tick() -> bool:
	steps += 1
	if steps > MAX_STEPS:
		_fail("الكود لف كتير من غير ما يخلص. بص على اللوب بتاعك.", -1)
		return false
	if steps % 2000 == 0 and (Time.get_ticks_msec() - started_ms) > int(MAX_SECONDS * 1000.0):
		_fail("الكود خد وقت أطول من المسموح (٢ ثانية).", -1)
		return false
	return true

# ============ التحليل اللفظي ============
func _tokenize(src: String) -> Array:
	var out: Array = []
	var i := 0
	var line := 1
	var at_line_start := true
	var indents: Array = [0]
	var n := src.length()
	while i < n:
		if at_line_start:
			var col := 0
			while i < n and (src[i] == " " or src[i] == "\t"):
				col += 4 if src[i] == "\t" else 1
				i += 1
			if i >= n:
				break
			if src[i] == "\n":
				i += 1
				line += 1
				continue
			if src[i] == "#":
				while i < n and src[i] != "\n":
					i += 1
				continue
			if col > int(indents[indents.size() - 1]):
				indents.append(col)
				out.append({"type": "INDENT", "value": "", "line": line})
			else:
				while col < int(indents[indents.size() - 1]):
					indents.pop_back()
					out.append({"type": "DEDENT", "value": "", "line": line})
			at_line_start = false
			continue
		var c := src[i]
		if c == "\n":
			out.append({"type": "NEWLINE", "value": "", "line": line})
			line += 1
			i += 1
			at_line_start = true
			continue
		if c == " " or c == "\t" or c == "\r":
			i += 1
			continue
		if c == "#":
			while i < n and src[i] != "\n":
				i += 1
			continue
		if c == "\"" or c == "'":
			var quote := c
			i += 1
			var s := ""
			var closed := false
			while i < n:
				if src[i] == "\\" and i + 1 < n:
					var esc := src[i + 1]
					if esc == "n":
						s += "\n"
					elif esc == "t":
						s += "\t"
					else:
						s += esc
					i += 2
					continue
				if src[i] == quote:
					i += 1
					closed = true
					break
				if src[i] == "\n":
					break
				s += src[i]
				i += 1
			if not closed:
				_fail("فيه علامة تنصيص مفتوحة من غير قفل.", line)
				return []
			out.append({"type": "STRING", "value": s, "line": line})
			continue
		if c >= "0" and c <= "9":
			var num := ""
			var is_float := false
			while i < n and ((src[i] >= "0" and src[i] <= "9") or src[i] == "."):
				if src[i] == ".":
					is_float = true
				num += src[i]
				i += 1
			out.append({"type": "NUMBER", "value": num, "line": line, "float": is_float})
			continue
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "_":
			var name := ""
			while i < n and ((src[i] >= "a" and src[i] <= "z") or (src[i] >= "A" and src[i] <= "Z") or (src[i] >= "0" and src[i] <= "9") or src[i] == "_"):
				name += src[i]
				i += 1
			out.append({"type": "NAME", "value": name, "line": line})
			continue
		# عمليات
		var three := src.substr(i, 3)
		var two := src.substr(i, 2)
		if three == "//=" or two == "//":
			out.append({"type": "OP", "value": two, "line": line})
			i += 2
			continue
		if two in ["==", "!=", "<=", ">=", "+=", "-=", "*=", "/="]:
			out.append({"type": "OP", "value": two, "line": line})
			i += 2
			continue
		if c in ["+", "-", "*", "/", "%", "(", ")", "[", "]", ",", ":", "<", ">", "="]:
			out.append({"type": "OP", "value": c, "line": line})
			i += 1
			continue
		_fail("فيه رمز مش مفهوم في الكود: " + c, line)
		return []
	out.append({"type": "NEWLINE", "value": "", "line": line})
	out.append({"type": "EOF", "value": "", "line": line})
	return out

# ============ بناء الشجرة ============
func _peek() -> Dictionary:
	return tokens[pos] if pos < tokens.size() else {"type": "EOF", "value": "", "line": 0}

func _advance() -> Dictionary:
	var t := _peek()
	pos += 1
	return t

func _check(type: String, value: String = "") -> bool:
	var t := _peek()
	if t["type"] != type:
		return false
	if value != "" and String(t["value"]) != value:
		return false
	return true

func _accept(type: String, value: String = "") -> bool:
	if _check(type, value):
		pos += 1
		return true
	return false

func _expect(type: String, value: String = "", msg := "") -> Dictionary:
	if _check(type, value):
		return _advance()
	_fail(msg if msg != "" else "فيه حاجة ناقصة في الكود.", _peek()["line"])
	return {"type": "EOF", "value": "", "line": 0}

func _parse_program() -> Array:
	var body: Array = []
	while not _check("EOF"):
		if _accept("NEWLINE"):
			continue
		if _accept("DEDENT"):
			continue
		var s := _parse_stmt()
		if error_msg != "":
			return body
		if not s.is_empty():
			body.append(s)
	return body

func _parse_block() -> Array:
	_expect("OP", ":", "لازم تحط نقطتين (:) بعد الشرط.")
	if error_msg != "":
		return []
	if _accept("NEWLINE"):
		if not _accept("INDENT"):
			_fail("لازم تسيب مسافة في أول السطر جوه البلوك.", _peek()["line"])
			return []
		var body: Array = []
		while not _check("DEDENT") and not _check("EOF"):
			if _accept("NEWLINE"):
				continue
			var s := _parse_stmt()
			if error_msg != "":
				return body
			if not s.is_empty():
				body.append(s)
		_accept("DEDENT")
		return body
	# بلوك في نفس السطر
	var single: Array = []
	var st := _parse_simple()
	if error_msg != "":
		return []
	single.append(st)
	return single

func _parse_stmt() -> Dictionary:
	var t := _peek()
	if t["type"] == "NAME":
		var kw := String(t["value"])
		if kw == "if":
			return _parse_if()
		if kw == "while":
			pos += 1
			var cond := _parse_expr()
			var body := _parse_block()
			return {"t": "while", "cond": cond, "body": body, "line": t["line"]}
		if kw == "for":
			pos += 1
			var var_name := String(_expect("NAME", "", "لازم تكتب اسم المتغير بعد for.")["value"])
			if not _accept("NAME", "in"):
				_fail("صيغة for لازم تبقى: for i in range(5):", t["line"])
				return {}
			var it := _parse_expr()
			var body2 := _parse_block()
			return {"t": "for", "var": var_name, "iter": it, "body": body2, "line": t["line"]}
		if kw == "break":
			pos += 1
			_accept("NEWLINE")
			return {"t": "break", "line": t["line"]}
		if kw == "continue":
			pos += 1
			_accept("NEWLINE")
			return {"t": "continue", "line": t["line"]}
		if kw == "pass":
			pos += 1
			_accept("NEWLINE")
			return {"t": "pass", "line": t["line"]}
		if kw == "def":
			_fail("الدوال (def) لسه مش مدعومة في النسخة دي.", t["line"])
			return {}
	return _parse_simple()

func _parse_if() -> Dictionary:
	var t := _advance()
	var branches: Array = []
	var cond := _parse_expr()
	var body := _parse_block()
	branches.append({"cond": cond, "body": body})
	var else_body: Array = []
	while _check("NAME", "elif"):
		pos += 1
		var c2 := _parse_expr()
		var b2 := _parse_block()
		branches.append({"cond": c2, "body": b2})
	if _check("NAME", "else"):
		pos += 1
		else_body = _parse_block()
	return {"t": "if", "branches": branches, "else": else_body, "line": t["line"]}

func _parse_simple() -> Dictionary:
	var t := _peek()
	# إسناد؟ NAME (=|+=|-=|*=|/=) expr
	if t["type"] == "NAME" and pos + 1 < tokens.size():
		var nxt: Dictionary = tokens[pos + 1]
		if nxt["type"] == "OP" and String(nxt["value"]) in ["=", "+=", "-=", "*=", "/="]:
			var name := String(t["value"])
			pos += 2
			var op := String(nxt["value"])
			var e := _parse_expr()
			_accept("NEWLINE")
			return {"t": "assign", "name": name, "op": op, "expr": e, "line": t["line"]}
	var e2 := _parse_expr()
	_accept("NEWLINE")
	return {"t": "expr", "expr": e2, "line": t["line"]}

func _parse_expr() -> Dictionary:
	return _parse_or()

func _parse_or() -> Dictionary:
	var left := _parse_and()
	while _check("NAME", "or"):
		pos += 1
		var right := _parse_and()
		left = {"t": "bin", "op": "or", "l": left, "r": right, "line": left["line"]}
	return left

func _parse_and() -> Dictionary:
	var left := _parse_not()
	while _check("NAME", "and"):
		pos += 1
		var right := _parse_not()
		left = {"t": "bin", "op": "and", "l": left, "r": right, "line": left["line"]}
	return left

func _parse_not() -> Dictionary:
	if _check("NAME", "not"):
		var t := _advance()
		return {"t": "unary", "op": "not", "e": _parse_not(), "line": t["line"]}
	return _parse_cmp()

func _parse_cmp() -> Dictionary:
	var left := _parse_add()
	while _peek()["type"] == "OP" and String(_peek()["value"]) in ["==", "!=", "<", ">", "<=", ">="]:
		var op := String(_advance()["value"])
		var right := _parse_add()
		left = {"t": "bin", "op": op, "l": left, "r": right, "line": left["line"]}
	return left

func _parse_add() -> Dictionary:
	var left := _parse_mul()
	while _peek()["type"] == "OP" and String(_peek()["value"]) in ["+", "-"]:
		var op := String(_advance()["value"])
		var right := _parse_mul()
		left = {"t": "bin", "op": op, "l": left, "r": right, "line": left["line"]}
	return left

func _parse_mul() -> Dictionary:
	var left := _parse_unary()
	while _peek()["type"] == "OP" and String(_peek()["value"]) in ["*", "/", "//", "%"]:
		var op := String(_advance()["value"])
		var right := _parse_unary()
		left = {"t": "bin", "op": op, "l": left, "r": right, "line": left["line"]}
	return left

func _parse_unary() -> Dictionary:
	if _peek()["type"] == "OP" and String(_peek()["value"]) in ["-", "+"]:
		var t := _advance()
		var e := _parse_unary()
		if String(t["value"]) == "-":
			return {"t": "unary", "op": "-", "e": e, "line": t["line"]}
		return e
	return _parse_atom()

func _parse_atom() -> Dictionary:
	var t := _peek()
	if t["type"] == "NUMBER":
		pos += 1
		var v: Variant = float(t["value"]) if t["float"] else int(t["value"])
		return {"t": "lit", "v": v, "line": t["line"]}
	if t["type"] == "STRING":
		pos += 1
		return {"t": "lit", "v": String(t["value"]), "line": t["line"]}
	if t["type"] == "NAME":
		pos += 1
		var name := String(t["value"])
		if name == "True":
			return {"t": "lit", "v": true, "line": t["line"]}
		if name == "False":
			return {"t": "lit", "v": false, "line": t["line"]}
		if name == "None":
			return {"t": "lit", "v": null, "line": t["line"]}
		if _check("OP", "("):
			pos += 1
			var args: Array = []
			if not _check("OP", ")"):
				args.append(_parse_expr())
				while _accept("OP", ","):
					args.append(_parse_expr())
			_expect("OP", ")", "قوس القوس ( ناقص قفل.")
			return {"t": "call", "name": name, "args": args, "line": t["line"]}
		return {"t": "name", "name": name, "line": t["line"]}
	if _accept("OP", "("):
		var e := _parse_expr()
		_expect("OP", ")", "قوس ( ناقص قفل.")
		return e
	if _accept("OP", "["):
		var items: Array = []
		if not _check("OP", "]"):
			items.append(_parse_expr())
			while _accept("OP", ","):
				items.append(_parse_expr())
		_expect("OP", "]", "قوس [ ناقص قفل.")
		return {"t": "list", "items": items, "line": t["line"]}
	_fail("مش فاهم الكود في السطر ده.", t["line"])
	return {"t": "lit", "v": null, "line": t["line"]}

# ============ التنفيذ ============
func _exec_block(body: Array) -> String:
	for s in body:
		if error_msg != "":
			return ""
		var sig := _exec(s)
		if sig != "":
			return sig
	return ""

func _exec(s: Dictionary) -> String:
	if not _tick():
		return ""
	match String(s["t"]):
		"assign":
			var val: Variant = _eval(s["expr"])
			if error_msg != "":
				return ""
			var name := String(s["name"])
			var op := String(s["op"])
			if op != "=":
				var cur: Variant = env.get(name, null)
				if cur == null:
					_fail("المتغير " + name + " مش موجود عشان تعدّل عليه.", s["line"])
					return ""
				val = _binop(op.substr(0, 1), cur, val, s["line"])
				if error_msg != "":
					return ""
			env[name] = val
			return ""
		"expr":
			_eval(s["expr"])
			return ""
		"if":
			for br in s["branches"]:
				var c: Variant = _eval(br["cond"])
				if error_msg != "":
					return ""
				if _truthy(c):
					return _exec_block(br["body"])
			return _exec_block(s["else"])
		"while":
			while true:
				if not _tick():
					return ""
				var c2: Variant = _eval(s["cond"])
				if error_msg != "":
					return ""
				if not _truthy(c2):
					break
				var sig := _exec_block(s["body"])
				if error_msg != "":
					return ""
				if sig == "break":
					break
				if sig == "continue":
					continue
			return ""
		"for":
			var it: Variant = _eval(s["iter"])
			if error_msg != "":
				return ""
			if not (it is Array):
				_fail("الـ for محتاجة قايمة أو range().", s["line"])
				return ""
			for item in it:
				if not _tick():
					return ""
				env[String(s["var"])] = item
				var sig2 := _exec_block(s["body"])
				if error_msg != "":
					return ""
				if sig2 == "break":
					break
				if sig2 == "continue":
					continue
			return ""
		"break":
			return "break"
		"continue":
			return "continue"
		"pass":
			return ""
	return ""

func _truthy(v: Variant) -> bool:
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
		return v.size() > 0
	return true

func _num(v: Variant) -> bool:
	return v is int or v is float

func _to_str(v: Variant) -> String:
	if v == null:
		return "None"
	if v is bool:
		return "True" if v else "False"
	if v is float:
		if is_equal_approx(float(v), round(float(v))):
			return str(int(round(float(v))))
		return str(v)
	if v is Array:
		var parts: Array = []
		for x in v:
			parts.append(_to_str(x))
		return "[" + ", ".join(parts) + "]"
	return str(v)

func _binop(op: String, l: Variant, r: Variant, line: int) -> Variant:
	if op == "+" and (l is String or r is String):
		var sres := _to_str(l) + _to_str(r)
		if sres.length() > MAX_STRING:
			_fail("النص بقى طويل أوي.", line)
		return sres
	if op == "*" and l is String and r is int:
		if _to_str(l).length() * int(r) > MAX_STRING:
			_fail("النص بقى طويل أوي.", line)
			return ""
		return _to_str(l).repeat(int(r))
	if op == "*" and r is String and l is int:
		return _binop("*", r, l, line)
	if not (_num(l) and _num(r)):
		_fail("مش ينفع نعمل " + op + " بين " + _to_str(l) + " و" + _to_str(r) + ".", line)
		return null
	var a := float(l)
	var b := float(r)
	var both_int := (l is int) and (r is int)
	match op:
		"+":
			return int(a + b) if both_int else a + b
		"-":
			return int(a - b) if both_int else a - b
		"*":
			return int(a * b) if both_int else a * b
		"/":
			if b == 0.0:
				_fail("مينفعش نقسم على صفر.", line)
				return null
			return a / b
		"//":
			if b == 0.0:
				_fail("مينفعش نقسم على صفر.", line)
				return null
			return int(floor(a / b))
		"%":
			if b == 0.0:
				_fail("مينفعش نقسم على صفر.", line)
				return null
			return int(a) % int(b) if both_int else fmod(a, b)
		"==":
			return l == r
		"!=":
			return l != r
		"<":
			return a < b
		">":
			return a > b
		"<=":
			return a <= b
		">=":
			return a >= b
	return null

func _eval(n: Dictionary) -> Variant:
	if not _tick():
		return null
	match String(n["t"]):
		"lit":
			return n["v"]
		"name":
			var name := String(n["name"])
			if env.has(name):
				return env[name]
			if name in ["print", "len", "range", "str", "int", "float", "abs", "min", "max"]:
				return {"__builtin": name}
			_fail("المتغير " + name + " مش معرّف. عرّفه الأول بـ " + name + " = ...", n["line"])
			return null
		"list":
			var arr: Array = []
			for item in n["items"]:
				arr.append(_eval(item))
				if error_msg != "":
					return null
			if arr.size() > MAX_LIST:
				_fail("القايمة كبيرة أوي.", n["line"])
			return arr
		"unary":
			var v: Variant = _eval(n["e"])
			if error_msg != "":
				return null
			if String(n["op"]) == "not":
				return not _truthy(v)
			if _num(v):
				return -float(v) if v is float else -int(v)
			_fail("مش ينفع ناخد سالب لنوع مش رقم.", n["line"])
			return null
		"bin":
			var op := String(n["op"])
			var l: Variant = _eval(n["l"])
			if error_msg != "":
				return null
			if op == "and":
				return _truthy(l) and _truthy(_eval(n["r"]))
			if op == "or":
				if _truthy(l):
					return true
				return _truthy(_eval(n["r"]))
			var r: Variant = _eval(n["r"])
			if error_msg != "":
				return null
			return _binop(op, l, r, n["line"])
		"call":
			return _call(String(n["name"]), n["args"], n["line"])
	return null

func _call(name: String, arg_nodes: Array, line: int) -> Variant:
	var args: Array = []
	for a in arg_nodes:
		args.append(_eval(a))
		if error_msg != "":
			return null
	match name:
		"print":
			var parts: Array = []
			for a in args:
				parts.append(_to_str(a))
			if output.size() < MAX_OUTPUT_LINES:
				output.append(" ".join(parts))
			return null
		"len":
			if args.size() != 1:
				_fail("len محتاجة قيمة واحدة.", line)
				return null
			var v: Variant = args[0]
			if v is String:
				return v.length()
			if v is Array:
				return v.size()
			_fail("len بتشتغل على نص أو قايمة.", line)
			return null
		"range":
			if args.size() == 1:
				return _range_list(0, int(args[0]), 1, line)
			if args.size() == 2:
				return _range_list(int(args[0]), int(args[1]), 1, line)
			if args.size() == 3:
				return _range_list(int(args[0]), int(args[1]), int(args[2]), line)
			_fail("range بتاخد ١ لـ٣ أرقام.", line)
			return null
		"str":
			return _to_str(args[0]) if args.size() == 1 else ""
		"int":
			if args.size() != 1:
				return 0
			var v2: Variant = args[0]
			if v2 is String:
				if String(v2).is_valid_int():
					return int(v2)
				_fail("مش رقم صحيح: " + String(v2), line)
				return null
			return int(float(v2))
		"float":
			if args.size() != 1:
				return 0.0
			var v3: Variant = args[0]
			if v3 is String:
				if String(v3).is_valid_float():
					return float(v3)
				_fail("مش رقم: " + String(v3), line)
				return null
			return float(v3)
		"abs":
			if args.size() != 1:
				return 0
			return abs(float(args[0])) if args[0] is float else absi(int(args[0]))
		"min":
			if args.size() == 1 and args[0] is Array:
				var best: Variant = null
				for x in args[0]:
					if best == null or float(x) < float(best):
						best = x
				return best
			var b2: Variant = args[0]
			for x2 in args:
				if float(x2) < float(b2):
					b2 = x2
			return b2
		"max":
			if args.size() == 1 and args[0] is Array:
				var best2: Variant = null
				for x3 in args[0]:
					if best2 == null or float(x3) > float(best2):
						best2 = x3
				return best2
			var b3: Variant = args[0]
			for x4 in args:
				if float(x4) > float(b3):
					b3 = x4
			return b3
	_fail("الدالة " + name + " مش موجودة في النسخة دي.", line)
	return null

func _range_list(a: int, b: int, step: int, line: int) -> Array:
	if step == 0:
		_fail("range محتاجة خطوة مش صفر.", line)
		return []
	if absi((b - a) / step) > MAX_LIST:
		_fail("range كبيرة أوي.", line)
		return []
	var out: Array = []
	var i := a
	if step > 0:
		while i < b:
			out.append(i)
			i += step
	else:
		while i > b:
			out.append(i)
			i += step
	return out
