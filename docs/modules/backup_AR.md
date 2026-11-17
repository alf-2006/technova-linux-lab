# النسخ الاحتياطي والتحديات العملية

هذا الجزء يخص `scripts/backup-company.sh` و`scripts/challenges.sh`. السكربتان تعملان من أي مجلد لأنهما تحسبان جذر المستودع من مكان السكربت، وتستخدمان واجهة `scripts/lib/common.sh` المشتركة. هذا الدليل يشرح التنفيذ المقصود فقط؛ لا يعتبر أي ناتج أدناه دليلاً على تشغيل فعلي، ويجب تسجيل الناتج الحقيقي من بيئة المختبر.

## المتطلبات وحدود الأمان

شغّل الأوامر بعد اكتمال الإعداد العام ووجود علامة المختبر والمجلدين `lab/company` و`lab/backups`:

```bash
cd /home/ubuntu/technova-linux-lab
sudo bash scripts/backup-company.sh --help
sudo bash scripts/challenges.sh --help
```

التنفيذ الفعلي يحتاج root لأن النسخ قد يقرأ ملفات خاصة ولأن اختبارات `runuser` وإنشاء `tn_newhire` تتطلب امتيازات الإدارة. لا تنفّذ السكربتين بالتوازي مع سكربتات إنشاء المستخدمين والصلاحيات. لا تُشغّل provisioning أثناء مراجعة الصياغة؛ فحص الصياغة غير مدمّر:

```bash
bash -n scripts/backup-company.sh
bash -n scripts/challenges.sh
```

السكربتان تستدعيان `tn_require_setup` و`tn_assert_lab_paths` من المكتبة المشتركة. هذه الحواجز تمنع التشغيل خارج شجرة المستودع أو على مسارات غير آمنة. لا يُقبل مسار يمر عبر symlink داخل مصدر النسخ؛ وجود رابط رمزي في شجرة المصدر يوقف النسخ بدلاً من اتباعه إلى خارج الشركة.

## `backup-company.sh`

### الاستخدام

```bash
sudo bash scripts/backup-company.sh             # كل company
sudo bash scripts/backup-company.sh --finance   # finance فقط
sudo bash scripts/backup-company.sh --help
```

بدون خيار يُنشأ الأرشيف من `lab/company`، بينما `--finance` يضم فقط `lab/company/finance`. الخيار غير المعروف أو الوسيط الإضافي خطأ استخدام ويرجع `2` عن طريق `tn_usage_error`. `--help` يرجع `0` من غير حاجة إلى حالة مختبر كاملة. فشل root أو الإعداد أو القراءة/الضغط/التحقق يرجع `1` عن طريق واجهة المكتبة أو الأمر الفاشل.

يُنشأ مجلد النسخ إن كان ضرورياً بصلاحيات `700` وملكية `root:root`. يستخدم السكربت `mktemp` داخل `lab/backups` باسم يحتوي على النطاق والتاريخ/الوقت (`YYYYmmdd-HHMMSS`) ولاحقة عشوائية؛ لذلك لا يستبدل أرشيفاً سابقاً حتى عند تساوي الثواني. لا يتم إنشاء الأرشيف في `company`:

```text
lab/backups/company-<timestamp>-<random>.tar.gz
lab/backups/company-<timestamp>-<random>.tar.gz.sha256
```

كل من الأرشيف وملف checksum يكون مملوكاً لـ`root:root` وبـmode `600`. بعد `tar -czf` يُنفّذ `tar -tzf` للتحقق من قراءة gzip وtar، ثم يُنشأ checksum بـ`sha256sum` ويُفحص بـ`sha256sum --check`. يسجل السكربت سطرين ثابتين للمسارات الفعلية، `ARCHIVE_PATH=...` و`CHECKSUM_PATH=...`، إضافة إلى سجل نجاح التحقق. استخدم المسار الذي ظهر فعلياً بدلاً من كتابة اسم تخميني في التقرير:

```bash
sudo tar -tzf /المسار/الذي/ظهر.tar.gz
sudo sha256sum --check /المسار/الذي/ظهر.tar.gz.sha256
sudo stat -c '%U:%G %a %n' /المسار/الذي/ظهر.tar.gz /المسار/الذي/ظهر.tar.gz.sha256
```

### الدوال الداخلية الموثقة

