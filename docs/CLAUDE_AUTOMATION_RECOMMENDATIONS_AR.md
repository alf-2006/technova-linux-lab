# توصيات Claude Code لمشروع TechNova

المشروع Bash على Ubuntu 24.04، وليس تطبيق ويب. أهم المخاطر هي تغيير حسابات النظام بالخطأ، وإعادة ضبط ownership خارج اللاب، وتسريب بيانات في الأدلة. هذه توصيات فقط؛ لم يتم تفعيل hooks أو تثبيت plugins أو إضافة MCP servers إلى حسابك.

## Hooks مناسبة

الترشيح الأول هو `PostToolUse` مع matcher يطابق `Write|Edit` ويشغّل `bash tests/run-tests.sh` من جذر المشروع. الوضع الافتراضي للاختبارات يجب أن يظل غير مغير للنظام؛ لا تشغّل `sudo` أو `--integration` بعد كل تعديل. الاختبار يجمع فحص صياغة Bash وShellCheck، فيكشف مشاكل quoting ومتغيرات غير معرفة قبل التنفيذ. حسب الوثائق، `PostToolUse` يعمل بعد الأداة، ولا يستطيع التراجع عن التعديل الذي حدث بالفعل. [1]

الترشيح الثاني هو `PreToolUse` لحماية `.env`، والمفاتيح الخاصة، وملفات النسخ الاحتياطية من القراءة/الرفع غير المقصود، ولطلب مراجعة أي أمر يعدّل مستخدمًا غير بادئ بـ`tn_` أو يستهدف مسارًا خارج `lab/`. طبّق الحماية على مدخلات منظمة ومسارات canonical، وليس بمجرد البحث عن كلمات داخل command string. الـhook وحده ليس sandbox أمنيًا. يمكن لـ`PreToolUse` منع استدعاء أداة قبل تشغيلها؛ راجع شكل المدخلات والإخراج للإصدار المثبت قبل إعداد القاعدة. [1]

## Subagents مناسبة

وكيل `linux-permissions-reviewer` يراجع `chmod/chown/chgrp` واختبارات هوية الموظف، ويبحث عن traversal failures وsymlink escapes أو وصول غير مصرح. لا يحتاج صلاحية provisioning أو push.

وكيل `bash-test-writer` يضيف اختبارات لإعادة التشغيل، collisions، `--dry-run`، واسترجاع النسخ في مجلد مؤقت. لا يشغّل root integration إلا بأمر صريح في بيئة Ubuntu تجريبية. توزيع الوكلاء الخمسة في هذه المهمة كان لتنفيذ الوحدات مرة واحدة؛ لم يتم إنشاء وكلاء دائمين باسم أعضاء الفريق.

## Skills مناسبة

مهارة `lab-safety-check` للمراجعة المتكررة: تأكيد Ubuntu، الحسابات `tn_`، جذر اللاب، عدم وجود symlinks، collision checks، وخلو الأدلة من الأسرار. مهارة `lab-evidence` لتجميع نتائج فعلية ومقارنتها بمتطلبات التكليف، مع الفصل بين screenshots حقيقية وملفات السجل. هذه أسماء مقترحة فقط، ولم يتم إنشاء ملفات SKILL.md في الريبو.

## MCP والأدوات

GitHub CLI الموجود كافٍ لمراجعة changes وCI، فلا توجد حاجة إلى MCP إضافي لمشروع بالحجم ده. لو احتجت إدارة Issues أو PRs من Claude Code، استخدم اتصال GitHub محدود الصلاحيات للريبو المقصود فقط. تجنّب MCP يشغّل أوامر root عامة؛ التنفيذ المباشر للسكربتات المدققة أوضح وأسهل للمناقشة.

استخدمنا ShellCheck بدل كتابة linter خاص: المشروع مفتوح المصدر على [GitHub](https://github.com/koalaman/shellcheck). أدوات Linux الأصلية تكفي لباقي متطلبات الإدارة. لا حاجة إلى plugins مدفوعة أو stack إضافي لهذا المشروع. يمكنك طلب إعداد عملي لإحدى التوصيات لاحقًا، أو توصيات إضافية لفئة معينة.

## References

[1]: https://code.claude.com/docs/en/hooks "Claude Code hooks reference"
[2]: https://github.com/koalaman/shellcheck "ShellCheck shell script static analysis"
[3]: https://github.com/tsl0922/ttyd "ttyd real terminal sharing; used only for temporary screenshot capture"
