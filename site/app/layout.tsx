import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "مسار | النقل المدرسي بطمأنينة",
  description: "تتبع رحلة الحافلة المدرسية لحظة بلحظة. نسخة تجريبية باسم مؤقت.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ar" dir="rtl">
      <body>{children}</body>
    </html>
  );
}
