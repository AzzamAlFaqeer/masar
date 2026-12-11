# مسار (Masar)

تطبيق نقل مدرسي: ولي الأمر يتابع رحلة الحافلة لحظة بلحظة، السائق يدير الرحلة من التطبيق، والمدرسة تدير الطلاب والمسارات والإشعارات من لوحة ويب. عربي RTL أولاً، مع لوحة منصة لإدارة المدارس والاشتراكات. بيانات تجريبية وهمية بالكامل — لا يوجد طلاب أو مدارس حقيقيون.

**English:** Masar is a school-transport app: guardians track the school bus live, drivers run trips from the app, and schools manage students, routes and alerts from a web dashboard, plus a platform panel for managing schools and subscriptions. Arabic-first RTL. Flutter app + Next.js website/dashboard + Supabase backend. Synthetic demo data only — no real students, schools or locations.

## الحالة

نسخة تجريبية (demo) جاهزة للعرض، منشورة على استضافة مجانية. ما تم التحقق منه بالضبط (اختبارات الصلاحيات والإعدادات، وما لم يُختبر بعد) في [docs/VERIFICATION.md](docs/VERIFICATION.md).

## روابط النسخة التجريبية

| | |
| --- | --- |
| التطبيق (ويب) | https://masar-app-gules.vercel.app |
| الموقع + لوحة المدرسة + لوحة المنصة | https://masar-dashboard-masar-school.vercel.app |

مسارات الموقع: `/` صفحة تعريفية، `/dashboard` لوحة المدرسة، `/platform` لوحة المنصة.

## لقطات

| تطبيق ولي الأمر — تتبع مباشر | تطبيق السائق — إدارة الرحلة | لوحة المدرسة |
| --- | --- | --- |
| ![ولي الأمر](docs/screenshots/f-guard-home.png) | ![السائق](docs/screenshots/f-driver.png) | ![لوحة المدرسة](docs/screenshots/f-dash-overview.png) |

## حسابات تجريبية (بيانات وهمية)

الدخول برقم الجوال عبر رمز ثابت `123456` للحسابات التجريبية:

| الرقم | الدور |
| --- | --- |
| `+966500000001` | ولي أمر — المدرسة التجريبية الأولى |
| `+966500000002` | سائق — المدرسة الأولى |
| `+966500000003` | مدير مدرسة — المدرسة الأولى |
| `+966500000004` | ولي أمر — المدرسة الثانية |
| `+966500000006` | سائق — المدرسة الثانية |
| `+966500000007` | مدير مدرسة — المدرسة الثانية |

## البنية

| المسار | الوصف |
| --- | --- |
| `lib/` | تطبيق Flutter (ولي الأمر، السائق، تتبع مباشر، إشعارات) |
| `site/` | موقع Next.js: الصفحة التعريفية + لوحة المدرسة + لوحة المنصة |
| `backend/supabase/` | مخطط قاعدة البيانات وصلاحيات RLS وإعدادات المدارس (`schema.sql`, `push.sql`, `settings.sql`) |
| `backend/functions/push-alerts/` | دالة Supabase Edge لإرسال إشعارات FCM عند إدراج تنبيه |
| `backend/test/` | مصفوفة صلاحيات حية (31 فحصاً) واختبارات الإعدادات — تعمل بحسابات تجريبية فقط |
| `docs/` | التحقق والحالة |

## التشغيل محلياً

المتطلبات: Flutter 3.x وNode.js 22+ ومشروع Supabase (للوضع الحي).

التطبيق:

```bash
flutter pub get
flutter run                        # وضع demo ببيانات وهمية داخل التطبيق
flutter run --dart-define=DEMO=false   # ضد مشروع Supabase الحي
```

الموقع ولوحة التحكم:

```bash
cd site
npm install
npm run dev                        # أو: npx next build ثم النشر
```

الواجهة تقرأ `NEXT_PUBLIC_SUPABASE_URL` و`NEXT_PUBLIC_SUPABASE_KEY` إن وُجدتا، وترجع للمشروع التجريبي العام افتراضياً (المفتاح publishable وعام بطبيعته؛ الحماية مفروضة بسياسات RLS في قاعدة البيانات).

الاختبارات الحية (تحتاج المشروع التجريبي الحي):

```bash
cd backend/test
npm i @supabase/supabase-js
node matrix.mjs                    # مصفوفة الصلاحيات: 31 فحصاً
node settings_test.mjs             # إعدادات المدارس والصلاحيات الإدارية
```

## النشر

الموقع وتطبيق الويب منشوران على Vercel (خطة Hobby مجانية):

```bash
# الموقع ولوحة التحكم
cd site && npx next build && npx vercel deploy --prod

# تطبيق الويب
flutter build web --release -o build/web-prod --dart-define=DEMO=false
cd build/web-prod && npx vercel deploy --prod
```

الخلفية: طبّق ملفات `backend/supabase/*.sql` بالترتيب من محرر SQL في Supabase، وانشر دالة الإشعارات من `backend/functions/push-alerts/`.

## القيود المعروفة

- **الرسائل النصية الفعلية غير مفعّلة.** إرسال رموز OTP الحقيقية يحتاج مزود SMS (مثل Taqnyat) عبر دالة hook مخصصة — المزود غير مدعوم أصلاً في Supabase Auth. النسخة الحالية تستخدم رموزاً ثابتة للحسابات التجريبية فقط.
- **لا توجد فوترة أو مدفوعات.** الاشتراكات سجلات إدارية فقط، بدون تحصيل.
- **الاستضافة الحالية مجانية (Vercel Hobby)** ومناسبة للعرض التجريبي غير التجاري فقط. قبل تشغيل مدرسة فعلية أو بيانات طلاب حقيقية يجب مراجعة شروط الخطة وإعدادات حماية البيانات.
- الإشعارات الفورية (FCM) مضبوطة وتم التحقق من التسليم من الطرف الخلفي؛ تأكيد الاستلام على جهاز فعلي يحتاج اختباراً على هاتف حقيقي.
- هذه نسخة عرض ولم تمر بمراجعة أمنية مستقلة. كل البيانات وهمية.
