"use client";
import { useEffect, useMemo, useState } from "react";
import { supabase } from "../../lib/supabase";

type Stop = { seq: number; name: string; lat: number; lon: number; student_id: string | null };
type Tab = "overview" | "students" | "drivers" | "routes" | "reports" | "settings";
type SettingsRow = {
  org_id: string; app_name: string; color_primary: string; color_accent: string; color_bg: string;
  sms_provider: string; sms_sender_name: string | null; sms_enabled: boolean; sms_credentials_secret_id: string | null;
  subscription_plan: string; subscription_status: string; subscription_valid_until: string | null;
};
type EventRow = { id: string; kind: string; at: string; students: { full_name: string } | null };
type StudentRow = { id: string; full_name: string; grade: string | null };
type DriverRow = { profile_id: string; license_valid_until: string | null; verified_at: string | null; profiles: { full_name: string } | null; vehicles: { plate: string; model: string | null; seats: number } | null };
type RouteRow = {
  id: string;
  name: string;
  vehicles: { plate: string } | null;
  drivers: { profiles: { full_name: string } | null } | null;
  route_stops: Stop[];
  trips: { id: string; status: string; trip_live: { lat: number; lon: number; updated_at: string } | null }[];
};

const statusLabel: Record<string, [string, string]> = {
  active: ["في الطريق", ""],
  scheduled: ["لم تبدأ", "coral"],
  completed: ["اكتملت", ""],
  cancelled: ["ملغاة", "coral"],
};

