# TechNova Linux Lab

مشروع **Linux Company Environment Setup and Administration** لشركة TechNova Solutions، وفق تكليف جامعة برج العرب التكنولوجية — المستوى الثاني، د. إيمان شوقي. يشمل إدارة المستخدمين والجروبات، الملفات، الصلاحيات، البحث والنسخ الاحتياطي، مراقبة الموارد، التحديات العملية الخمسة، وسكربت Bash للبونص.

المشروع موزّع على أعضاء الفريق حسب الوحدات الموضحة أدناه. كل عضو لازم يراجع ويشغّل ويفهم جزءه ويقدر يعدّله وقت المناقشة. نتائج الاختبارات المرفقة توثّق حالة المشروع في بيئة تدريب، ولا تغني عن جلسة تنفيذ مستقلة للفريق.

## تشغيل سريع على Ubuntu

افتح [الريبو](https://github.com/alf-2006/technova-linux-lab) ثم **Code → Codespaces → Create codespace on main**، أو استخدم Ubuntu VM تجريبية. من جذر الريبو:

```bash
bash scripts/check-env.sh
bash scripts/setup-company.sh --dry-run
bash tests/run-tests.sh
sudo bash scripts/setup-company.sh
sudo bash scripts/challenges.sh all
sudo bash scripts/monitor-system.sh
sudo bash tests/run-tests.sh --integration
```

الأمر الرابع هو سكربت البونص الكامل: ينشئ الحسابات والجروبات والملفات، يطبق الصلاحيات، يختبرها، ويعمل backup مضغوط. الأوامر التي تستخدم `sudo` تغيّر بيئة التدريب فعليًا؛ لا تشغّلها على جهاز إنتاج. لا توجد كلمات مرور أو حسابات جديدة بصلاحيات sudo. `--dry-run` يعرض الخطة دون provisioning. بعد تعديل السكربتات شغّل الاختبارات العادية أولًا.

لو البناء دخل **Recovery mode**، راجع build log؛ البيئة الافتراضية البديلة ليست دليلًا على نجاح إعداد Ubuntu. عند نسخ المشروع لجهاز آخر، حسابات Linux والـownership لا تنتقل مع Git؛ أعد تشغيل setup. عند حجز UID/GID بالفعل، السكربت يوقف التنفيذ بدل التعدي على الحساب الموجود.

## الفريق وحسابات التدريب

- **[أحمد عيد](https://github.com/alf-2006):** إنشاء المستخدمين والجروبات، فحص تصادمات UID/GID، وملكية `common.sh` وتنسيق `setup-company.sh` الآمن (القفل، الترتيب، وidempotence)، مع البونص من طرف إلى طرف وتكامل/CI؛ حساب التدريب `tn_ahmed_eid` في `tn_it`.
- **[مصطفى أحمد](https://github.com/ItzFafa):** `chown/chgrp/chmod` و`setgid` ومبدأ أقل امتياز، صلاحيات `confidential` والنسخ root-only، وعزل المستخدمين في `verify-permissions` واختبارات القبول والرفض الأمنية؛ حساب التدريب `tn_mostafa_ahmed` في `tn_it`.
- **[ياسمين رجب](https://github.com/yasmine56004-stack):** إنشاء هيكل المجلدات والملفات وعمليات `copy/move/rename/delete`؛ حساب التدريب `tn_yasmin_ragab` في `tn_hr`.
- **[ياسمين حسن](https://github.com/yasmeenelghazawy-hash):** مراقبة النظام (`ps/free/df/du/who/w`) وقراءة الأدلة الناتجة؛ حساب التدريب `tn_yasmin_hassan` في `tn_finance`. مسؤولية الصلاحيات السابقة موثقة الآن ضمن نطاق مصطفى أحمد.
- **[مريم مصطفى](https://github.com/mariammostafa123-mm):** `find/grep` والنسخ الاحتياطي و`checksum` وعمليات الاستعادة؛ تتشاور مع مصطفى أحمد في سياسة حماية النسخ root-only؛ حساب التدريب `tn_mariam_mostafa` في `tn_marketing`.

راجعوا [مصفوفة المهام وحدود التسليم](docs/TEAM_TASKS_AR.md) قبل الدمج. التقسيم هنا لدراسة أجزاء المشروع، وليس شرطًا أن يكون قسم حساب التدريب مطابقًا لمسؤولية كتابة الوحدة. كل الحسابات أعضاء `tn_staff` ولها جروب قسم واحد. تحدي التعيين يضيف `tn_newhire` إلى Marketing. الأسماء تمثل هويات تدريب محلية فقط، ولا تنشئ حسابات GitHub أو SSH.

## الملفات الأساسية

```text
config/team.conf               تعريف الحسابات والأقسام وUID/GID
scripts/lib/common.sh          مسارات آمنة وفحوص مشتركة
scripts/setup-company.sh       سكربت البونص الكامل
scripts/bonus-starter.sh        رابط توافق مع اسم القالب القديم
scripts/create-users.sh        حسابات وجروبات تدريب
scripts/create-files.sh        هيكل الشركة وملفات وهمية
scripts/file-operations.sh     copy/move/rename/delete بأمان
scripts/set-permissions.sh     chown/chgrp/chmod
scripts/verify-permissions.sh  اختبار الوصول بهوية الموظفين
scripts/backup-company.sh      backup كامل أو Finance فقط
scripts/challenges.sh          السيناريوهات العملية الخمسة
scripts/monitor-system.sh      النظام والجلسات والعمليات والمساحة
tests/run-tests.sh             فحص آمن افتراضيًا؛ --integration مع root
.github/workflows/linux-lab.yml اختبارات CI على Ubuntu
lab/company/                  بيانات التشغيل، ليست ضمن Git
lab/backups/                  نسخ خاصة، ليست ضمن Git
docs/modules/                 شرح عربي لكل وحدة
```

الإعداد القديم لواجهة VS Code الخفيفة محفوظ: Explorer وتيرمنال، من غير Desktop/VNC أو واجهة ويب للمشروع. **Ctrl+Shift+E** للملفات و**Ctrl+`** للتيرمنال؛ ممكن تكبّر الـpanel بأمر **View: Toggle Maximized Panel**.

## سياسة الصلاحيات

أقسام `it/hr/finance/marketing` لها جروب مستقل. جذر كل قسم `2750` لمنع استبدال مجلد السرية من الأب، ومجلد `reports` قابل للكتابة لأعضاء القسم فقط (`2770`). مجلدات `confidential` للقراءة والمرور بدون كتابة للجروب (`2750`) وملفاتها `640` بمالك root. الملفات العادية `660`. مجلد `shared` متاح لأعضاء `tn_staff`. النسخ الاحتياطية root-only: المجلد `700` والملفات `600`.

رقم `2` في `2770` يفعّل setgid حتى ترث الملفات الجديدة جروب القسم؛ **لا يضمن group-write تلقائيًا**، لأن `umask` المستخدم ما زال يؤثر في mode. لا تستخدم `chmod 777`. اختبارات الصلاحيات تستخدم `runuser` بهوية الموظف؛ نجاح root في قراءة ملف لا يثبت صحة العزل. النسخ داخل نفس البيئة لا تحمي من حذف الـCodespace كله؛ انقل نسخة مهمة لمكان مستقل بعد مراجعتها.

## الأدلة والتسليم

اقرأ [دليل التشغيل والمناقشة](docs/PROJECT_GUIDE_AR.md)، و[شرح الأوامر](docs/COMMAND_LOG_AR.md)، و[تقرير الاختبار الفعلي](docs/REPORT_AR.md)، و[فهرس الأدلة](evidence/README.md). الأدلة تخص جلسة اختبار في Ubuntu sandbox؛ ليست إثباتًا لتنفيذ كل عضو أو تشغيل Codespaces فعلًا. أعيدوا الاختبارات في بيئتكم قبل التسليم.

لتسجيل تدريبكم:

```bash
bash scripts/record-session.sh permissions-practice
# نفّذوا أوامر الجزء الخاص بكم ثم exit
```

خذوا screenshots فعلية، ولا تعرضوا token أو كلمة مرور. ملفات runtime متجاهلة في Git افتراضيًا؛ لا تستخدموا `git add -f evidence/` أو ترفعوا backups بالكامل. أضيفوا دليلًا محددًا فقط بعد مراجعته. يوجد [قالب تقرير للفريق](docs/REPORT_TEMPLATE_AR.md) لتسجيل نتائجهم الفعلية، منفصل عن تقرير جلسة الاختبار المرفقة. [توصيات Claude Code](docs/CLAUDE_AUTOMATION_RECOMMENDATIONS_AR.md) إرشادية فقط ولم تفعّل إعدادات بحسابكم.

## حدود البيئة وحفظ العمل

Codespaces هنا Ubuntu **container**، وليس Desktop/VM كاملة. `who` و`w` قد لا يسجلان جلسات VS Code، و`ps` يعرض نطاق عمليات الحاوية. مؤشرات الذاكرة والنواة قد تعكس المضيف. لو المادة تشترط VM، تأكدوا أن الـcontainer مقبول. [1]

إعادة بناء الـcontainer تحتفظ عادة بمساحة `/workspaces` لكن حسابات النظام خارجها تحتاج إعادة إنشاء، مع إعادة تطبيق ownership. Git لا يحفظ users/groups أو صلاحيات Unix الكاملة. Stop/Start مختلف عن Rebuild/Delete. أوقفوا Codespace عند الانتهاء؛ قفل تبويب المتصفح وحده لا يوقف الماكينة، وقد يبقى التخزين محسوبًا. لم يتم إنشاء Codespace مدفوع تلقائيًا هنا. [1] [2]

المشروع الأساسي **20 درجة** والبونص **5 درجات** وفق ملف التكليف، وليس ضمانًا للدرجة. كل عضو يُقيَّم على فهمه وقدرته على التنفيذ والشرح والتعديل.

## أدوات مفتوحة المصدر

فحص Bash يستخدم [ShellCheck](https://github.com/koalaman/shellcheck). لقطات الدليل التقطت من تيرمنال فعلي بواسطة [ttyd](https://github.com/tsl0922/ttyd) كأداة تصوير مؤقتة فقط؛ ليست dependency أو خدمة مطلوبة لتشغيل اللاب. شكرًا لمطوري الأداتين؛ يمكن دعمهم بمتابعة المشاريع أو وضع star.

## References

[1]: https://docs.github.com/en/codespaces/setting-up-your-project-for-codespaces/adding-a-dev-container-configuration/introduction-to-dev-containers "Codespaces dev containers and rebuild persistence"
[2]: https://docs.github.com/en/codespaces/developing-in-a-codespace/stopping-and-starting-a-codespace "Stopping and starting a codespace"
