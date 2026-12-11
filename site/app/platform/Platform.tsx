"use client";
import { useEffect, useState } from "react";
import { supabase } from "../../lib/supabase";

type Org = { id: string; name: string; kind: string; city: string | null };
type Settings = {
  org_id: string; app_name: string; color_primary: string; color_accent: string; color_bg: string;
  sms_provider: string; sms_enabled: boolean;
  subscription_plan: string; subscription_status: string; subscription_valid_until: string | null;
};

const planAr: Record<string, string> = { trial: "تجريبية", basic: "أساسية", pro: "احترافية", enterprise: "مؤسسات" };
const subAr: Record<string, string> = { active: "نشط", past_due: "متأخر السداد", cancelled: "ملغي", expired: "منتهي" };
const provAr: Record<string, string> = { none: "غير متصل", taqnyat: "تقنيات", twilio: "Twilio", unifonic: "يونيفونيك" };

export default function Platform() {
  const [session, setSession] = useState<boolean | null>(null);
  const [role, setRole] = useState<string | null>(null);
  const [phone, setPhone] = useState("+966500000008");
  const [code, setCode] = useState("");
  const [step, setStep] = useState<"phone" | "code">("phone");
  const [err, setErr] = useState("");
  const [orgs, setOrgs] = useState<Org[]>([]);
  const [settings, setSettings] = useState<Record<string, Settings>>({});
  const [msg, setMsg] = useState("");
  const [newName, setNewName] = useState("");
  const [newCity, setNewCity] = useState("");
  const [showAdd, setShowAdd] = useState(false);

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => setSession(!!data.session));
    const { data: sub } = supabase.auth.onAuthStateChange((_e, s) => setSession(!!s));
    return () => sub.subscription.unsubscribe();
  }, []);

  async function load() {
    const { data: { user } } = await supabase.auth.getUser();
    const { data: prof } = await supabase.from("profiles").select("role").eq("id", user?.id ?? "");
    const r = (prof?.[0] as { role: string } | undefined)?.role ?? null;
    setRole(r);
    if (r !== "operator_admin") return;
    const { data: o } = await supabase.from("organizations").select("id,name,kind,city").order("created_at");
    const { data: s } = await supabase.from("org_settings").select("*");
    setOrgs((o as Org[]) ?? []);
    const map: Record<string, Settings> = {};
    for (const row of (s as Settings[]) ?? []) map[row.org_id] = row;
    setSettings(map);
  }

  useEffect(() => { if (session) load(); }, [session]);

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

  async function saveSub(orgId: string, patch: Partial<Settings>) {
    setMsg("");
    const { error } = await supabase.from("org_settings").update(patch).eq("org_id", orgId);
    if (error) { setMsg("تعذر الحفظ: " + error.message); return; }
    setMsg("تم حفظ الاشتراك.");
    await load();
  }

  async function addSchool() {
    setMsg("");
    const { data: o, error } = await supabase.from("organizations").insert({ name: newName.trim(), kind: "school", city: newCity.trim() || null }).select("id");
    if (error || !o?.[0]) { setMsg("تعذرت إضافة المدرسة"); return; }
    await supabase.from("org_settings").insert({ org_id: o[0].id });
    setNewName(""); setNewCity(""); setShowAdd(false);
    setMsg("أُضيفت المدرسة وإعداداتها الافتراضية.");
    await load();
  }

  const inp: React.CSSProperties = { width: "100%", padding: 10, borderRadius: 10, border: "1px solid #ddd", fontSize: 14, marginTop: 6 };
  const btn = { width: "100%", marginTop: 12, padding: "12px 16px", borderRadius: 14, border: 0, background: "#10282c", color: "#fff", fontSize: 16, fontWeight: 700, cursor: "pointer" } as const;

  if (session === null) return <main className="main"><p>...</p></main>;

  if (!session)
    return (
      <div className="dash" style={{ gridTemplateColumns: "1fr" }}><main className="main" style={{ display: "grid", placeItems: "center" }}>
        <div className="card" style={{ width: 380 }}>
          <h3 style={{ marginTop: 0 }}>دخول لوحة المنصة</h3>
          <p style={{ marginBottom: 14 }}>هذه اللوحة لإدارة منصة مسار كاملة: كل المدارس والتطبيقات والاشتراكات والإعدادات.</p>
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

  if (role !== "operator_admin")
    return (
      <div className="dash" style={{ gridTemplateColumns: "1fr" }}><main className="main" style={{ display: "grid", placeItems: "center" }}>
        <div className="card" style={{ width: 420, textAlign: "center" }}>
          <h3 style={{ marginTop: 0 }}>غير مصرح</h3>
          <p style={{ color: "var(--ink2)" }}>لوحة المنصة مخصصة لحساب إدارة المنصة فقط. حسابك الحالي لا يملك هذه الصلاحية.</p>
          <button onClick={() => supabase.auth.signOut()} style={btn}>خروج</button>
        </div>
      </main></div>
    );

  const schools = orgs.filter((o) => o.kind === "school");
  const active = Object.values(settings).filter((s) => s.subscription_status === "active").length;
  const smsOn = Object.values(settings).filter((s) => s.sms_enabled).length;

  return (
    <div className="dash">
      <aside className="side">
        <div className="logo" style={{ marginBottom: 18 }}><i /> مسار</div>
        <a className="on">المدارس والاشتراكات</a>
        <a href="/" style={{ marginTop: "auto" }}>العودة للموقع</a>
      </aside>
      <main className="main">
        <div className="top">
          <div><small style={{ color: "var(--ink2)" }}>لوحة تحكم المنصة (تجريبي)</small><h1>كل المدارس</h1></div>
          <span className="pill">منصة</span>
          <button onClick={() => supabase.auth.signOut()} style={{ ...btn, width: "auto", marginTop: 0, background: "#fff", color: "#10282c", border: "1px solid #ddd" }}>خروج</button>
        </div>
        <div className="kpis">
          <div className="kpi"><small>المدارس</small><b>{schools.length}</b></div>
          <div className="kpi"><small>اشتراكات نشطة</small><b>{active}</b></div>
          <div className="kpi"><small>رسائل مفعلة</small><b>{smsOn}</b></div>
          <div className="kpi"><small>مشغلو النقل</small><b>{orgs.filter((o) => o.kind === "operator" && !o.name.includes("Platform")).length}</b></div>
        </div>
        <div style={{ marginBottom: 14 }}>
          <button onClick={() => setShowAdd(!showAdd)} style={{ ...btn, width: "auto", marginTop: 0 }}>{showAdd ? "إلغاء" : "إضافة مدرسة"}</button>
        </div>
        {showAdd && (
          <div className="card" style={{ marginBottom: 14 }}>
            <h3 style={{ marginTop: 0 }}>مدرسة جديدة</h3>
            <input value={newName} onChange={(e) => setNewName(e.target.value)} placeholder="اسم المدرسة" style={inp} />
            <input value={newCity} onChange={(e) => setNewCity(e.target.value)} placeholder="المدينة (اختياري)" style={inp} />
            <button onClick={addSchool} disabled={!newName.trim()} style={{ ...btn, width: "auto", marginTop: 10 }}>حفظ</button>
          </div>
        )}
        {msg && <p style={{ color: msg.startsWith("تم") || msg.startsWith("أُضيفت") ? "#2c8c6e" : "#b9402f" }}>{msg}</p>}
        <div style={{ display: "grid", gap: 16 }}>
          {schools.length === 0 && <div className="card">لا توجد مدارس مسجلة.</div>}
          {schools.map((o) => {
            const s = settings[o.id];
            return (
              <div className="card" key={o.id}>
                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: 10 }}>
                  <div>
                    <h3 style={{ margin: 0 }}>{o.name}</h3>
                    <small style={{ color: "var(--ink2)" }}>{o.city ?? "-"} • {s?.app_name ?? "مسار"}</small>
                  </div>
                  <div style={{ display: "flex", gap: 8, alignItems: "center" }}>
                    {s && [s.color_primary, s.color_accent, s.color_bg].map((c) => (
                      <span key={c} title={c} style={{ width: 22, height: 22, borderRadius: 8, background: c, border: "1px solid #0002", display: "inline-block" }} />
                    ))}
                    <span className={`pill ${s?.sms_enabled ? "" : "coral"}`}>{s?.sms_enabled ? `SMS: ${provAr[s.sms_provider] ?? s.sms_provider}` : "SMS غير مفعل"}</span>
                  </div>
                </div>
                {s && (
                  <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr auto", gap: 12, marginTop: 14, alignItems: "end" }}>
                    <label>الباقة
                      <select value={s.subscription_plan} onChange={(e) => setSettings({ ...settings, [o.id]: { ...s, subscription_plan: e.target.value } })} style={inp}>
                        {Object.entries(planAr).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                      </select>
                    </label>
                    <label>الحالة
                      <select value={s.subscription_status} onChange={(e) => setSettings({ ...settings, [o.id]: { ...s, subscription_status: e.target.value } })} style={inp}>
                        {Object.entries(subAr).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                      </select>
                    </label>
                    <label>صالح حتى
                      <input type="date" dir="ltr" value={s.subscription_valid_until ?? ""} onChange={(e) => setSettings({ ...settings, [o.id]: { ...s, subscription_valid_until: e.target.value || null } })} style={inp} />
                    </label>
                    <button onClick={() => saveSub(o.id, { subscription_plan: s.subscription_plan, subscription_status: s.subscription_status, subscription_valid_until: s.subscription_valid_until })} style={{ ...btn, width: "auto", marginTop: 0, padding: "10px 18px" }}>حفظ</button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </main>
    </div>
  );
}
