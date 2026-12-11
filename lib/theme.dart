import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Original palette from the design study. Placeholder brand, not final.
/// night/sun/sand are mutable: the school overrides them from the dashboard
/// (org_settings), applied at startup by [loadBrand]. No code edit needed.
class C {
  static Color night = const Color(0xFF10282C);
  static const night2 = Color(0xFF1B3A3F);
  static Color sand = const Color(0xFFF6F0E6);
  static Color sun = const Color(0xFFF2B33D);
  static const mint = Color(0xFF3FB38F);
  static const coral = Color(0xFFE5604D);
  static const ink = Color(0xFF14282B);
  static const ink2 = Color(0xFF5B6B6D);
  static const line = Color(0xFFE6DFD2);
  static const card = Color(0xFFFFFFFF);
}

Color _hex(String s) => Color(int.parse(s.substring(1), radix: 16) + 0xFF000000);

/// School brand name from org_settings, used across the UI after [loadBrand].
String brandName = 'مسار';

/// Bumped whenever branding changes after first build; the app root rebuilds.
final brandVersion = ValueNotifier<int>(0);

void _applyBrandRow(Map<String, dynamic> r) {
  C.night = _hex(r['color_primary'] as String);
  C.sun = _hex(r['color_accent'] as String);
  C.sand = _hex(r['color_bg'] as String);
  brandName = r['app_name'] as String? ?? brandName;
  brandVersion.value++;
}

/// After login: resolve the brand of the signed-in user's school and apply it.
/// Guardians resolve through their children, drivers through their route.
Future<void> loadBrandForUser() async {
  try {
    final db = Supabase.instance.client;
    final st = await db.from('students').select('school_id').limit(1);
    String? schoolId = st.isEmpty ? null : st.first['school_id'] as String?;
    if (schoolId == null) {
      final rt = await db.from('routes').select('school_id').limit(1);
      schoolId = rt.isEmpty ? null : rt.first['school_id'] as String?;
    }
    if (schoolId == null) return;
    final rows = await db.from('org_theme_public').select('app_name,color_primary,color_accent,color_bg').eq('org_id', schoolId).limit(1);
    if (rows.isEmpty) return;
    _applyBrandRow(rows.first);
  } catch (_) {
    // keep current brand
  }
}

/// Fetch the school's branding (public theme view) and apply it. Best-effort:
/// keeps defaults when offline or unauthorized.
Future<void> loadBrand() async {
  try {
    final rows = await Supabase.instance.client
        .from('org_theme_public')
        .select('app_name,color_primary,color_accent,color_bg')
        .limit(1)
        .timeout(const Duration(seconds: 4));
    if (rows.isEmpty) return;
    _applyBrandRow(rows.first);
  } catch (_) {
    // keep defaults
  }
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Plex',
    colorScheme: ColorScheme.fromSeed(seedColor: C.night, primary: C.night, secondary: C.sun, surface: C.sand),
    scaffoldBackgroundColor: C.sand,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink, fontFamily: 'Plex'),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, foregroundColor: C.ink),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: C.sun.withValues(alpha: .28),
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontFamily: 'Plex', fontSize: 12, fontWeight: FontWeight.w600)),
    ),
  );
}

const rLg = BorderRadius.all(Radius.circular(24));
const rMd = BorderRadius.all(Radius.circular(16));

List<BoxShadow> softShadow = [
  BoxShadow(color: C.night.withValues(alpha: .08), blurRadius: 24, offset: const Offset(0, 8)),
];
