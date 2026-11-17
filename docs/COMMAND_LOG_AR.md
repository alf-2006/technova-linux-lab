# أوامر TechNova وشرحها

هذا مرجع للسكربتات وأوامر Linux المستخدمة، وليس ادعاءً بأن الطلاب نفذوا جلسة بعينها. النتائج الفعلية وتاريخ التنفيذ في [التقرير](REPORT_AR.md) وملفات [الأدلة](../evidence/README.md). شروح الوحدات في `docs/modules/`. تشغيل أوامر الإدارة يحتاج root في بيئة تدريب Ubuntu.

## الحسابات والجروبات — A

```bash
sudo bash scripts/create-users.sh
id tn_yasmin_hassan
getent group tn_finance
sudo -u tn_yasmin_hassan -- id
```

`groupadd -g ID NAME` ينشئ جروبًا بـGID ثابت بعد التأكد أن الاسم والرقم غير مستخدمين. `useradd -m -u ID -g tn_staff -G tn_finance -s /bin/bash NAME` ينشئ حساب التدريب وhome، ويحدد جروبه الأساسي والإضافي والـshell. السكربت يفحص الهوية الموجودة قبل اعتمادها، حتى لا يعيد توظيف حساب حقيقي. الحساب الجديد ليس له كلمة مرور صالحة؛ لا تُخزّنوا passwords في Git.

`usermod -aG GROUP USER` يضيف جروبًا إضافيًا دون إزالة العضويات السابقة؛ حذف `-a` قد يستبدل القائمة. `id` يوضح UID/GID/عضويات المستخدم؛ `getent` يستعلم عن قاعدة حسابات النظام. `runuser -u USER -- COMMAND` مستخدم داخل الاختبارات لتشغيل عملية فعلية بهوية الموظف، ويحتاج root؛ `sudo -u` مكافئ مناسب للعرض من حساب المدير.

## الملفات والفولدرات — B

```bash
sudo bash scripts/create-files.sh
sudo bash scripts/file-operations.sh
sudo find lab/company -maxdepth 3 -type f -print
```

`mkdir -p` ينشئ هيكلًا مع قبول وجود directories بالفعل. `printf` ينشئ محتوى تجريبيًا؛ السكربت لا يكتب فوق ملف عمل موجود. `cp -- SOURCE DEST` يعمل نسخة مع بقاء المصدر. `mv -- SOURCE DEST` ينقل الملف، أو يغير الاسم لو داخل نفس المجلد. `rm -- FILE` يحذف؛ السكربت يستهدف scratch صنعه بنفسه فقط. `--` يفصل الخيارات عن filenames ويمنع اسمًا يبدأ بـ`-` من تفسيره كoption.

كل الملفات demo؛ ملفات الرواتب والموظفين ليست بيانات أشخاص حقيقية. المسارات ذات المسافات محاطة بعلامات اقتباس، والمسارات الخطرة أو symlinks تُرفض.

## الملكية والصلاحيات — C

```bash
sudo bash scripts/set-permissions.sh
sudo bash scripts/verify-permissions.sh
sudo stat -c '%U:%G %a %n' lab/company/finance/confidential/payroll-demo.txt
namei -l "$PWD/lab/company/finance/confidential/payroll-demo.txt"
```

`chown root:tn_finance PATH` يحدد owner والجروب، و`chgrp tn_finance PATH` يغير الجروب فقط. `chmod 660 FILE` يعني read/write للمالك والجروب، ولا شيء للآخرين؛ `640` يلغي group-write. `2770` للمجلد يضيف setgid إلى `rwxrwx---`، و`2750` يعني `rwxr-x---` مع setgid. `700` لمجلد backups يمنع غير root من المرور، و`600` لملف archive يحمي محتواه.

`stat` يعطي mode وowner/group الفعليين. `namei -l` يعرض كل أجزاء المسار؛ employee يحتاج `x` في كل parent directory. `ls -ld` يعرض المجلد نفسه بدل محتوياته. لا تستخدم `chmod 777` ولا تتخذ نجاح root دليلًا على السماح لموظف.

```bash
sudo -u tn_yasmin_hassan -- cat lab/company/finance/confidential/payroll-demo.txt
sudo -u tn_mariam_mostafa -- cat lab/company/finance/confidential/payroll-demo.txt
```

الأمر الثاني **يجب أن يفشل**. كود خروج غير صفر هنا يثبت المنع المطلوب، لكن يجب قراءة الرسالة والتأكد أن السبب permission، لا اسم حساب خاطئ أو ملف غير موجود. سكربت الاختبار يتحقق أولًا من وجود البيانات والهويات المطلوبة، ثم يختبر السماح والمنع.

## البحث والـbackup — D

