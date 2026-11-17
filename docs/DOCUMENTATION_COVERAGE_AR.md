# تغطية التوثيق والتحقق

يحتوي `scripts/` على 13 ملف Bash: مكتبة مشتركة، و12 entrypoint بينها فحص البيئة وتسجيل الجلسة الأصليان. إضافةً إلى ذلك يوجد `tests/run-tests.sh` وتعريف `config/team.conf`. التوثيق الحالي يشرح التشغيل العام، arguments، الأخطاء، exit codes، وسياسة إعادة التشغيل وحدود Ubuntu container.

واجهات المكتبة `tn_log/tn_die/tn_usage_error/tn_require_root/tn_path_is_safe_dir/tn_assert_lab_paths/tn_init/tn_require_setup` موثقة في تعليقات `common.sh`، مع الوسائط وآثار الحالة وسلوك الخطأ. الوحدة الخاصة بالحسابات تشرح البونص والـwrapper والهوية. وحدات الملفات والصلاحيات والنسخ والمراقبة تشرح entrypoints والوظائف الداخلية الخاصة بها. هذه shell functions ليست HTTP API، فلا توجد OpenAPI أو docstrings Python مطلوبة.

[مرجع الأوامر](COMMAND_LOG_AR.md) يغطي فئات التكليف A–E. [دليل التشغيل](PROJECT_GUIDE_AR.md) يجمع التسلسل والسيناريوهات والمناقشة. [التقرير](REPORT_AR.md) يوثّق النتائج الفعلية، بينما القالب اليدوي محفوظ لجلسة الفريق. [توصيات Claude Code](CLAUDE_AUTOMATION_RECOMMENDATIONS_AR.md) توصيات فقط، لا إعدادات تم تطبيقها.

تم التحقق بـ`bash -n` وShellCheck على سكربتات المشروع والاختبار، ثم تشغيل `--help` وargument غير معروف للواجهات التي يشملها test runner، وفحص dry-run على fixture مستقل، وتشغيل setup والتكرار والتحديات والمراقبة واختبارات الوصول والـbackup/restore على Ubuntu فعلي. الجلسة الأخيرة سجلت 6 مجموعات ثابتة و13 مجموعة تكامل و100 assertion للصلاحيات بلا فشل.

هذا تقرير **نطاق** التوثيق، وليس نسبة آلية لأسطر التعليقات أو ادعاءً أن كل command snippet منفرد شُغّل حرفيًا. الأمثلة داخل الوحدات تتضمن أوامر تشخيص وplaceholders تشرح كيفية الاستخدام؛ الدليل الفعلي هو ملفات `evidence/validation/` والصور. سكربت تسجيل الجلسة الأصلي يتطلب terminal تفاعليًا وليس ضمن help matrix الخاصة بالوحدات الجديدة.
