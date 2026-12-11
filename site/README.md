# مسار — الموقع ولوحة التحكم (Next.js)

الصفحة التعريفية (`/`)، لوحة المدرسة (`/dashboard`)، ولوحة المنصة (`/platform`). عربي RTL.

```bash
npm install
npm run dev        # تطوير
npx next build     # بناء الإنتاج
```

تقرأ الواجهة `NEXT_PUBLIC_SUPABASE_URL` و`NEXT_PUBLIC_SUPABASE_KEY` إن وُجدتا، وترجع للمشروع التجريبي العام افتراضياً (مفتاح publishable عام بطبيعته؛ الحماية بسياسات RLS في قاعدة البيانات).

النشر: `npx vercel deploy --prod` من هذا المجلد.
