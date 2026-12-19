extends RefCounted
# مشاهد القصة: كل مشهد له كلام وخيارات، وكل خيار له أثر بيفضل معاك.

const SCENES := {
	"mom": {
		"who": "أمك",
		"text": "إيه يا عمر، الشغل اللي قلت عليه؟ صاحبتي بتقول الشركة دي بتدفع متأخر.",
		"choices": [
			{"text": "الشغل ماشي والفلوس في السليم.", "fx": {"mood": 6}, "flag": "mom_ok"},
			{"text": "والله لسه بدور على شغل ثابت.", "fx": {"mood": -4, "energy": 4}, "flag": "mom_honest"},
			{"text": "سيبيني في حالي، أنا عارف شغلي.", "fx": {"mood": -10}, "flag": "mom_angry"},
		],
	},
	"mom_wanted": {
		"who": "أمك",
		"text": "إيه الحكاية يا عمر؟ عسكري واقف على أول الشارع بيسأل عنك. إنت عملت إيه؟",
		"choices": [
			{"text": "مفيش حاجة يا أمي، أنا شغال عادي.", "fx": {"mood": -4}, "flag": "mom_lie"},
			{"text": "أنا عملت حاجة غلط، وأنا مسؤول عنها.", "fx": {"mood": -8, "energy": 4}, "flag": "mom_truth"},
			{"text": "سيبيني، أنا هظبطها لوحدي.", "fx": {"mood": -10}, "flag": "mom_angry2"},
		],
	},
	"mom_doubt": {
		"who": "أمك",
		"text": "إنت قلت لي إن الشغل ماشي. صاحبتي شافتك في الشارع بالليل. أصدّق مين؟",
		"choices": [
			{"text": "أنا مكنتش بعمل حاجة غلط.", "fx": {"mood": -3}, "flag": "mom_doubt_soft"},
			{"text": "آسف يا أمي، كدبت عليك.", "fx": {"mood": 6}, "flag": "mom_truth"},
			{"text": "مش وقته دلوقتي.", "fx": {"mood": -8}, "flag": "mom_angry3"},
		],
	},
	"manager": {
		"who": "المدير",
		"text": "المشروع ده لازم يخلص النهاردة. تقدر تسلّم بدري؟",
		"choices": [
			{"text": "أيوه، هسلّمه قبل نص الليل.", "fx": {"money": 150, "energy": -12}, "flag": "work_yes"},
			{"text": "مش هقدر لوحدي، محتاج حد يساعدني.", "fx": {"mood": -5}, "flag": "work_honest"},
			{"text": "أنا مش فاضي النهاردة.", "fx": {"mood": -8}, "flag": "work_no"},
		],
	},
	"deal": {
		"who": "واحد في الشارع",
		"text": "موبايل نضيف، ألف جنيه بس. مش هتلاقي أرخص من كده.",
		"choices": [
			{"text": "خلاص، خده.", "fx": {"money": -1000, "heat": 1.2, "mood": 5}, "flag": "bought_stolen"},
			{"text": "لا شكرًا، مش محتاج.", "fx": {"mood": 2}, "flag": "deal_refused"},
			{"text": "ده مسروق؟ بلاش.", "fx": {"heat": 0.5, "mood": -2}, "flag": "deal_asked"},
		],
	},
	"friend": {
		"who": "صاحبك كريم",
		"text": "عايز تركب معايا مشوار؟ عربية هتتنقل من مكان لمكان، وألف وخمسميت جنيه في إيدك آخر اليوم. مش هتسأل حاجة.",
		"choices": [
			{"text": "أنا معاك.", "fx": {"money": 1500, "heat": 2.0, "mood": 4}, "flag": "runner"},
			{"text": "إيه الحكاية بالظبط؟", "fx": {"mood": -2}, "flag": "runner_asked", "next": "friend_detail"},
			{"text": "لا، بلاش مشاكل.", "fx": {"mood": 4}, "flag": "runner_refused"},
		],
	},
	"mom_worry": {
		"who": "أمك",
		"text": "إنت راجع البيت متأخر كل يوم، وبقيت ساكت. في إيه يا عمر؟",
		"choices": [
			{"text": "شغل زيادة، مفيش حاجة.", "fx": {"mood": -2}, "flag": "mom_lie"},
			{"text": "الحقيقة: بقيت أعمل مشاوير مع كريم.", "fx": {"mood": -8}, "flag": "mom_truth"},
			{"text": "مالكيش دعوة بيا.", "fx": {"mood": -12}, "flag": "mom_angry2"},
		],
	},
	"boss_raise": {
		"who": "المدير",
		"text": "شغلك عاجبني. فيه زيادة ٦٠٠ جنيه في الشهر لو كمّلت على نفس المستوى.",
		"choices": [
			{"text": "أنا جاهز.", "fx": {"mood": 8}, "flag": "raise"},
			{"text": "عايز زيادة أكتر من كده.", "fx": {"mood": -2}, "flag": "raise_bold"},
			{"text": "أنا مش مرتاح هنا.", "fx": {"mood": -6}, "flag": "quitting"},
		],
	},
	"friend_detail": {
		"who": "صاحبك كريم",
		"text": "العربية بتتنقل من مخزن لمخزن. أنا بسوق، وإنت تقعد جنبي وتبص في المراية. لو دورية وقفتنا، إحنا بنوصّل طلبات. مش عايز أعرف أكتر من كده، وإنت كمان.",
		"choices": [
			{"text": "أنا معاك.", "fx": {"money": 1500, "heat": 2.0, "mood": 4}, "flag": "runner"},
			{"text": "لا، بلاش. مش ناقص.", "fx": {"mood": 4}, "flag": "runner_refused"},
		],
	},
	"runner_night": {
		"who": "كريم",
		"text": "الشنطة دي تروح المعادي النهاردة. خدها وإنت ماشي، ولو دورية وقفتك إنت مش شايف حاجة ومش عارف حاجة.",
		"choices": [
			{"text": "هاخدها.", "fx": {"money": 800, "heat": 3.0}, "flag": "carrying"},
			{"text": "هاتها، بس دي آخر مرة.", "fx": {"money": 800, "heat": 3.0, "mood": -4}, "flag": "carrying_last"},
			{"text": "لأ. أنا مش داخل في ده.", "fx": {"mood": -2}, "flag": "refused_carry"},
		],
	},
	"delivery": {
		"who": "كريم",
		"text": "وصلنا المخزن. الشنطة دي تدخل جوه، وإنت تقف برة وتشرب سيجارة. لو حد كلّمك، إنت مش من هنا.",
		"choices": [
			{"text": "أسلمها وأقف برة.", "fx": {"money": 700, "heat": 1.0, "mood": 3}, "flag": "delivered"},
			{"text": "أفتح الشنطة الأول وأشوف.", "fx": {"money": 700, "heat": 5.0, "mood": -8}, "flag": "peeked"},
			{"text": "أرميها وأمشي.", "fx": {"money": -800, "heat": 1.5, "mood": 5}, "flag": "dumped"},
		],
	},
	"karim_big_offer": {
		"who": "كريم",
		"text": "الشنطة اللي فاتت عدت على خير. المرة دي الحكاية أكبر: الشنطة أتقل، والفلوس ٣ آلاف. بس في كمين على الطريق، ولو اتقفشت مش هينفع تقول مش عارف.",
		"choices": [
			{"text": "أنا معاك، هات.", "fx": {"money": 3000, "heat": 6.0, "mood": 6}, "flag": "big_job"},
			{"text": "لأ. أنا خلاص وقفت.", "fx": {"mood": -2, "heat": -0.5}, "flag": "big_refused"},
			{"text": "عايز أعرف الشنطة فيها إيه الأول.", "fx": {"mood": -6, "heat": 1.0}, "flag": "big_asked"},
		],
	},
	"karim_other_guy": {
		"who": "نفسك",
		"text": "واقف على الرصيف، شفت كريم بيسلّم شنطة لواحد تاني في العربية. نفس الحركة اللي عرضها عليك بالظبط.",
		"choices": [
			{"text": "أبلغ عنه.", "fx": {"mood": -6, "heat": -1.5}, "flag": "reported_karim"},
			{"text": "أسيبها تمشي، مش شغلي.", "fx": {"mood": 2, "heat": 0.3}, "flag": "let_karim_go"},
			{"text": "أروح أكلمه وأقول له بلاش.", "fx": {"mood": -3}, "flag": "confront_karim"},
		],
	},
	"court_sentence": {
		"who": "المحكمة",
		"text": "المحكمة بتقول: «التهمة ثابتة. الحكم: سنتين.» المحامي بيهمس: «معاك كفالة تدفعها وتخرج بغرامة؟»",
		"choices": [
			{"text": "أدفع الكفالة وأخرج بغرامة.", "fx": {"mood": -6}, "flag": "prison_bail"},
			{"text": "مفيش فلوس. أتحمل الحكم.", "fx": {"mood": -10}, "flag": "prison_sentence"},
			{"text": "أطلب استئناف.", "fx": {"mood": -12, "energy": -8}, "flag": "prison_sentence"},
		],
	},
	"prison_cell": {
		"who": "جوه الزنزانة",
		"text": "زنزانة ٨ متر، ٦ سراير، ونور بينطفي ٩. قدامك سنتين. تعمل فيهم إيه؟",
		"choices": [
			{"text": "أتعلم حرفة — كهربا وسباكة.", "fx": {"energy": -6, "mood": 4}, "flag": "trade_learned"},
			{"text": "أقعد أضيع وقتي وأنا مستني.", "fx": {"mood": -6}, "flag": "wasted_time"},
			{"text": "أقرأ وأحفظ وأطلع أحسن.", "fx": {"mood": 2}, "flag": "trade_learned"},
		],
	},
	"civil_queue": {
		"who": "السجل المدني",
		"text": "الطابور واقف. قدامك ١٤ واحد، والشباك بيمشي ببطء. الموظف بيقول: «الورق كامل؟»",
		"choices": [
			{"text": "أستنى دوري بصبر.", "fx": {"money": -60, "energy": -16, "minutes": 180, "mood": -6}, "flag": "id_renewed"},
			{"text": "أدفع حاجة سريعة وأخلص.", "fx": {"money": -210, "energy": -6, "minutes": 25, "heat": 0.3}, "flag": "id_renewed"},
			{"text": "أروح بكرة الصبح بدري.", "fx": {"mood": -2}, "flag": "civil_left"},
		],
	},
	"work_night": {
		"who": "المدير (تليفون)",
		"text": "العميل عايز تعديل بكرة الصبح. تقدر تسهر عليها الليلة؟",
		"choices": [
			{"text": "هسهر عليها.", "fx": {"money": 200, "energy": -20, "mood": -6}, "flag": "hard_worker"},
			{"text": "مش هقدر الليلة، بكرة الصبح بدري.", "fx": {"mood": -3}, "flag": "set_boundary"},
			{"text": "أنا مش فاضي، دور على حد تاني.", "fx": {"mood": -8}, "flag": "work_no2"},
		],
	},
	"street_alone": {
		"who": "نفسك",
		"text": "الشوارع هادية الليلة. محفظتك فيها القليل، وبكرة يوم جديد. تعمل إيه؟",
		"choices": [
			{"text": "أرجع البيت وأنام بدري.", "fx": {"energy": 8, "mood": 3}, "flag": "slept_early"},
			{"text": "أقعد على القهوة شوية.", "fx": {"money": -30, "mood": 6, "energy": -4}, "flag": "cafe"},
			{"text": "ألف في الشارع وأشوف الدنيا.", "fx": {"mood": -2, "heat": 0.3}, "flag": "walked_around"},
		],
	},
}

static func get_scene(id: String) -> Dictionary:
	return SCENES.get(id, {})