- `print_usage`: لا وسائط؛ تطبع الاستخدام وترجع `0`.
- `assert_no_source_symlinks SOURCE`: تفحص المصدر والرابط الرمزي داخل الشجرة؛ تفشل بـ`1` عبر `tn_die` عند وجود symlink.
- `create_archive SCOPE TAR_ROOT TAR_MEMBER`: تنشئ الأرشيف والـchecksum وتتحقق منهما، وتضع المسار في `BACKUP_ARCHIVE_PATH`؛ فشل الأداة يوقف السكربت بحالة `1`.
- `main [--finance|--help]`: يختار النطاق ويفرض root وحالة الإعداد وحماية المسارات؛ النجاح `0`، خطأ التشغيل `1`، وخطأ الوسيطات `2`.

## `challenges.sh`

الاستخدام بدون وسيط يساوي `all`، ويمكن تشغيل تحدٍ واحد:

```bash
sudo bash scripts/challenges.sh all
sudo bash scripts/challenges.sh newhire
sudo bash scripts/challenges.sh confidential
sudo bash scripts/challenges.sh lost-file
sudo bash scripts/challenges.sh finance-backup
sudo bash scripts/challenges.sh disk-usage
```

`--help` يرجع `0`. الاسم غير المعروف أو أكثر من وسيط يرجع `2`. التشغيل الفعلي يحتاج root وحالة المختبر؛ نجاح التحدي يرجع `0`، وأي فشل في حالة السماح/المنع أو أداة النظام يرجع `1`. كل اختبارات الوصول تستخدم `runuser` بهوية الموظف بدلاً من اختبار root الذي قد يخفي مشكلة الصلاحيات.

### البحث بـ`find` و`grep`

ينفذ `all` أولاً بحثاً حقيقياً عن ملفات `*.txt` داخل `lab/company` باستخدام `find -xdev`، ثم بحث محتوى recursive عن كلمة `demo` باستخدام `grep -RIni --include='*.txt'`. الفرق المقصود هو أن `find` يبحث في أسماء/نوع الملفات، و`grep` يبحث داخل المحتوى. عدم وجود تطابق grep (`status 1`) ليس فشل أداة في هذا العرض، بينما أخطاء القراءة أو التنفيذ الأخرى تفشل التحدي.

### الموظف الجديد والتصادم الثابت

يستخدم التحدي القيم الثابتة التالية كما في العقد:

```text
username: tn_newhire
UID:      24106
primary:  tn_staff
extra:    tn_marketing فقط
shell:    /usr/sbin/nologin
```

إذا كان `tn_newhire` موجوداً، لا يُعاد إنشاؤه ولا تُستبدل خصائصه: يُقبل فقط إذا كان UID والـprimary group والعضوية الوحيدة (`tn_staff` و`tn_marketing`) صحيحة. إذا كان الاسم غير موجود لكن UID `24106` محجوزاً لحساب آخر، يتوقف السكربت ولا يعيد استخدام الحساب. وجود مجموعات إضافية، وخصوصاً أي عضوية مميزة، يُعد تصادماً ويرفضه السكربت. عند عدم وجود أي تصادم ينفذ `useradd` مرة واحدة بحساب بلا كلمة مرور صالحة ولا home جديد.

بعد ذلك ينشئ `runuser` ملفاً تجريبياً مملوكاً للموظف في `marketing/reports` ويتحقق من الكتابة. يحاول أيضاً قراءة `finance/confidential/payroll-demo.txt`، والنجاح المتوقع لهذه المحاولة هو الرفض. ملف اختبار الكتابة مخفي وفريد ويُحذف في `EXIT`؛ لا يُحذف أي ملف سابق.

### الملف السري

يختبر التحدي قراءة ملف Finance الاصطناعي بهوية Finance المسموحة `tn_yasmin_hassan`، ثم يختبر القراءة والكتابة بهوية Marketing غير المصرح لها `tn_mariam_mostafa`. اختبار الكتابة يستخدم `test -w` فقط ولا يكتب في الملف السري، حتى لا يغيّر بيانات الشركة إذا كانت الصلاحيات خاطئة. نجاح القراءة غير المصرح بها أو صلاحية الكتابة غير المتوقعة يفشل التحدي فوراً.

### الملف المفقود والبحث عنه

ينشئ التحدي ملفاً اصطناعياً باسم فريد داخل `company/shared`، يحتفظ بنسخة مرجعية في scratch خاص، ثم يستخدم `find` للعثور عليه. إذا كان مسار الوجهة موجوداً مسبقاً، يرفض السكربت الكتابة فوقه. بعد ذلك ينقل الملف إلى `marketing/reports` بـ`mv`، ويقارن المحتوى بـ`cmp` والوضع عبر `stat`. لا يوجد `rm` لملفات الشركة؛ التنظيف يزيل فقط النسخة المرجعية الخاصة التي أنشأها هذا التشغيل.

