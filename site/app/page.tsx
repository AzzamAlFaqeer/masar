import Link from "next/link";

const features = [
  ["01", "تتبع لحظي", "موقع الحافلة يتحرك على الخريطة مباشرة، بلا تحديث ولا اتصالات."],
  ["02", "إشعار الصعود والنزول", "السائق يضغط زرا واحدا، فيصلك التنبيه مع الوقت فورا."],
  ["03", "تسجيل الغياب", "ابنك غائب اليوم؟ ضغطة واحدة تبلغ السائق قبل أن يصل."],
  ["04", "وقت الاستلام لكل محطة", "لكل بيت وقت استلام محسوب، وتنبيه اقتراب بالدقائق التي تختارها."],
  ["05", "زر الطوارئ", "بلاغ السائق يظهر فورا في لوحة المدرسة، باللون الأحمر."],
  ["06", "لوحة للمدرسة", "الطلاب والسائقون والمركبات والمسارات وتقرير اليوم في مكان واحد."],
];

const steps = [
  ["للمدرسة", "تضيف الطلاب والمسارات والسائقين من لوحة التحكم، وتعطي كل ولي أمر رمز ابنه."],
  ["لولي الأمر", "يسجّل بجواله، يضيف أبناءه بالرمز، ويتابع الرحلة صباحا وظهرا."],
  ["للسائق", "يفتح رحلته، يبدأ مشاركة الموقع، ويؤكد صعود ونزول كل طالب بضغطة."],
];

export default function Home() {
  return (
    <div className="wrap">
      <nav className="nav">
        <div className="logo"><i /> مسار</div>
        <div style={{ display: "flex", gap: 12 }}>
          <Link className="btn ghost" href="#features">الميزات</Link>
          <Link className="btn" href="/dashboard">لوحة المدرسة</Link>
        </div>
      </nav>

      <header className="hero">
        <div>
          <span className="pill sun">نسخة تجريبية</span>
          <h1 style={{ marginTop: 14 }}>وصّل ابنك بأمان،<br />وأنت مطمئن.</h1>
          <p>تابع رحلة الحافلة لحظة بلحظة، واعرف متى صعد ومتى وصل. تصميم عربي بسيط، ولوحة خفيفة للمدرسة والمشغل.</p>
          <div className="row">
            <Link className="btn sun" href="/dashboard">جرّب لوحة المدرسة</Link>
            <Link className="btn ghost" style={{ color: "#fff", borderColor: "#ffffff40" }} href="#features">كيف يعمل</Link>
          </div>
        </div>
        <div className="phone">
          <span className="pill">الحافلة في الطريق</span>
          <div className="status" style={{ marginTop: 10 }}>
            <small style={{ color: "#ffffffaa" }}>تصل إلى بيت يوسف</small>
            <b>5 <span style={{ fontSize: 16, color: "#ffffffbb", fontWeight: 400 }}>دقائق</span></b>
          </div>
          <svg viewBox="0 0 100 70" style={{ width: "100%", marginTop: 10, borderRadius: 18, background: "#efe7d7" }}>
            <polyline points="10,62 10,43 28,43 28,28 52,28 52,46 74,46 74,18 90,10" fill="none" stroke="#10282c33" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />
            <polyline points="10,62 10,43 28,43 28,28" fill="none" stroke="#10282c" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />
            <circle cx="28" cy="28" r="4.5" fill="#f2b33d" stroke="#fff" strokeWidth="1.5" />
            <circle cx="90" cy="10" r="4" fill="#e5604d" stroke="#fff" strokeWidth="1.5" />
          </svg>
        </div>
      </header>

      <section className="section" id="features">
        <h2>كل ما يحتاجه الأهل والمدرسة</h2>
        <p className="sub">إصدار أول مركّز: تتبع، صعود ونزول، تنبيهات، سائق موثّق، وطوارئ. الدفع والاشتراكات لاحقا.</p>
        <div className="grid3">
          {features.map(([i, t, d]) => (
            <div className="card" key={t}><div className="ico">{i}</div><h3>{t}</h3><p>{d}</p></div>
          ))}
        </div>
      </section>

      <section className="section">
        <h2>كيف يعمل</h2>
        <p className="sub">ثلاثة أدوار، تطبيق واحد للأهل والسائق، ولوحة للمدرسة.</p>
        <div className="grid3">
          {steps.map(([t, d]) => (
            <div className="card" key={t}><h3>{t}</h3><p>{d}</p></div>
          ))}
        </div>
      </section>

      <footer className="foot">مسار اسم مؤقت. البيانات في هذا الموقع تجريبية.</footer>
    </div>
  );
}
