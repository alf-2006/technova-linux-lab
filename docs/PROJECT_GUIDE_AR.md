# دليل التشغيل والمناقشة — TechNova

ابدأ ببيئة Ubuntu تجريبية، من جذر المشروع، وبعد مراجعة الكود. تشغيل السكربتات ذات `sudo` ينشئ حسابات تدريب فعلية ويغيّر صلاحيات ملفات `lab/`. الحسابات مقفولة لكلمات المرور وليس لها sudo. لا تختبر على ملفات شخصية أو جهاز إنتاج.

## 1. الفحص ثم الإعداد

```bash
pwd
cat /etc/os-release
bash scripts/check-env.sh
bash scripts/setup-company.sh --dry-run
bash tests/run-tests.sh
sudo bash scripts/setup-company.sh
```

الـsetup يعمل من أي working directory لأنه يحسب جذر الريبو من موضع السكربت. أسماء الأقسام والحسابات والـUID/GID في `config/team.conf`، وهي إعدادات موثوقة تُقرأ كـBash، وليست مدخلات عامة من الإنترنت. لا تعدّل IDs بعد إنشاء حسابات وملفات دون خطة migration.

راجع [وحدة الحسابات](modules/users_AR.md) و[وحدة الملفات](modules/files_AR.md). إعادة setup لا يفترض أن تمسح ملفاتك أو تكتب فوق محتوى demo موجود، لكنها تعيد تطبيق سياسة الصلاحيات، وتنتج backup جديدًا. هي ليست transaction كاملة: لو توقفت مرحلة، قد تكون المراحل السابقة نُفّذت؛ أصلح الخطأ وأعد التشغيل.

## 2. تأكيد الهوية والهيكل

```bash
id tn_ahmed_eid
id tn_yasmin_ragab
id tn_yasmin_hassan
id tn_mariam_mostafa
id tn_mostafa_ahmed
getent group tn_staff
getent group tn_finance
sudo find lab/company -maxdepth 3 -type f -print
```

`id user` يستعلم عن عضويات الحساب المسجلة. `runuser -u user -- command` يشغّل عملية جديدة بهوية التدريب، فلا تعتمد على جروبات shell قديمة. `useradd -m` ينشئ home و`-s /bin/bash` يحدد shell. كلمة مرور مقفولة لا تعني أن root لا يستطيع تجربة الهوية بـrunuser.

شغّل العرض الخاص بالعمليات الأساسية:

```bash
sudo bash scripts/file-operations.sh
```

هذا العرض يستعمل scratch تجريبيًا: copy يترك الأصل، move يغير مكان الملف، rename يغير اسمه، وdelete يزيل ملف العرض فقط. احذر من `rm`؛ لا يوجد ضمان استرجاع بدون backup.

## 3. الملكية والصلاحيات

```bash
sudo ls -ld lab/company/finance lab/company/finance/confidential
sudo ls -l lab/company/finance/confidential/payroll-demo.txt
namei -l "$PWD/lab/company/finance/confidential/payroll-demo.txt"
sudo bash scripts/verify-permissions.sh
```

`chmod` يحدد bits، و`chown` يحدد المالك، و`chgrp` يحدد الجروب. `x` على directory يعني المرور والبحث، لا تشغيله. جروب Finance لا يستطيع تعديل ملف confidential؛ المجلد نفسه يمنع إنشاء/حذف/استبدال الملفات، وليس الملف وحده.

للعرض المباشر أمام المدرّس:

```bash
sudo -u tn_yasmin_hassan -- cat lab/company/finance/confidential/payroll-demo.txt
sudo -u tn_mariam_mostafa -- cat lab/company/finance/confidential/payroll-demo.txt
```

الأول يفترض أن ينجح، والثاني يفترض أن يعرض Permission denied. الأمر الثاني خروجُه غير صفر **نجاحٌ لسياسة المنع**. لا تغيّر الصلاحيات كي ينجح. لا تستخدم root لاختبار المنع. راجع [وحدة الصلاحيات](modules/permissions_AR.md).

لو كل اختبارات الهوية فشلت، افحص المسار الأب بـ`namei -l`: وضع repo داخل home خاص `750` قد يمنع أي موظف من الوصول حتى لو ملف القسم مضبوط. الحل المناسب هو workspace تجريبي قابل للمرور مثل `/workspaces/...`، وليس فتح مجلدك الشخصي للجميع أو تنفيذ `chmod 777`.

## 4. البحث والنسخ والاسترجاع

```bash
sudo find lab/company -type f -name '*.txt' -print
sudo grep -RIni --include='*.txt' 'demo' lab/company
sudo bash scripts/backup-company.sh --finance
sudo bash scripts/challenges.sh lost-file
sudo bash scripts/challenges.sh finance-backup
```