### Finance backup/restore

يستدعي التحدي `backup-company.sh --finance` بدلاً من بناء أرشيف بديل، ويستخرج `ARCHIVE_PATH` الذي سجله التنفيذ. يقبل فقط أرشيفاً عاد من هذا التشغيل، داخل `lab/backups`، غير symlink، ومملوكاً لـroot وبـmode `600`، مع companion checksum بنفس الحماية. بعد `sha256sum --check` يستخرج الأرشيف إلى مجلد عشوائي خاص تحت `lab` بصلاحيات `700`.

الاستعادة لا تكتب فوق بيانات الشركة: يأخذ التحدي نسخة من `finance/reports/budget-demo.csv` المستخرج إلى اسم `restored-budget-demo.csv` داخل scratch، ويعرض checksum للملفين ثم يشغّل `cmp`. بهذا يكون هناك دليل مقارنة واستعادة لنسخة demo، مع بقاء `lab/company/finance/reports/budget-demo.csv` الأصلي دون حذف أو استبدال. مجلد recovery الخاص يُحذف عند الخروج.

### ترتيب أحجام المجلدات

يطبع `disk-usage` ناتجاً فعلياً من:

```bash
du -x -h --max-depth=2 lab/company | sort -h
du -x -h --max-depth=1 lab/backups | sort -h
```

الفرز يوضح أكبر المجلدات الموجودة فعلاً. `du` يقيس المساحة التي تشغلها الملفات داخل المسار، بينما `df` (إن استُخدم في جزء المراقبة) يقيس المساحة المتاحة على filesystem؛ لذلك لا يلزم أن تتساوى القيمتان. لا يستخدم السكربت `head` في هذا المسار حتى لا يسبب إيقافاً مبكراً لـ`du` مع `pipefail`.

### الدوال الداخلية الموثقة

- `print_usage`: لا وسائط؛ تطبع أسماء التحديات وترجع `0`.
- `cleanup_challenge_scratch`: لا وسائط؛ ينظف ملفات scratch التي أنشأها هذا التشغيل فقط، ويُستدعى عند الخروج.
- `require_commands COMMAND...`: يتحقق من توفر الأوامر؛ ينهي بحالة `1` عند غياب أداة.
- `require_identity USER`: يتحقق من هوية Linux المطلوبة؛ ينهي بحالة `1` إن لم توجد.
- `validate_newhire_membership USER`: يرفض المجموعات الإضافية أو المميزة؛ النجاح `0` والفشل `1`.
- `ensure_newhire`: يطبق سياسة UID/username collision الآمنة وينشئ الحساب عند الحاجة؛ النجاح `0` والفشل `1` دون repurpose لحساب موجود.
- `challenge_find_grep`: ينفذ بحث الاسم والمحتوى؛ النجاح `0` وفشل أدوات البحث `1`.
- `challenge_newhire`: يختبر كتابة Marketing ورفض قراءة Finance؛ النجاح `0` أو فشل السياسة `1`.
- `challenge_confidential`: يختبر read المسموح وread/write المرفوض؛ النجاح `0` أو فشل السياسة `1`.
- `challenge_lost_file`: ينشئ وينقل ملف demo خاصاً به ويقارن المحتوى والوضع؛ النجاح `0` أو فشل المقارنة `1`.
- `challenge_finance_backup`: ينشئ Finance archive موثوقاً ويتحقق من checksum و`cmp` في scratch؛ النجاح `0` أو فشل الثقة/الاستعادة `1`.
- `challenge_disk_usage`: يطبع ترتيب `du`؛ النجاح `0` أو فشل الأمر `1`.
- `main [all|challenge]`: يفرض root والإعداد والمسارات ويشغل الاختيار؛ `0` نجاح، `1` فشل تنفيذ، `2` خطأ استعمال.

## توثيق النتيجة الفعلية

عند التنفيذ، سجّل الأمر والتاريخ والمسارات التي طبعها السكربت والحالات `PASS`/`DENIED_EXPECTED` الحقيقية. لا تستبدل `<timestamp>` أو أي مسار بقيمة مختلقة، ولا تضع كلمات مرور أو بيانات شخصية في التقرير. إذا غابت جلسات login أو لم تتوفر أداة في الحاوية، سجّل الخطأ الحقيقي بدلاً من اختلاق نجاح.
