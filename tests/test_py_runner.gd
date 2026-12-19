extends SceneTree

func _init() -> void:
	var R = load("res://systems/py_runner.gd")
	var cases := [
		{"code": "for i in range(1, 6):\n    print(i)\n", "out": ["1", "2", "3", "4", "5"], "err": false},
		{"code": "total = 0\nfor i in range(1, 11):\n    total = total + i\nprint(total)\n", "out": ["55"], "err": false},
		{"code": "print(1/0)\n", "out": [], "err": true},
		{"code": "x = 3\nif x > 2:\n    print(\"kbeer\")\nelse:\n    print(\"sagheer\")\n", "out": ["kbeer"], "err": false},
		{"code": "print(\"a\" + str(5))\n", "out": ["a5"], "err": false},
		{"code": "while True:\n    x = 1\n", "out": [], "err": true},
		{"code": "for i in range(1, 5):\n    print(i)\n", "out": ["1", "2", "3", "4"], "err": false},
		{"code": "total = 0\nfor i in range(1, 11):\n    total = total - i\nprint(total)\n", "out": ["-55"], "err": false},
		{"code": "x = 5\nwhile x > 0:\n    print(x)\n    x = x - 2\n", "out": ["5", "3", "1"], "err": false},
		{"code": "print(missing_name)\n", "out": [], "err": true},
	]
	var fails := 0
	for c in cases:
		var r = R.new()
		var res: Dictionary = r.run(String(c["code"]))
		var ok: bool = bool(res["ok"]) != bool(c["err"])
		var got: Array = res["output"]
		if not bool(c["err"]):
			ok = bool(res["ok"]) and got.size() == (c["out"] as Array).size()
			if ok:
				for i in got.size():
					if String(got[i]) != String((c["out"] as Array)[i]):
						ok = false
		if not ok:
			fails += 1
			print("FAIL: ", c["code"].replace("\n", " | "), " -> ok=", res["ok"], " out=", got, " err=", res["error"])
	print("TESTS: ", cases.size() - fails, "/", cases.size(), " passed")
	quit()