`find` يبحث وفق اسم أو metadata، بينما `grep` يبحث في المحتوى. فحص `tar -tzf` يثبت إمكانية listing، لكنه وحده ليس اختبار restore. تحدي Finance يفك نسخة **مولدة داخل اللاب** في scratch خاص ويقارن المحتوى، دون حذف budget الأصلي أو استخراج archive غير موثوق فوق النظام.

ملفات الـbackup وchecksum للمدير فقط. لتفقد archive استخدم الاسم الفعلي المطبوع، ولا تنسخ placeholder إلى التقرير. النسخة الموجودة بجوار الشركة ليست off-site backup. راجع [وحدة البحث والنسخ](modules/backup_AR.md).

## 5. التحديات الخمسة

```bash
sudo bash scripts/challenges.sh all
```

يمكن تشغيل كل سيناريو مستقلًا: `newhire` يضيف `tn_newhire` إلى Marketing ويثبت حقه في قسمه ومنعه من Finance. `confidential` يختبر السماح والرفض. `lost-file` يصنع ملفًا وهميًا في مكان غلط ثم يبحث عنه وينقله لمكانه. `finance-backup` ينشئ archive ويفحصه ويختبر استعادة نسخة demo. `disk-usage` يعرض ترتيب أحجام directories.

## 6. المراقبة والاختبارات

```bash
sudo bash scripts/monitor-system.sh
sudo bash tests/run-tests.sh --integration
```

`df` يقيس مساحة filesystem، و`du` يجمع استخدام المسارات؛ ليس مطلوبًا تطابقهما. `who/w` قد لا يظهران أي login في container. لا تختلق مستخدمين متصلين. المراقبة تعرض أعمدة آمنة من `ps` دون command-line arguments قد تحمل tokens. راجع [وحدة المراقبة والاختبارات](modules/monitoring_AR.md).

الاختبار العادي لا يعمل provisioning. `--integration` ينفّذ setup والتحديات فعليًا؛ شغّله فقط في Ubuntu تجريبي. GitHub Actions بيئة اختبار مستقلة؛ نجاح sandbox ليس تصريحًا بأن build Codespaces جُرّب.

## 7. تقسيم المناقشة الفردية

أحمد عيد (`alf-2006`) يشرح `groupadd/useradd/usermod` وتصادمات UID/GID، ثم `common.sh` و`setup-company.sh` والقفل والترتيب وidempotence، ويقود شرح البونص من طرف إلى طرف وواجهة التكامل/CI. مصطفى أحمد (`ItzFafa`) يشرح `chown/chgrp/chmod` و`setgid` ومبدأ أقل امتياز، وصلاحيات `confidential` والنسخ root-only، ويقود اختبارات القبول والرفض وعزل المستخدمين في `verify-permissions`. ياسمين رجب (`yasmine56004-stack`) تعرض إنشاء المجلدات والملفات والفرق بين `copy` و`move` و`rename` وحدود `delete` في scratch. ياسمين حسن (`yasmeenelghazawy-hash`) تشرح `ps/free/df/du/who/w` وكيفية قراءة الأدلة دون اختلاق جلسات أو نتائج. مريم مصطفى (`mariammostafa123-mm`) تشرح `find/grep/tar/gzip/sha256sum` وتعرض الاستعادة، مع تسليم أسئلة حماية النسخ root-only إلى مصطفى أحمد.

التفاصيل العملية وحدود التسليم موضحة في [مصفوفة المهام](TEAM_TASKS_AR.md)، و[تسليم الأمن](modules/security_handover_AR.md)، و[تسليم التكامل](modules/integration_handover_AR.md). لا يغيّر هذا التقسيم هويات الأقسام في `config/team.conf`؛ هو توزيع مسؤوليات مراجعة وشرح فقط.

كل عضو يراجع الجزء **ويشغّله بنفسه**. التقرير المرفق يوثّق جلسة اختبار في بيئة تجريبية، ولا يغني عن مراجعة الفريق أو يثبت تنفيذ كل عضو وفهمه للأوامر؛ يجب تسجيل جلسة التدريب الفعلية قبل العرض.

## 8. التسليم

استخدموا [توثيق الأوامر](COMMAND_LOG_AR.md) كمرجع شرح، و[التقرير الفعلي](REPORT_AR.md) لمعرفة ما اختُبر في هذه المهمة، و[قالب التقرير](REPORT_TEMPLATE_AR.md) لنتائج جلسة الفريق. احفظوا screenshots حقيقية من بيئتكم وسجّلوا وقتها وأوامرها. افحصوا الأدلة للأسرار قبل الرفع؛ Git لا يحفظ حسابات Linux والملكية والـpermissions كاملة.

المطلوب بيئة شغّالة وأوامر موثقة وأدلة وتقرير قصير؛ سكربت البونص يجب أن يعمل وأن تكونوا قادرين على شرحه وتعديله وقت المناقشة. تأكدوا مع الدكتورة هل Ubuntu container مقبول أم VM كاملة لازمة.
