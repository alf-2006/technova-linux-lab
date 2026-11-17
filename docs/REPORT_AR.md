# تقرير الاختبار الفعلي — TechNova Linux Lab

تم استكمال وتنفيذ متطلبات A–E، والتحديات الخمسة، وسكربت Bash للبونص على **Ubuntu 24.04.5 LTS** بتاريخ **17 نوفمبر 2026** داخل بيئة sandbox تجريبية. نجحت **13 مجموعة اختبار** بلا فشل أو تخطٍّ، ونجحت **100 assertion للصلاحيات** بهوية الموظفين. الفحص الثابت وحده نجح في **6 مجموعات**. مصدر النتائج: [سجل التكامل](../evidence/validation/integration.txt) و[الفحص الثابت](../evidence/validation/static.txt).

**الفريق:** [أحمد عيد](https://github.com/alf-2006)، [ياسمين رجب](https://github.com/yasmine56004-stack)، [ياسمين حسن](https://github.com/yasmeenelghazawy-hash)، [مريم مصطفى](https://github.com/mariammostafa123-mm)، [مصطفى أحمد](https://github.com/ItzFafa). ترتبط بيانات مؤلفي الـcommits بحسابات الفريق حسب توزيع وحدات المشروع. الأدلة المرفقة توثّق اختبارًا تقنيًا في بيئة تجريبية، ولا تثبت أن كل عضو نفّذ الجلسة أو فهم الأوامر بنفسه؛ يشترط التكليف قدرة كل طالب على الشرح والتنفيذ والتعديل. [التكليف الأصلي](assignment/Linux_Project_AR.pdf)

## البيئة والأوامر المنفذة

مسار الاختبار: `/workspaces/technova-linux-lab`. الأوامر الإدارية نُفذت بـsudo، واختبارات الوصول نُفذت بـrunuser أو sudo -u. أوقات screenshots والسجلات بتوقيت UTC كما يظهر داخلها. لم يتم إنشاء Codespace أو VM مدفوعة؛ إعداد Codespaces موجود في الريبو لكنه لم يُبنَ في حساب GitHub أثناء هذه المهمة.

```bash
bash scripts/check-env.sh
bash scripts/setup-company.sh --dry-run
bash tests/run-tests.sh
sudo bash scripts/setup-company.sh
sudo bash tests/run-tests.sh --integration
sudo bash scripts/challenges.sh all
sudo bash scripts/monitor-system.sh
```

تم تكرار setup واختبار حفظ تعديل داخل `it/readme.txt`. لا تعني إعادة التشغيل عدم وجود أي تغيير: الصلاحيات يعاد تطبيقها، ونسخة backup جديدة تُنشأ. [سجل الإعداد](../evidence/validation/setup.txt) يوثّق حفظ الحسابات الموجودة ونجاح الإعداد. حالة النظام والجروبات في [دليل البيئة](../evidence/validation/environment-users.txt).

## المستخدمون والملفات والصلاحيات

أُنشئت حسابات `tn_ahmed_eid` و`tn_yasmin_ragab` و`tn_yasmin_hassan` و`tn_mariam_mostafa` و`tn_mostafa_ahmed`، بمعرّفات UID 24101–24105. جروب `tn_staff` هو الأساسي، وجروبات `tn_it/tn_hr/tn_finance/tn_marketing` منفصلة، بأرقام GID 24001–24004. تحدي التعيين أنشأ `tn_newhire` بمعرّف 24106 وجروب Marketing. لم تُمنح الحسابات sudo ولم تُفعّل كلمات مرور.

هيكل الشركة يحتوي الأقسام الأربعة، و`reports` و`confidential` داخل كل قسم، ومساحة `shared`. تم تنفيذ copy وrename وmove وdelete فعلًا على scratch اصطناعي، مع حفظ الملفات السابقة. بيانات budget وpayroll وemployees كلها وهمية وليست بيانات أشخاص حقيقية.

جذر الشركة وكل قسم `2750`، والتقارير والمساحة المشتركة `2770`، والملفات العادية `660`. مجلد confidential هو `2750` وملفاته root-owned بصلاحية `640`. منع الكتابة على **جذر القسم** يحمي confidential من الاستبدال عبر المجلد الأب، وليس فقط من حذف ملف داخله. backups root-only: مجلد `700` وأرشيفات وchecksums `600`. [سجل هيكل الملفات](../evidence/validation/layout.txt)

أثبتت الاختبارات قراءة الموظف لقسمه وإنشاء تقرير ووراثة الجروب، ومنعه من بقية الأقسام ونسخ backups، وقراءة ملف confidential الخاص بقسمه دون تعديله أو استبداله. لقطة [الصلاحيات](../evidence/screenshots/02-permissions.png) تعرض قراءة Finance المسموحة، و`Permission denied` لهوية Marketing بكود خروج 1، ثم `PASS=100 FAIL=0 TOTAL=100`.

## البحث والتحديات والـbackup

`find` عرض ملفات الشركة، و`grep` أعاد تطابقات حقيقية في ملفات DEMO بعد استخدام البحث غير الحساس لحالة الحروف. الموظف الجديد كتب في Marketing ومُنع من Finance. ملف lost-file اصطناعي تم وضعه في shared ثم العثور عليه ونقله إلى Marketing، مع مقارنة المحتوى والوضع.

تم إنشاء نسخة Finance فعلية مثل `finance-20261117-212527-iYSLvQ.tar.gz`؛ هذا الاسم ظاهر في [سجل التحديات](../evidence/validation/challenges.txt)، وقد تختلف أسماء النسخ بين جلسة السجل ولقطة التصوير لأن كل تشغيل ينتج نسخة جديدة. الأرشيف مضغوط بـtar/gzip، وتم فحص قائمته وchecksum وفكه في scratch خاص، ثم مقارنة budget المستعاد بأصل الشركة دون حذف أو استبدال الأصل. اختبار التكامل يجري مقارنة مستقلة أيضًا. الأرشيفات نفسها لم تُرفع إلى Git.

التحديات الخمسة انتهت بـ`CHALLENGE_RESULT=PASS selected=all`. في لقطة أحجام السجل كان Marketing أكبر قسم بـ**52K**، مقابل Finance **28K** وIT وHR **24K** لكل منهما؛ ارتفاع Marketing نتيجة تكرار ملفات عرض lost-file. هذه قيم snapshot وليست benchmark، وتتغير بالتشغيل. `du` و`df` يقيسان شيئين مختلفين.

## المراقبة والأدلة

تم تشغيل OS/kernel/identity، وwho/w، وps بأعمدة منتقاة دون command arguments، وfree/df/du. أظهر who جلسة ubuntu بينما قائمة w لم تعرض صفوف مستخدمين؛ سُجل الناتج كما هو، ولم تُختلق جلسات موظفين. معلومات kernel والذاكرة والعمليات ضمن نطاق البيئة المرئي، ولا تثبت إدارة سيرفر شركة مستقل. [سجل المراقبة](../evidence/validation/monitoring.txt)

الأدلة تشمل خمس screenshots حقيقية من PTY عبر أداة ttyd: [البيئة والحسابات](../evidence/screenshots/01-environment.png)، [الصلاحيات](../evidence/screenshots/02-permissions.png)، [التحديات والاسترجاع](../evidence/screenshots/03-backup.png)، [المراقبة](../evidence/screenshots/04-monitoring.png)، و[الاختبارات](../evidence/screenshots/05-tests.png). هذه ليست صورًا مولدة أو mockups، وليست screenshots من جهاز الطلاب. لقطات التصوير والسجلات جُمعت في جلسات متقاربة وقد تختلف فيها أحجام الملفات وأسماء archives وأوقات العمليات.

## إصلاحات الدمج وحدود التسليم

أُصلحت أخطاء محددة خلال الدمج: تحليل حقول passwd/group، إضافة بادئة tn_ عند فحص العضوية، استدعاء fixtures قبل استخدامها، وخروج cleanup بعد انتهاء نطاق متغيراته. كذلك نُقل الاختبار من home خاص إلى workspace قابل للمرور بدل فتح صلاحيات المجلد الشخصي، وأُصلح الفحص غير الجذري بعد provisioning، وأُمنت ملفات القفل، وحُمي جذر القسم لمنع استبدال confidential. الاختبارات النهائية بعد الإصلاحات نجحت.

يوجد GitHub Actions للفحص الثابت ثم التكامل داخل runner Ubuntu مؤقت. نتيجة جلسة sandbox ليست ادعاءً بنجاح build Codespaces؛ تابعوا حالة workflow الفعلية في تبويب Actions. الوثائق تشمل شرح الأوامر ومخاطرها وطرق التشخيص وتوصيات Claude Code، ولم يتم تفعيل hooks أو plugins في حساب المستخدم.

المتبقي على الفريق قبل التسليم: إعادة التشغيل في بيئته المعتمدة، التأكد مع الدكتورة أن Ubuntu container مقبول إن كانت VM مطلوبة، مراجعة كل عضو للأوامر، والتدرّب على تغيير صغير أمامها. لم نؤكد تنفيذ الطلاب أو فهمهم، ولم نضمن الدرجة. backup داخل نفس الـCodespace لا يحمي من حذف البيئة؛ Git لا يحفظ users/groups أو ownership، لذلك يجب إعادة setup بعد Rebuild.