```bash
sudo find lab/company -type f -name '*.txt' -print
sudo grep -RIni --include='*.txt' 'demo' lab/company
sudo bash scripts/backup-company.sh --finance
sudo bash scripts/challenges.sh finance-backup
```

`find -type f` يختار ملفات عادية؛ `-name` يطابق اسمًا و`-print` يطبع المسار. `grep -RIni` يبحث recursively، يتجنب binary عبر `-I` ويضيف رقم السطر عبر `-n`، و`-i` يجعل البحث غير حساس لحالة الحروف. لا تشغّل بحثًا واسعًا في النظام أو home يحتوي أسرارًا.

`tar -czf ARCHIVE -C BASE finance` يجمع Finance ويضغطه بـgzip، ويخزن مسارات نسبية. `tar -tzf ARCHIVE` يفحص قائمة المحتوى؛ `tar -xzf ARCHIVE -C SCRATCH` يفك نسخة موثوقة في مجلد تجريبي منفصل. `sha256sum` يحسب fingerprint؛ `sha256sum -c CHECKSUM` يفحصه. `cmp` يقارن محتوى الملف الأصلي والمستعاد؛ تطابق المحتوى لا يعني تلقائيًا تطابق ownership، ولذلك تُراجع metadata أيضًا. ملف checksum بجوار archive ليس بديلًا لتوقيع أمني ضد مهاجم قادر على تغييرهما معًا.

الـbackup يستخدم أسماء فريدة، لا يكتب فوق نسخة سابقة، ولا يضم مجلد backups ضمن المصدر. لا تستخرج archive مجهولًا على root filesystem.

## المراقبة — E

```bash
sudo bash scripts/monitor-system.sh
sudo bash scripts/challenges.sh disk-usage
```

`cat /etc/os-release` يحدد التوزيعة؛ `uname` يصف kernel؛ `id` يصف هوية التنفيذ. `who/w` يعرضان login sessions إن كانت مسجلة، وقد تكون القائمة فارغة في container. `ps` يراقب عمليات مرئية للحاوية، بأعمدة لا تطبع command arguments. `free -h` يعرض الذاكرة بصيغة مقروءة وقد يعكس المضيف. `df -h` يعرض سعة filesystem، و`du -h --max-depth=1` يقارن أحجام directories؛ `sort -h` يفهم وحدات الأحجام البشرية.

## التحديات وسكربت البونص

```bash
bash scripts/setup-company.sh --dry-run
sudo bash scripts/setup-company.sh
sudo bash scripts/challenges.sh all
bash tests/run-tests.sh
sudo bash tests/run-tests.sh --integration
```

`set -Eeuo pipefail` يفعّل التعامل الصارم مع فشل الأوامر والمتغيرات غير المعرفة وفشل pipelines. هذا ليس ضمان transaction أو rollback. فحص root ومسارات اللاب وتصادم IDs يحصل قبل العمليات الحساسة. إعادة التشغيل تحافظ على محتوى demo الموجود وتعيد الصلاحيات وتنتج backup جديدًا. القفل يقلل تضارب عمليتي setup؛ لا يشغّل أعضاء الفريق provisioning بالتزامن يدويًا.

`--help` يشرح الاستعمال، وargument غير معروف يُرفض. سكربتات المشروع تستخدم عادة `0` للنجاح و`1` لخطأ البيئة/التنفيذ و`2` لاستخدام خاطئ؛ سكربت test runner قد يعرّف سياسة أوسع في help الخاص به. استخدم `bash SCRIPT --help` بدل تخمين arguments. `--integration` ليس اختبارًا read-only.

## مشاكل متوقعة

**UID/GID محجوز:** لا تغيّر حسابًا موجودًا لحل المشكلة. استخدم بيئة جديدة أو عدّل IDs في config قبل بدء اللاب ثم أعد الاختبار. **Parent directory خاص:** انقل نسخة المشروع إلى workspace تجريبي قابل للمرور، ولا تفتح home الشخصي. **Permission denied لموظف من قسم آخر:** غالبًا نتيجة صحيحة، افحص المتوقع. **أداة مفقودة:** أعد بناء devcontainer أو ثبّت dependencies في Ubuntu التجريبية فقط. **فقد حسابات بعد Rebuild:** أعد setup؛ Git لا يسترجع `/etc/passwd` أو `/etc/group`.

## تغطية التوثيق

هذا المرجع يشرح الفئات A–E، وكل تحدٍ له أمر قابل للتشغيل في الدليل. الوحدات توثق وظائفها وarguments وأخطاءها؛ اختبار الأمثلة التشغيلية الفعلية موثق منفصلًا في التقرير، وليس كل سطر توضيحي هنا سجل terminal. القالب اليدوي السابق ما زال متاحًا في `REPORT_TEMPLATE_AR.md` ليملأه الفريق بنتائج جلسته.
