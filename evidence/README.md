# أدلة التنفيذ الفعلي

الأدلة هنا من جلسة اختبار على Ubuntu 24.04.5 LTS داخل sandbox بتاريخ 17 نوفمبر 2026، في `/workspaces/technova-linux-lab`. ليست إثباتًا لتنفيذ كل عضو في الفريق أو تشغيل Codespaces. الأوقات داخل الصور بتوقيت UTC. البيانات كلها demo؛ لا توجد passwords أو tokens مقصودة في الأدلة.

## Screenshots حقيقية

- [01 — Ubuntu وحسابات الفريق والجروبات](screenshots/01-environment.png).
- [02 — modes وقراءة Finance المسموحة ورفض Marketing و100 اختبار صلاحيات](screenshots/02-permissions.png).
- [03 — الموظف الجديد والعثور على الملف وFinance checksum/restore](screenshots/03-backup.png).
- [04 — النظام والجلسات والعمليات والذاكرة والمساحة](screenshots/04-monitoring.png).
- [05 — الفحص الثابت والتكاملي ونتائج التشغيل](screenshots/05-tests.png).

تم تصوير تيرمنال PTY فعلي بواسطة [ttyd](https://github.com/tsl0922/ttyd) وChromium، وليس رسم صورة من نص أو استخدام AI لتوليد screenshot. أداة ttyd كانت مؤقتة بوضع القراءة فقط؛ ليست جزءًا من dependencies أو خدمة المشروع. لقطة الاختبارات تختصر individual tn_* assertions من العرض، والسجل النصي يحتفظ بالنتائج الكاملة. أسماء الأرشيفات وأوقات/أحجام النظام قد تختلف بين جلسات التصوير والتسجيل.

## سجلات النص

[environment-users.txt](validation/environment-users.txt) يثبت Ubuntu والمسار والحسابات والجروبات. [layout.txt](validation/layout.txt) يعرض الهيكل والملكية والأوضاع. [setup.txt](validation/setup.txt) يسجل تشغيل bonus كاملًا. [static.txt](validation/static.txt) يسجل 6 مجموعات فحص ثابت، و[integration.txt](validation/integration.txt) يسجل 13 مجموعة تكامل مع 100 assertion صلاحيات بلا فشل. [challenges.txt](validation/challenges.txt) يسجل السيناريوهات الخمسة والبحث والـbackup/restore وترتيب du، و[monitoring.txt](validation/monitoring.txt) يسجل موارد النظام.

ملفات TXT ليست screenshots ولا بديلًا عنها. الأرشيفات وبيانات الشركة runtime غير مرفوعة. الأدلة المحددة هنا روجعت ثم أضيفت إلى Git بشكل صريح، بينما `.gitignore` يظل يحمي باقي evidence وlab من الرفع العشوائي.

## جلسة الفريق

```bash
bash scripts/record-session.sh permissions-practice
```

ينشئ الأمر سجل terminal محليًا. اكتب `exit` للإنهاء، وخذ صورًا من بيئتك فعلًا. راجع الملف قبل الرفع، ولا تستخدم `git add -f evidence/` بالكامل. احتفظ بنسخة مهمة من الأدلة خارج Codespace قبل حذفه، واملأ `docs/REPORT_TEMPLATE_AR.md` بنتائج جلسة الفريق الفعلية، دون تغيير هوية أو مصدر جلسة الاختبار المرفقة.