export default function Live() {
  const [session, setSession] = useState<boolean | null>(null);
  const [phone, setPhone] = useState("+966500000003");
  const [code, setCode] = useState("");
  const [step, setStep] = useState<"phone" | "code">("phone");
  const [err, setErr] = useState("");
  const [orgName, setOrgName] = useState("");
  const [routes, setRoutes] = useState<RouteRow[]>([]);
  const [tab, setTab] = useState<Tab>("overview");
  const [students, setStudents] = useState<StudentRow[]>([]);
  const [drivers, setDrivers] = useState<DriverRow[]>([]);
  const [events, setEvents] = useState<EventRow[]>([]);
  const [emergency, setEmergency] = useState<string | null>(null);
  const [showAdd, setShowAdd] = useState(false);
  const [nm, setNm] = useState(""); const [gr, setGr] = useState(""); const [rid, setRid] = useState(""); const [stop, setStop] = useState("");
  const [addMsg, setAddMsg] = useState("");
  const [showRoute, setShowRoute] = useState(false);
  const [rnm, setRnm] = useState(""); const [rkd, setRkd] = useState("morning"); const [rdrv, setRdrv] = useState("");
  const [cfg, setCfg] = useState<SettingsRow | null>(null);
  const [appName, setAppName] = useState("مسار");
  const [cPrimary, setCPrimary] = useState("#10282C"); const [cAccent, setCAccent] = useState("#F2B33D"); const [cBg, setCBg] = useState("#F6F0E6");
  const [smsProvider, setSmsProvider] = useState("none"); const [smsSender, setSmsSender] = useState(""); const [smsKey, setSmsKey] = useState(""); const [smsOn, setSmsOn] = useState(false);
  const [setMsg, setSetMsg] = useState("");

  function applyTheme(s: { color_primary: string; color_accent: string; color_bg: string }) {
    const r = document.documentElement.style;
    r.setProperty("--night", s.color_primary);
    r.setProperty("--sun", s.color_accent);
    r.setProperty("--sand", s.color_bg);
  }

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => setSession(!!data.session));
    const { data: sub } = supabase.auth.onAuthStateChange((_e, s) => setSession(!!s));
    return () => sub.subscription.unsubscribe();
  }, []);

  async function load() {
    const [{ data: org }, { data: r }] = await Promise.all([
      supabase.from("organizations").select("name").limit(1),
      supabase
        .from("routes")
        .select(
          "id,name,vehicles(plate),drivers(profiles!drivers_profile_id_fkey(full_name)),route_stops(seq,name,lat,lon,student_id),trips(id,status,trip_live(lat,lon,updated_at))",
        )
        .order("name"),
    ]);
    const day = new Date(); day.setHours(0, 0, 0, 0);
    const [{ data: st }, { data: dr }, { data: ev }] = await Promise.all([
      supabase.from("students").select("id,full_name,grade").order("full_name"),
      supabase.from("drivers").select("profile_id,license_valid_until,verified_at,profiles!drivers_profile_id_fkey(full_name),vehicles(plate,model,seats)"),
      supabase.from("stop_events").select("id,kind,at,students(full_name)").gte("at", day.toISOString()).order("at", { ascending: false }),
    ]);
    setStudents((st as StudentRow[]) ?? []);
    setDrivers((dr as unknown as DriverRow[]) ?? []);
    setEvents((ev as unknown as EventRow[]) ?? []);
    setOrgName(org?.[0]?.name ?? "");
    setRoutes((r as unknown as RouteRow[]) ?? []);
    const { data: s } = await supabase.from("org_settings").select("*").limit(1);
    const row = (s?.[0] as SettingsRow) ?? null;
    setCfg(row);
    if (row) {
      setAppName(row.app_name); setCPrimary(row.color_primary); setCAccent(row.color_accent); setCBg(row.color_bg);
      setSmsProvider(row.sms_provider); setSmsSender(row.sms_sender_name ?? ""); setSmsOn(row.sms_enabled);
      applyTheme(row);
    }
  }

  async function saveSettings() {
    setSetMsg("");
    if (!cfg) return;
    if (smsKey.trim()) {
      const { error } = await supabase.rpc("save_sms_credentials", { p_provider: smsProvider, p_sender_name: smsSender.trim() || null, p_api_key: smsKey.trim() });
      if (error) { setSetMsg("تعذر حفظ مفتاح المزود: " + error.message); return; }
      setSmsKey("");
    }
    const { error } = await supabase.from("org_settings").update({
      app_name: appName.trim() || "مسار", color_primary: cPrimary, color_accent: cAccent, color_bg: cBg,
      sms_provider: smsProvider, sms_sender_name: smsSender.trim() || null, sms_enabled: smsOn,
    }).eq("org_id", cfg.org_id);
    if (error) { setSetMsg("تعذر الحفظ: " + error.message); return; }
    applyTheme({ color_primary: cPrimary, color_accent: cAccent, color_bg: cBg });
    setSetMsg("تم الحفظ. الألوان مطبقة الآن على اللوحة، وتظهر في التطبيق عند فتحه من جديد.");
    await load();
  }

  useEffect(() => {
    if (!session) return;
    load();
    supabase
      .from("alerts")
      .select("title,body")
      .eq("severity", "emergency")
      .order("created_at", { ascending: false })
      .limit(1)
      .then(({ data }) => { if (data && data.length > 0) setEmergency(`${data[0].title} — ${data[0].body}`); });
    const ch = supabase
      .channel("dash-live")
      .on("postgres_changes", { event: "*", schema: "public", table: "trip_live" }, () => load())
      .on("postgres_changes", { event: "INSERT", schema: "public", table: "alerts", filter: "severity=eq.emergency" }, (p) => {
        const r = p.new as { title?: string; body?: string };
        setEmergency(`${r.title ?? "بلاغ طوارئ"} — ${r.body ?? ""}`);
      })
      .subscribe();
    return () => {
      supabase.removeChannel(ch);
    };
  }, [session]);

  async function send() {
    setErr("");
    const { error } = await supabase.auth.signInWithOtp({ phone });
    if (error) setErr("تعذر إرسال الرمز"); else setStep("code");
  }
  async function verify() {
    setErr("");
    const { error } = await supabase.auth.verifyOtp({ phone, token: code, type: "sms" });
    if (error) setErr("الرمز غير صحيح");
  }

  const kpis = useMemo(() => {
    const trips = routes.flatMap((r) => r.trips ?? []);
    const active = trips.filter((t) => t.status === "active").length;
    const students = routes.reduce((n, r) => n + (r.route_stops ?? []).filter((s) => s.student_id).length, 0);
    return [["الحافلات النشطة", `${active} / ${routes.length}`], ["الطلاب على المسارات", String(students)], ["المسارات", String(routes.length)], ["تحديث مباشر", "Realtime"]];
  }, [routes]);

  if (session === null) return <main className="main"><p>...</p></main>;

  if (!session)
    return (
      <div className="dash" style={{ gridTemplateColumns: "1fr" }}><main className="main" style={{ display: "grid", placeItems: "center" }}>
        <div className="card" style={{ width: 380 }}>
          <h3 style={{ marginTop: 0 }}>دخول المدرسة</h3>
          <p style={{ marginBottom: 14 }}>أدخل رقم الجوال المسجل لدى المدرسة (نسخة تجريبية: رقم اختبار برمز ثابت).</p>
          {step === "phone" ? (
            <>
              <input dir="ltr" value={phone} onChange={(e) => setPhone(e.target.value)} style={{ width: "100%", padding: 12, borderRadius: 12, border: "1px solid #ddd", fontSize: 16 }} />
              <button onClick={send} style={btn}>إرسال الرمز</button>
            </>
          ) : (
            <>
              <input dir="ltr" inputMode="numeric" placeholder="123456" value={code} onChange={(e) => setCode(e.target.value)} style={{ width: "100%", padding: 12, borderRadius: 12, border: "1px solid #ddd", fontSize: 16 }} />
              <button onClick={verify} style={btn}>دخول</button>
            </>
          )}
          {err && <p style={{ color: "#b9402f", marginTop: 10 }}>{err}</p>}
        </div>
      </main></div>
    );

  // stylised map from real coordinates
  const all = routes.flatMap((r) => r.route_stops ?? []);
  const lats = all.map((s) => s.lat), lons = all.map((s) => s.lon);
  const minLa = Math.min(...lats), maxLa = Math.max(...lats), minLo = Math.min(...lons), maxLo = Math.max(...lons);
  const px = (lo: number) => 8 + ((lo - minLo) / Math.max(maxLo - minLo, 1e-9)) * 84;
  const py = (la: number) => 62 - ((la - minLa) / Math.max(maxLa - minLa, 1e-9)) * 54;

  const nav: [Tab, string][] = [["overview", "نظرة عامة"], ["students", "الطلاب"], ["drivers", "السائقون والمركبات"], ["routes", "المسارات"], ["reports", "التقارير"], ["settings", "الإعدادات"]];
  const side = (
    <aside className="side">
      <div className="logo" style={{ marginBottom: 18 }}><i /> مسار</div>
      {nav.map(([k, label]) => (
        <a key={k} className={tab === k ? "on" : ""} onClick={() => setTab(k)} style={{ cursor: "pointer" }}>{label}</a>
      ))}
      <a href="/" style={{ marginTop: "auto" }}>العودة للموقع</a>
    </aside>
  );
  const banner = emergency ? (
    <div style={{ background: "#c0453a", color: "#fff", borderRadius: 16, padding: "12px 18px", marginBottom: 16, display: "flex", alignItems: "center", gap: 12 }}>
      <strong style={{ flex: 1 }}>{emergency}</strong>
      <button onClick={() => setEmergency(null)} style={{ background: "rgba(255,255,255,.2)", color: "#fff", border: 0, borderRadius: 10, padding: "6px 12px", cursor: "pointer" }}>إخفاء</button>
    </div>
  ) : null;

  const head = (title: string) => (
    <div className="top">
      <div><small style={{ color: "var(--ink2)" }}>{orgName} (تجريبي)</small><h1>{title}</h1></div>
      <span className="pill">مباشر</span>
      <button onClick={() => supabase.auth.signOut()} style={{ ...btn, width: "auto", marginTop: 0, background: "#fff", color: "#10282c", border: "1px solid #ddd" }}>خروج</button>
    </div>
  );
  const stopOf = (sid: string) => routes.flatMap((r) => r.route_stops ?? []).find((x) => x.student_id === sid)?.name ?? "-";
  const routeOf = (sid: string) => routes.find((r) => (r.route_stops ?? []).some((x) => x.student_id === sid))?.name ?? "-";
  const fmt = (d: string | null) => (d ? d : "-");

  async function addStudent() {
    setAddMsg("");
    const { error } = await supabase.rpc("add_student", {
      nm, gr, rid: rid || null, stop_name: stop || null, lat: 24.79, lon: 46.67,
    });
    if (error) { setAddMsg("تعذرت الإضافة"); return; }
    setNm(""); setGr(""); setStop(""); setShowAdd(false);
    await load();
  }

  const inp: React.CSSProperties = { width: "100%", padding: 10, borderRadius: 10, border: "1px solid #ddd", fontSize: 14, marginTop: 6 };

  if (tab === "students")
    return (
      <div className="dash">{side}<main className="main">{banner}{head("الطلاب")}
        <div style={{ marginBottom: 14 }}>
          <button onClick={() => setShowAdd(!showAdd)} style={{ ...btn, width: "auto", marginTop: 0 }}>{showAdd ? "إلغاء" : "إضافة طالب"}</button>
        </div>
        {showAdd && (
          <div className="card" style={{ marginBottom: 14 }}>
            <h3 style={{ marginTop: 0 }}>طالب جديد</h3>
            <input value={nm} onChange={(e) => setNm(e.target.value)} placeholder="اسم الطالب" style={inp} />
            <input value={gr} onChange={(e) => setGr(e.target.value)} placeholder="الصف (اختياري)" style={inp} />
            <select value={rid} onChange={(e) => setRid(e.target.value)} style={inp}>
              <option value="">بدون مسار بعد</option>
              {routes.map((r) => <option key={r.id} value={r.id}>{r.name}</option>)}
            </select>
            {rid && <input value={stop} onChange={(e) => setStop(e.target.value)} placeholder="اسم نقطة الاستلام (مثل: بيت أحمد)" style={inp} />}
            <button onClick={addStudent} disabled={!nm.trim()} style={{ ...btn, width: "auto", marginTop: 10 }}>حفظ</button>
            {addMsg && <p style={{ color: "#c0453a" }}>{addMsg}</p>}
            <p style={{ color: "var(--ink2)", fontSize: 12, marginBottom: 0 }}>موقع النقطة تجريبي (وسط الرياض) — يُحدَّث لاحقا من خريطة.</p>
          </div>
        )}
        <div className="card"><table>
          <thead><tr><th>الاسم</th><th>الصف</th><th>المسار</th><th>نقطة الاستلام</th></tr></thead>
          <tbody>
            {students.length === 0 && <tr><td colSpan={4}>لا يوجد طلاب.</td></tr>}
            {students.map((s) => <tr key={s.id}><td>{s.full_name}</td><td>{s.grade ?? "-"}</td><td>{routeOf(s.id)}</td><td>{stopOf(s.id)}</td></tr>)}
          </tbody></table></div></main></div>
    );
  if (tab === "drivers")
    return (
      <div className="dash">{side}<main className="main">{banner}{head("السائقون والمركبات")}
        <div className="card"><table>
          <thead><tr><th>السائق</th><th>المركبة</th><th>المقاعد</th><th>انتهاء الرخصة</th><th>التحقق</th></tr></thead>
          <tbody>
            {drivers.length === 0 && <tr><td colSpan={5}>لا يوجد سائقون.</td></tr>}
            {drivers.map((d) => (
              <tr key={d.profile_id}><td>{d.profiles?.full_name ?? "-"}</td><td>{d.vehicles ? `${d.vehicles.plate}${d.vehicles.model ? " • " + d.vehicles.model : ""}` : "-"}</td><td>{d.vehicles?.seats ?? "-"}</td><td>{fmt(d.license_valid_until)}</td><td><span className={`pill ${d.verified_at ? "" : "coral"}`}>{d.verified_at ? "موثق" : "بانتظار التحقق"}</span></td></tr>
            ))}
          </tbody></table></div></main></div>
    );
  async function addRoute() {
    const { error } = await supabase.rpc("add_route", {
      nm: rnm, driver: rdrv || null, veh: null, lat: 24.72, lon: 46.69, kd: rkd,
    });
    if (error) return;
    setRnm(""); setShowRoute(false);
    await load();
  }

  if (tab === "routes")
    return (
      <div className="dash">{side}<main className="main">{banner}{head("المسارات")}
        <div style={{ marginBottom: 14 }}>
          <button onClick={() => setShowRoute(!showRoute)} style={{ ...btn, width: "auto", marginTop: 0 }}>{showRoute ? "إلغاء" : "إضافة مسار"}</button>
        </div>
        {showRoute && (
          <div className="card" style={{ marginBottom: 14 }}>
            <h3 style={{ marginTop: 0 }}>مسار جديد</h3>
            <input value={rnm} onChange={(e) => setRnm(e.target.value)} placeholder="اسم المسار (مثل: مسار الصباح - حي النرجس)" style={inp} />
            <select value={rkd} onChange={(e) => setRkd(e.target.value)} style={inp}>
              <option value="morning">صباحي</option>
              <option value="afternoon">ظهيرة</option>
            </select>
            <select value={rdrv} onChange={(e) => setRdrv(e.target.value)} style={inp}>
              <option value="">بدون سائق بعد</option>
              {drivers.map((d) => <option key={d.profile_id} value={d.profile_id}>{d.profiles?.full_name}</option>)}
            </select>
            <button onClick={addRoute} disabled={!rnm.trim()} style={{ ...btn, width: "auto", marginTop: 10 }}>حفظ</button>
            <p style={{ color: "var(--ink2)", fontSize: 12, marginBottom: 0 }}>تُضاف نقطة المدرسة تلقائيا؛ أضف الطلاب ونقاطهم من صفحة الطلاب.</p>
          </div>
        )}
        <div style={{ display: "grid", gap: 16 }}>
          {routes.length === 0 && <div className="card">لا توجد مسارات.</div>}
          {routes.map((r) => (
            <div className="card" key={r.id}>
              <h3 style={{ marginTop: 0 }}>{r.name}</h3>
              <p>{r.vehicles?.plate ?? "-"} • {r.drivers?.profiles?.full_name ?? "-"}</p>
              <ol style={{ margin: "12px 0 0", paddingInlineStart: 20 }}>
                {[...(r.route_stops ?? [])].sort((a, b) => a.seq - b.seq).map((s) => <li key={s.seq} style={{ padding: "4px 0" }}>{s.name}</li>)}
              </ol>
            </div>
          ))}
        </div></main></div>
    );

  if (tab === "settings") {
    const planAr: Record<string, string> = { trial: "تجريبية", basic: "أساسية", pro: "احترافية", enterprise: "مؤسسات" };
    const subAr: Record<string, string> = { active: "نشط", past_due: "متأخر السداد", cancelled: "ملغي", expired: "منتهي" };
    const provAr: Record<string, string> = { none: "غير متصل", taqnyat: "تقنيات (Taqnyat)", twilio: "Twilio", unifonic: "يونيفونيك (Unifonic)" };
    return (
      <div className="dash">{side}<main className="main">{banner}{head("الإعدادات")}
        <div style={{ display: "grid", gap: 16 }}>
          <div className="card">
            <h3 style={{ marginTop: 0 }}>الهوية والألوان</h3>
            <p style={{ color: "var(--ink2)", marginTop: 0 }}>اسم التطبيق وألوانه، تُحفظ هنا وتُطبق على اللوحة والتطبيق بدون تعديل الكود.</p>
            <label>اسم التطبيق<input value={appName} onChange={(e) => setAppName(e.target.value)} style={inp} /></label>
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: 12, marginTop: 10 }}>
              <label>اللون الرئيسي<input type="color" value={cPrimary} onChange={(e) => setCPrimary(e.target.value)} style={{ ...inp, padding: 2, height: 44 }} /></label>
              <label>لون التمييز<input type="color" value={cAccent} onChange={(e) => setCAccent(e.target.value)} style={{ ...inp, padding: 2, height: 44 }} /></label>
              <label>لون الخلفية<input type="color" value={cBg} onChange={(e) => setCBg(e.target.value)} style={{ ...inp, padding: 2, height: 44 }} /></label>
            </div>
          </div>
          <div className="card">
            <h3 style={{ marginTop: 0 }}>الرسائل النصية (SMS)</h3>
            <p style={{ color: "var(--ink2)", marginTop: 0 }}>اربط اشتراك مزود الرسائل الخاص بالمدرسة. المفتاح يُحفظ مشفرا ولا يظهر بعد الحفظ. الإرسال الفعلي يتطلب اشتراكا مدفوعا لدى المزود.</p>
            <label>المزود
              <select value={smsProvider} onChange={(e) => setSmsProvider(e.target.value)} style={inp}>
                {Object.entries(provAr).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label>اسم المرسل (مسجل لدى هيئة الاتصالات)<input dir="ltr" value={smsSender} onChange={(e) => setSmsSender(e.target.value)} placeholder="MASAR-DEMO" style={inp} /></label>
            <label>مفتاح API {cfg?.sms_credentials_secret_id ? "(محفوظ — أدخل مفتاحا جديدا فقط للتبديل)" : ""}<input dir="ltr" type="password" value={smsKey} onChange={(e) => setSmsKey(e.target.value)} placeholder={cfg?.sms_credentials_secret_id ? "••••••••" : "ألصق المفتاح هنا"} style={inp} /></label>
            <label style={{ display: "flex", alignItems: "center", gap: 8, marginTop: 12 }}>
              <input type="checkbox" checked={smsOn} onChange={(e) => setSmsOn(e.target.checked)} />
              تفعيل إرسال الرسائل (يتطلب مزودا ومفتاحا محفوظين)
            </label>
            <p style={{ marginTop: 10 }}>الحالة: <span className={`pill ${cfg?.sms_enabled ? "" : "coral"}`}>{cfg?.sms_enabled ? `مفعل عبر ${provAr[cfg.sms_provider] ?? cfg.sms_provider}` : "غير مفعل"}</span></p>
          </div>
          <div className="card">
            <h3 style={{ marginTop: 0 }}>اشتراك المدرسة</h3>
            <p style={{ color: "var(--ink2)", marginTop: 0 }}>تديره المنصة من لوحة تحكم المنصة؛ يظهر هنا للاطلاع فقط.</p>
            <table><tbody>
              <tr><td>الباقة</td><td><b>{planAr[cfg?.subscription_plan ?? "trial"]}</b></td></tr>
              <tr><td>الحالة</td><td><span className={`pill ${cfg?.subscription_status === "active" ? "" : "coral"}`}>{subAr[cfg?.subscription_status ?? "active"]}</span></td></tr>
              <tr><td>صالح حتى</td><td>{cfg?.subscription_valid_until ?? "-"}</td></tr>
            </tbody></table>
          </div>
          <div>
            <button onClick={saveSettings} style={{ ...btn, width: "auto", marginTop: 0 }}>حفظ الإعدادات</button>
            {setMsg && <p style={{ color: setMsg.startsWith("تم") ? "#2c8c6e" : "#b9402f", marginTop: 10 }}>{setMsg}</p>}
          </div>
        </div></main></div>
    );
  }

  if (tab === "reports") {
    const kindAr: Record<string, string> = { boarded: "صعد", dropped: "نزل", absent: "غائب", arrived: "وصلت الحافلة" };
    const boarded = events.filter((e) => e.kind === "boarded").length;
    const absent = events.filter((e) => e.kind === "absent").length;
    const dropped = events.filter((e) => e.kind === "dropped").length;
    return (
      <div className="dash">{side}<main className="main">{banner}{head("تقرير اليوم")}
        <div className="kpis">
          <div className="kpi"><b>{boarded}</b><span>صعود</span></div>
          <div className="kpi"><b>{dropped}</b><span>نزول</span></div>
          <div className="kpi"><b>{absent}</b><span>غياب</span></div>
        </div>
        <div className="card"><table>
          <thead><tr><th>الطالب</th><th>الحدث</th><th>الوقت</th></tr></thead>
          <tbody>
            {events.length === 0 && <tr><td colSpan={3}>لا توجد أحداث مسجلة اليوم.</td></tr>}
            {events.map((e) => (
              <tr key={e.id}><td>{e.students?.full_name ?? "-"}</td><td>{kindAr[e.kind] ?? e.kind}</td><td>{new Date(e.at).toLocaleTimeString("ar-SA", { hour: "2-digit", minute: "2-digit" })}</td></tr>
            ))}
          </tbody></table></div></main></div>
    );
  }

  return (
    <div className="dash">{side}<main className="main">
      {banner}
      <div className="top">
        <div><small style={{ color: "var(--ink2)" }}>{orgName} (تجريبي)</small><h1>رحلات الصباح</h1></div>
        <span className="pill">مباشر</span>
        <button onClick={() => supabase.auth.signOut()} style={{ ...btn, width: "auto", marginTop: 0, background: "#fff", color: "#10282c", border: "1px solid #ddd" }}>خروج</button>
      </div>
      <div className="kpis">{kpis.map(([k, v]) => <div className="kpi" key={k}><small>{k}</small><b>{v}</b></div>)}</div>
      <div className="cols">
        <div className="card">
          <h3 style={{ marginTop: 0 }}>الحافلات</h3>
          <table>
            <thead><tr><th>اللوحة</th><th>السائق</th><th>المسار</th><th>الطلاب</th><th>الحالة</th><th>آخر تحديث</th></tr></thead>
            <tbody>
              {routes.length === 0 && <tr><td colSpan={6}>لا توجد مسارات مرتبطة بحسابك.</td></tr>}
              {routes.map((r) => {
                const t = r.trips?.[0];
                const [label, tone] = statusLabel[t?.status ?? "scheduled"] ?? ["-", ""];
                const upd = t?.trip_live?.updated_at ? new Date(t.trip_live.updated_at).toLocaleTimeString("ar-SA", { hour: "2-digit", minute: "2-digit" }) : "-";
                return (
                  <tr key={r.id}><td>{r.vehicles?.plate ?? "-"}</td><td>{r.drivers?.profiles?.full_name ?? "-"}</td><td>{r.name}</td><td>{(r.route_stops ?? []).filter((s) => s.student_id).length}</td><td><span className={`pill ${tone}`}>{label}</span></td><td>{upd}</td></tr>
                );
              })}
            </tbody>
          </table>
        </div>
        <div className="mapbox">
          <svg viewBox="0 0 100 70" style={{ width: "100%", display: "block" }}>
            {routes.map((r) => {
              const st = [...(r.route_stops ?? [])].sort((a, b) => a.seq - b.seq);
              const pts = st.map((s) => `${px(s.lon)},${py(s.lat)}`).join(" ");
              const live = r.trips?.[0]?.trip_live;
              return (
                <g key={r.id}>
                  <polyline points={pts} fill="none" stroke="#10282c33" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" />
                  {st.length > 0 && <circle cx={px(st[st.length - 1].lon)} cy={py(st[st.length - 1].lat)} r="3.5" fill="#e5604d" stroke="#fff" strokeWidth="1.2" />}
                  {live && <circle cx={px(live.lon)} cy={py(live.lat)} r="4.5" fill="#f2b33d" stroke="#fff" strokeWidth="1.5" />}
                </g>
              );
            })}
          </svg>
        </div>
      </div>
    </main></div>
  );
}

const btn = { width: "100%", marginTop: 12, padding: "12px 16px", borderRadius: 14, border: 0, background: "#10282c", color: "#fff", fontSize: 16, fontWeight: 700, cursor: "pointer" } as const;
