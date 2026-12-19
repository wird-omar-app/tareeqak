# Simulator : Programming Life — source

لعبة محاكاة حياة ثلاثية الأبعاد بمحرك **Godot 4.8**، واجهة عربية (مصر)، شرطة مصرية، اقتصاد بالجنيه المصري، وبطاقة رقم قومي خيالية.

## فتح المشروع
1. نزّل **Godot 4.8 stable** (النسخة القياسية، مش .NET).
2. افتح `project.godot` من جذر المجلد ده.
3. المشروع بيدخل على شاشة البداية مباشرة (F6 على `scenes/main.tscn` أو F5).

## شجرة المجلدات
```
project.godot          إعدادات المشروع (مقاس الشاشة 1280×720، stretch=canvas_items، aspect=expand)
export_presets.cfg     إعدادات تصدير أندرويد (versionName من application/config/version)
scenes/                المشهد الرئيسي main.tscn
scripts/               كل منطق اللعبة (main.gd = المشهد والحالة، + سكربتات مساعدة)
systems/               أنظمة فرعية (نظام الجريمة مثلًا)
data/                  بيانات ثابتة (أسئلة، تعريفات)
tests/                 سكربتات تصوير/فحص آلية (بتتشاف بـ--script)
ASSET_SOURCES.md       مصادر الأصول ومقاساتها
DESIGN_START_FLOW.md   تصميم شاشة البداية
STATE.md               حالة الشغل والقواعد المتّفق عليها
```

## اللي **مش** موجود في الـzip
الملفات الثقيلة اتشالت عشان الحجم. المجلدات دي لازم تتحط جانب `project.godot` بنفس المسارات:

| المجلد | المحتوى |
|---|---|
| `assets/` | موديلات GLB (شخصيات، أثاث، عربيات)، تكسترات PNG/WebP، خطوط TTF |
| `assets/fonts/` | NotoSansArabic (Regular/Bold/Medium) |
| `assets/people/`, `assets/tripo/`, `assets/furniture/` | موديلات GLB |
| `assets/street/`, `assets/decor/`, `assets/ui/` | تكسترات |

من غير المجلدات دي المشروع بيفتح لكن الشخصيات والأثاث مش هيظهروا (بيتعوّضوا ببدائل هندسية في الكود).

## الأرقام
- ملفات `.gd`: ٤٣
- إجمالي أسطر `.gd`: ١٢٬٧٧٧
- كل الملفات النصية: ٥٢

## ملاحظات تقنية
- النسخة مصدر واحد: `application/config/version` في `project.godot`، والختم على الشاشة بيقراه، والـexport بياخده في `versionName`.
- ضبط الرسم: `_merge_static()` بتدمج الميشات الثابتة حسب الماتيريال (اللون والـUV محسوبين في الفيرتكس) → ٣١٥ draw call في الشارع.
- الوجوه من غير ملامح (قاعدة دينية، مش تفضيل شكلي) — `_blank_face()`.
