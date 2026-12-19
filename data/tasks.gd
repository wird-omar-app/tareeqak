extends RefCounted
# مهام المدير: كل مهمة ليها كود بداية، ومخرجات متوقعة (الاختبار).

const TASKS := [
	{
		"id": "count",
		"title": "اطبع الأرقام من ١ لـ٥",
		"brief": "المدير: عايزين قايمة أرقام من ١ لـ٥، كل رقم في سطر لوحده. الكود اللي تحت بيطبع ٤ أرقام بس. صلّحه.",
		"starter": "for i in range(1, 5):\n    print(i)\n",
		"expected": ["1", "2", "3", "4", "5"],
		"reward": 150,
		"xp": 40,
	},
	{
		"id": "sum",
		"title": "مجموع الأرقام من ١ لـ١٠",
		"brief": "المدير: عايز مجموع الأرقام من ١ لـ١٠ يطلع في الآخر. الكود بيجمع بالسالب. صلّحه.",
		"starter": "total = 0\nfor i in range(1, 11):\n    total = total - i\nprint(total)\n",
		"expected": ["55"],
		"reward": 200,
		"xp": 60,
	},
]

static func count() -> int:
	return TASKS.size()

static func get_task(i: int) -> Dictionary:
	if i < 0 or i >= TASKS.size():
		return TASKS[TASKS.size() - 1]
	return TASKS[i]
