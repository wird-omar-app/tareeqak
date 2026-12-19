# tests/test_py_runner.gd
# اختبارات المفسّر — بتشتغل headless وبتطبع الأرقام.
extends SceneTree

func j(lines: Array) -> String:
	return "\n".join(PackedStringArray(lines)) + "\n"

func _init() -> void:
	var R = load("res://systems/py_runner.gd")
	var cases: Array = []

	# ---- 1..12 طباعة وحساب
	cases.append({"c": j(['print("Hello Omar")']), "o": ["Hello Omar"]})
	cases.append({"c": j(['print("a", "b", 3)']), "o": ["a b 3"]})
	cases.append({"c": j(['print(2 + 3)']), "o": ["5"]})
	cases.append({"c": j(['print(7 / 2)']), "o": ["3.5"]})
	cases.append({"c": j(['print(7 // 2)']), "o": ["3"]})
	cases.append({"c": j(['print(7 % 2)']), "o": ["1"]})
	cases.append({"c": j(['print(-7 % 3)']), "o": ["2"]})
	cases.append({"c": j(['print(2 ** 10)']), "o": ["1024"]})
	cases.append({"c": j(['print("kbeer" + "!" )']), "o": ["kbeer!"]})
	cases.append({"c": j(['print("ab" * 3)']), "o": ["ababab"]})
	cases.append({"c": j(['x = 5', 'x = x + 2', 'print(x)']), "o": ["7"]})
	cases.append({"c": j(['x = 5', 'x += 3', 'x -= 1', 'print(x)']), "o": ["7"]})

	# ---- 13..22 شروط
	cases.append({"c": j(['x = 3', 'if x > 2:', '    print("kbeer")', 'else:', '    print("sagheer")']), "o": ["kbeer"]})
	cases.append({"c": j(['x = 1', 'if x > 2:', '    print("kbeer")', 'elif x == 1:', '    print("wahed")', 'else:', '    print("sagheer")']), "o": ["wahed"]})
	cases.append({"c": j(['print(3 > 2)']), "o": ["True"]})
	cases.append({"c": j(['print(3 == 3.0)']), "o": ["True"]})
	cases.append({"c": j(['print("a" != "b")']), "o": ["True"]})
	cases.append({"c": j(['print(True and False)']), "o": ["False"]})
	cases.append({"c": j(['print(True or False)']), "o": ["True"]})
	cases.append({"c": j(['print(not True)']), "o": ["False"]})
	cases.append({"c": j(['x = 4', 'if x > 1 and x < 9:', '    print("yes")']), "o": ["yes"]})
	cases.append({"c": j(['print(2 in [1, 2, 3])']), "o": ["True"]})

	# ---- 23..32 حلقات
	cases.append({"c": j(['for i in range(1, 6):', '    print(i)']), "o": ["1", "2", "3", "4", "5"]})
	cases.append({"c": j(['total = 0', 'for i in range(1, 11):', '    total = total + i', 'print(total)']), "o": ["55"]})
	cases.append({"c": j(['x = 5', 'while x > 0:', '    print(x)', '    x = x - 2']), "o": ["5", "3", "1"]})
	cases.append({"c": j(['for i in range(1, 10):', '    if i == 3:', '        break', '    print(i)']), "o": ["1", "2"]})
	cases.append({"c": j(['for i in range(1, 6):', '    if i == 3:', '        continue', '    print(i)']), "o": ["1", "2", "4", "5"]})
	cases.append({"c": j(['for c in "abc":', '    print(c)']), "o": ["a", "b", "c"]})
	cases.append({"c": j(['for x in [10, 20]:', '    print(x)']), "o": ["10", "20"]})
	cases.append({"c": j(['for i in range(2):', '    for k in range(2):', '        print(i, k)']), "o": ["0 0", "0 1", "1 0", "1 1"]})
	cases.append({"c": j(['i = 0', 'while True:', '    i += 1', '    if i > 3:', '        break', 'print(i)']), "o": ["4"]})
	cases.append({"c": j(['for i in range(5):', '    pass', 'print("done")']), "o": ["done"]})

	# ---- 33..40 دوال
	cases.append({"c": j(['def add(a, b):', '    return a + b', 'print(add(2, 3))']), "o": ["5"]})
	cases.append({"c": j(['def hi(name):', '    print("hello " + name)', 'hi("omar")']), "o": ["hello omar"]})
	cases.append({"c": j(['def noret():', '    x = 1', 'print(noret())']), "o": ["None"]})
	cases.append({"c": j(['def fact(n):', '    if n <= 1:', '        return 1', '    return n * fact(n - 1)', 'print(fact(5))']), "o": ["120"]})
	cases.append({"c": j(['def f(a):', '    return a * 2', 'print(f(f(3)))']), "o": ["12"]})
	cases.append({"c": j(['def f():', '    return 1', '    print("never")', 'print(f())']), "o": ["1"]})
	cases.append({"c": j(['def f(a, b):', '    return a', 'print(f(1))']), "e": "TypeError"})
	cases.append({"c": j(['def f(n):', '    return f(n + 1)', 'print(f(0))']), "e": "RecursionError"})

	# ---- 41..50 قوائم ونصوص
	cases.append({"c": j(['a = [1, 2, 3]', 'a.append(4)', 'print(a)', 'print(len(a))']), "o": ["[1, 2, 3, 4]", "4"]})
	cases.append({"c": j(['a = [10, 20, 30]', 'print(a[0], a[-1])']), "o": ["10 30"]})
	cases.append({"c": j(['a = [3, 1, 2]', 'a.sort()', 'print(a)']), "o": ["[1, 2, 3]"]})
	cases.append({"c": j(['print(sorted([3, 1, 2]))']), "o": ["[1, 2, 3]"]})
	cases.append({"c": j(['print(sum([1, 2, 3]), min([4, 2]), max([4, 2]))']), "o": ["6 2 4"]})
	cases.append({"c": j(['print("hello".upper(), "HI".lower())']), "o": ["HELLO hi"]})
	cases.append({"c": j(['print("a,b,c".split(","))']), "o": ["['a', 'b', 'c']"]})
	cases.append({"c": j(['print("-".join(["a", "b"]))']), "o": ["a-b"]})
	cases.append({"c": j(['print("omar".replace("o", "O"))']), "o": ["Omar"]})
	cases.append({"c": j(['print(len("omar"), "omar"[0])']), "o": ["4 o"]})

	# ---- 51..58 تحويلات وقيم
	cases.append({"c": j(['print(str(5) + "a")']), "o": ["5a"]})
	cases.append({"c": j(['print(int("12") + 1)']), "o": ["13"]})
	cases.append({"c": j(['print(int(3.9), float(3))']), "o": ["3 3.0"]})
	cases.append({"c": j(['print(abs(-4), round(2.6))']), "o": ["4 3"]})
	cases.append({"c": j(['print(True, False, None)']), "o": ["True False None"]})
	cases.append({"c": j(['print([[1, 2], [3]])']), "o": ["[[1, 2], [3]]"]})
	cases.append({"c": j(['# تعليق', 'x = 1  # كمان', '', 'print(x)']), "o": ["1"]})
	cases.append({"c": j(['اسم = "عمر"', 'print("أهلاً " + اسم)']), "o": ["أهلاً عمر"]})
	cases.append({"c": j(['a = [1,', '     2,', '     3]', 'print(len(a))']), "o": ["3"]})

	# ---- f-strings (درس «المتغيرات»)
	cases.append({"c": j(['name = "Omar"', 'print(f"مرحبا {name}")']), "o": ["مرحبا Omar"]})
	cases.append({"c": j(['name = "Omar"', 'age = 25', 'print(f"مرحبا {name}")', 'print(f"عمرك هو {age} سنة")']), "o": ["مرحبا Omar", "عمرك هو 25 سنة"]})
	cases.append({"c": j(['print(f"{1 + 2}")']), "o": ["3"]})
	cases.append({"c": j(['print(f"{{}}")']), "o": ["{}"]})
	cases.append({"c": j(['x = 5', 'print(f"x={x}", "ok")']), "o": ["x=5 ok"]})
	cases.append({"c": j(['print("{}")']), "o": ["{}"]})
	cases.append({"c": j(['print(f"{missing}")']), "e": "NameError"})
	cases.append({"c": j(['print(f"{x")']), "e": "SyntaxError"})
	cases.append({"c": j(['print(f"x = {1 + }")']), "e": "SyntaxError"})

	# ---- def + return + f-string (مرجع المحرر: task_01.py)
	cases.append({"c": j(['def greet(name):', '    return f"Hello, {name}!"', 'print(greet("Omar"))']), "o": ["Hello, Omar!"]})
	cases.append({"c": j(['def greet(name):', '    return f"مرحبا {name}"', 'print(greet("عمر"))']), "o": ["مرحبا عمر"]})
	cases.append({"c": j(['def add(a, b):', '    return a + b', 'print(f"المجموع = {add(2, 3)}")']), "o": ["المجموع = 5"]})

	# ---- 59..72 أخطاء
	cases.append({"c": j(['if 1 > 0', '    print("x")']), "e": "SyntaxError"})
	cases.append({"c": j(['if 1 > 0:', 'print("x")']), "e": "IndentationError"})
	cases.append({"c": j(['print(missing_name)']), "e": "NameError"})
	cases.append({"c": j(['print(1 / 0)']), "e": "ZeroDivisionError"})
	cases.append({"c": j(['print(1 // 0)']), "e": "ZeroDivisionError"})
	cases.append({"c": j(['print("a" + 5)']), "e": "TypeError"})
	cases.append({"c": j(['a = [1]', 'print(a[5])']), "e": "IndexError"})
	cases.append({"c": j(['a = [1]', 'a.foo()']), "e": "AttributeError"})
	cases.append({"c": j(['print(int("abc"))']), "e": "ValueError"})
	cases.append({"c": j(['print("unterminated)']), "e": "SyntaxError"})
	cases.append({"c": j(['print(1 @ 2)']), "e": "SyntaxError"})
	cases.append({"c": j(['else:', '    print("x")']), "e": "SyntaxError"})
	cases.append({"c": j(['for i in range(3)', '    print(i)']), "e": "SyntaxError"})
	cases.append({"c": j(['x = 1', 'x() = 5']), "e": "SyntaxError"})
	cases.append({"c": j(['open("file.txt")']), "e": "PermissionError"})
	cases.append({"c": j(['import os']), "e": "PermissionError"})

	# ---- 73..78 حدود الموارد
	cases.append({"c": j(['while True:', '    x = 1']), "e": "RuntimeError"})
	cases.append({"c": j(['for i in range(200):', '    for k in range(200):', '        x = 1', 'print("ok")']), "o": ["ok"]})
	cases.append({"c": j(['for i in range(30000):', '    pass']), "e": "RuntimeError"})
	cases.append({"c": j(['x = 0', 'while x < 1000000:', '    x = x + 1']), "e": "RuntimeError"})
	cases.append({"c": j(['for i in range(600):', '    print(i)']), "e": "RuntimeError"})
	var long_code := ""
	for i in 320:
		long_code += "x = 1\n"
	cases.append({"c": long_code, "e": "CodeTooLong"})

	# ---- تشغيل
	var fails := 0
	var fail_lines: Array = []
	for idx in cases.size():
		var c: Dictionary = cases[idx]
		var r = R.new()
		var res: Dictionary = r.run(String(c["c"]))
		var ok := true
		var detail := ""
		if c.has("e"):
			ok = (not bool(res["ok"])) and String(res["error_kind"]) == String(c["e"])
			if not ok:
				detail = "expected error %s, got ok=%s kind=%s out=%s" % [c["e"], res["ok"], res["error_kind"], str(res["output"])]
		else:
			var got: Array = res["output"]
			var want: Array = c["o"]
			ok = bool(res["ok"]) and got.size() == want.size()
			if ok:
				for i in got.size():
					if String(got[i]) != String(want[i]):
						ok = false
						detail = "line %d: got %s want %s" % [i, String(got[i]), String(want[i])]
						break
			if not ok and detail == "":
				detail = "ok=%s err=%s out=%s" % [res["ok"], String(res["error"]).replace("\n", " / "), str(got)]
		if not ok:
			fails += 1
			fail_lines.append("#%d  %s  ->  %s" % [idx + 1, String(c["c"]).replace("\n", " | "), detail])
	print("")
	print("=========== PY RUNNER TESTS ===========")
	print("TOTAL:   ", cases.size())
	print("PASSED:  ", cases.size() - fails)
	print("FAILED:  ", fails)
	if fails > 0:
		print("---------------------------------------")
		for f in fail_lines:
			print("FAIL ", f)
	print("=======================================")
	quit(1 if fails > 0 else 0)
