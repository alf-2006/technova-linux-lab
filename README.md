# TechNova Linux Lab

Repo جاهز تبدأ منه مشروع **Linux Company Environment Setup and Administration** على GitHub Codespaces: Ubuntu 24.04، متصفح ملفات، وتيرمنال Bash. من غير Desktop أو VNC أو سيرفر واجهة إضافي.

ده **تجهيز للبيئة ونقطة بداية للتعلّم، مش حل كامل للمشروع**. حسابات الموظفين والجروبات وصلاحيات الأقسام هتنفذها بنفسك، أو تضيفها لسكربت البونص بعد ما تفهم خطواتها.

## شغّله على Codespaces

1. افتح [المستودع على GitHub](https://github.com/alf-2006/technova-linux-lab)، ثم **Code → Codespaces → Create codespace on main**. لو فيه اختيار لحجم الماكينة، ابدأ بأصغر حجم متاح؛ غالبًا 2 cores كفاية للتدريب ده.
2. استنى بناء البيئة. افتح الملفات بـ **Ctrl+Shift+E**، وافتح **Ctrl+Shift+P** واكتب **Terminal: Create New Terminal**. ممكن تستخدم **Ctrl+`** لإظهار/إخفاء التيرمنال.
3. نفّذ من فولدر المستودع:

```bash
bash scripts/check-env.sh
cat /etc/os-release
whoami
sudo -n true && echo "sudo is ready"
```

لو GitHub عرض **Recovery mode** أو فشل بناء الصورة، راجع build log قبل بداية المشروع؛ البيئة الافتراضية البديلة مش ضمان إن إعداداتنا اتطبقت.

## أقل واجهة GUI

الإعدادات في `.vscode/settings.json` بتخفي الـ Activity Bar والـ Status Bar، وبتطلب إخفاء الـ Secondary Side Bar، وبتلغي صفحة الترحيب والـ minimap. التيرمنال بيفتح كـ panel مكبّر؛ لو حالته القديمة أو نسخة VS Code ما طبقتش ده، شغّل **View: Toggle Maximized Panel** من Command Palette.

النتيجة المستهدفة: **Explorer على الشمال، والتيرمنال في باقي المساحة**. ده تبسيط لواجهة VS Code الموجودة أصلًا، مش واجهة مستقلة؛ بعض أزرار GitHub وشريط العنوان ممكن يفضلوا ظاهرين. مفيش إضافة مطلوبة للـ repo؛ إضافات حسابك الشخصية أو إعدادات Settings Sync ممكن تغيّر الشكل.

لو نافذة Chat فضلت ظاهرة، اقفل الـ Secondary Side Bar من **View → Appearance**. لو عايز تعدّل ملف، افتحه من Explorer وصغّر الـ panel تاني بنفس أمر **View: Toggle Maximized Panel**، أو عدّله من التيرمنال بـ `nano`.

اختصارات مفيدة على Windows/Linux: **Ctrl+B** لإظهار/إخفاء Explorer، و**Ctrl+Shift+E** للرجوع للملفات، و**Ctrl+Shift+P** للوصول لأي أمر. على Mac أغلب اختصارات VS Code بتستخدم Cmd بدل Ctrl؛ أسماء الأوامر نفسها ثابتة.

## الملفات اللي هتشتغل فيها

```text
.devcontainer/
  devcontainer.json          تعريف Codespaces
  Dockerfile                 Ubuntu وأدوات إدارة Linux
  post-create.sh             تجهيز فولدرات العمل فقط
.vscode/settings.json        واجهة قليلة العناصر
scripts/
  check-env.sh               فحص البيئة بدون تعديل النظام
  record-session.sh          تسجيل جلسة تيرمنال فعلية
  bonus-starter.sh           قالب غير مكتمل لسكربت البونص
lab/
  company/                   ملفات الشركة اللي هتنشئها
  backups/                   النسخ الاحتياطية اللي هتعملها
evidence/
  screenshots/               صور التنفيذ اللي هتصورها بنفسك
docs/
  PROJECT_GUIDE_AR.md         مراحل المشروع والتحديات
  COMMAND_LOG_AR.md           قالب توثيق الأوامر
  REPORT_TEMPLATE_AR.md       قالب تقرير التنفيذ
```

فولدرات `company` و`backups` بتتعمل عند أول تجهيز للبيئة، حتى لو مش ظاهرة في نسخة GitHub. اقرأ [دليل المشروع](docs/PROJECT_GUIDE_AR.md) واشتغل على بيانات تجريبية بس. أسماء حسابات وجروبات التجربة تبدأ بـ `tn_`، مثل `tn_ahmed` و`tn_it`، لتجنب الخلط مع حساب `vscode` الأساسي.

أدوات المشروع متاحة: إدارة users/groups، `chmod` و`chown` و`chgrp`، `find` و`grep`، `tar` و`gzip`، `ps` و`top` و`htop`، `df` و`du`، ومعاها `tree` و`nano` و`man` و`shellcheck` وأدوات ACL اختيارية. مفيش منافذ مطلوب تتفتح.

## سجّل التنفيذ والتسليم

قبل جلسة التدريب:

```bash
bash scripts/record-session.sh users-and-groups
```

هتدخل جلسة Bash بتسجل **الناتج الظاهر في التيرمنال** داخل `evidence/`. نفّذ الأوامر، ولما تخلص اكتب `exit`. التسجيل مش بديل للـ Screenshots المطلوبة؛ خد صور فعلية وحطها في `evidence/screenshots/`.

املأ [توثيق الأوامر](docs/COMMAND_LOG_AR.md) و[قالب التقرير](docs/REPORT_TEMPLATE_AR.md) بنتائجك الحقيقية. متكتبش كلمات سر أو API tokens في التسجيل أو التقرير. بيانات التجربة والنسخ الاحتياطية والسجلات والصور متجاهلة في Git افتراضيًا. لو محتاج ترفع دليل بعد مراجعته، أضف **الملف المقصود فقط** مثل:

```bash
git add -f evidence/screenshots/permissions-test.png
git add docs/COMMAND_LOG_AR.md docs/REPORT_TEMPLATE_AR.md scripts/bonus-starter.sh
git commit -m "Document Linux lab progress"
git push
```

ملف الصورة في المثال لازم يكون موجود فعلًا. متستخدمش `git add -f evidence/` بشكل أعمى، ومتطلعش بيانات حساسة من جهازك للتسليم.

سكربت `bonus-starter.sh` فيه TODOs فقط، وبيخرج بكود `2` للتوضيح إنه غير مكتمل. مش هيجيب البونص قبل ما تنفّذ المطلوب، تختبره، وتقدر تشرح أوامره. المشروع الأساسي 20 درجة والبونص 5 درجات، والفريق بحد أقصى 5 طلاب حسب ملف التكليف.

## مهم قبل الاعتماد على البيئة

**Codespaces هنا Ubuntu container، مش Ubuntu Desktop أو VM كاملة مستقلة.** مناسب لتجارب users/groups/files/permissions/backups. لو دكتورة المادة تشترط VM كاملة أو جلسات login تقليدية، اتأكد إن الـ container مقبول قبل التسليم. مفيش ضمان لتشغيل `systemd`، و`ps` بيعرض عمليات الـ container؛ بعض مؤشرات موارد النظام ممكن تعكس المضيف أو حدود الـ container، مش سيرفر شركة مستقل.

`who` و`w` ممكن يرجعوا من غير جلسات؛ تيرمنال VS Code مش بالضرورة جلسة login تقليدية. استخدم `id` و`whoami` لتوضيح هوية الجلسة، واشرح سبب اختلاف الناتج بدل اختلاق مستخدمين متصلين.

**اختبر الصلاحيات بهوية الموظف، مش بـ root:** استخدم `sudo -u tn_ahmed ...`. حساب `vscode` هو مدير البيئة وعنده sudo، فنجاحه في فتح ملف مش دليل إن صلاحيات الموظفين صحيحة. Explorer كمان شغال بهوية `vscode`؛ لو ظهرت Permission denied في فولدر محمي ده ممكن يكون طبيعي. متحلش المشكلة بـ `chmod 777`.

## حفظ الشغل وإعادة البناء

الملفات داخل `/workspaces` بتستمر عبر إعادة بناء الـ container، لكن تغييرات نظام التشغيل خارجه، ومنها `/etc/passwd` و`/etc/group` وحسابات الموظفين، بتتصفّر عند **Rebuild Container**. لذلك احتفظ بأوامر إنشاء الحسابات أو سكربت قابل لإعادة التشغيل. استخدم UID/GID ثابتة ومحجوزة بعد التأكد إنها فاضية، أو سجّل القيم وأعد ضبط ownership بعناية بعد إعادة البناء. Git مش بيحفظ users/groups، ولا ownership، ولا كل صلاحيات Unix. [1]

**Stop ثم Start** بيحتفظ بالشغل المحفوظ، لكنه بيوقف العمليات. حذف الـ Codespace مختلف وبيفقد الشغل المحلي اللي مش مرفوع أو محفوظ خارجه. قبل حذف أي بيئة، احفظ المستندات والسكربتات والأدلة والنسخ اللي محتاجها؛ ملف backup داخل نفس الـ Codespace مش حماية من حذف الـ Codespace كله. [2]

لما تخلص: **Ctrl+Shift+P → Codespaces: Stop Codespace**، أو افتح [Your Codespaces](https://github.com/codespaces) واضغط **… → Stop codespace**. مجرد قفل تبويب المتصفح **مش بيوقف الماكينة**. التشغيل بيستهلك من حصة Codespaces أو الفوترة حسب حسابك، والتخزين ممكن يفضل محسوب حتى وهي متوقفة. لم يتم تشغيل Codespace تلقائيًا لتجهيز هذا المستودع. [2]

## References

[1]: https://docs.github.com/en/codespaces/setting-up-your-project-for-codespaces/adding-a-dev-container-configuration/introduction-to-dev-containers "GitHub Codespaces dev container configuration and rebuild persistence"
[2]: https://docs.github.com/en/codespaces/developing-in-a-codespace/stopping-and-starting-a-codespace "Stopping and starting a codespace"
[3]: https://github.com/devcontainers/images/tree/main/src/base-ubuntu "Official Ubuntu dev container base image"
[4]: https://code.visualstudio.com/docs/editing/getting-started/userinterface "VS Code user interface and navigation"

صورة Ubuntu مبنية على الصورة الرسمية [3]، وطريقة تقليل الواجهة بتستخدم إعدادات وأوامر VS Code [4]. متطلبات التسليم والدرجات مأخوذة من ملف مشروع Linux المرفق، وليست نتائج تنفيذ للمشروع.
