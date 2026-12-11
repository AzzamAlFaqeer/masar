import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';

class DriverTripScreen extends StatefulWidget {
  const DriverTripScreen({super.key});
  @override
  State<DriverTripScreen> createState() => _DriverTripScreenState();
}

class _DriverTripScreenState extends State<DriverTripScreen> {
  final sim = repo.liveTrip();
  final boarded = <String>{};
  bool sharing = false;
  String? note;

  Future<void> _toggleShare() async {
    final id = sim is LiveTrip ? (sim as LiveTrip).tripId : null;
    if (sharing) {
      repo.stopSharing();
      setState(() => sharing = false);
      return;
    }
    if (id == null) {
      setState(() => note = repo.isDemo ? 'مشاركة الموقع تعمل في النسخة الحية فقط' : 'لا توجد رحلة نشطة');
      return;
    }
    final ok = await repo.startSharing(id);
    setState(() {
      sharing = ok;
      note = ok ? null : 'لم يتم السماح بالوصول إلى الموقع';
    });
  }
  @override
  void dispose() {
    repo.stopSharing();
    sim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.night,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: sim,
          builder: (context, _) {
            final next = sim.nextStop;
            final nextStudentName = sim.nameOf(next.studentId);
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Column(children: [
                Row(children: [
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white)),
                  const Expanded(child: Text('رحلة الصباح', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700))),
                  const Pill('مباشر', C.mint, icon: Icons.circle),
                ]),
                const SizedBox(height: 8),
                RouteMap(sim: sim, height: 230, darkMode: true),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: rLg),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('المحطة القادمة', style: TextStyle(color: Colors.white.withValues(alpha: .6), fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(nextStudentName ?? 'المدرسة', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                        Text(next.name, style: TextStyle(color: Colors.white.withValues(alpha: .7), fontSize: 14)),
                      ]),
                    ),
                    Column(children: [
                      Text('${sim.minutesTo(next)}', style: TextStyle(color: C.sun, fontSize: 44, fontWeight: FontWeight.w700, height: 1)),
                      Text('دقيقة', style: TextStyle(color: Colors.white.withValues(alpha: .6), fontSize: 12.5)),
                    ]),
                  ]),
                ),
                const Spacer(),
                if (note != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(note!, style: TextStyle(color: Colors.white.withValues(alpha: .7)))),
                BigButton(sharing ? 'إيقاف مشاركة الموقع' : 'بدء مشاركة الموقع', _toggleShare, icon: sharing ? Icons.location_off_rounded : Icons.my_location_rounded, bg: sharing ? C.mint : Colors.white.withValues(alpha: .1), fg: sharing ? C.night : Colors.white),
                const SizedBox(height: 12),
                if (next.studentId != null && nextStudentName != null) ...[
                  BigButton(
                    boarded.contains(next.studentId!) ? 'تم صعود $nextStudentName' : 'صعد $nextStudentName',
                    () {
                      final id = sim is LiveTrip ? (sim as LiveTrip).tripId : null;
                      if (id != null && next.stopId != null) {
                        repo.recordEvent(id, next.stopId!, next.studentId, 'boarded').catchError((Object e) => debugPrint('record event failed: $e'));
                      }
                      setState(() => boarded.add(next.studentId!));
                    },
                    icon: Icons.check_circle_rounded,
                    bg: boarded.contains(next.studentId!) ? C.mint : C.sun,
                    fg: C.night,
                  ),
                  const SizedBox(height: 12),
                  BigButton('لم يحضر', () {
                    final id = sim is LiveTrip ? (sim as LiveTrip).tripId : null;
                    if (id != null && next.stopId != null) {
                      repo.recordEvent(id, next.stopId!, next.studentId, 'absent').catchError((Object e) => debugPrint('record event failed: $e'));
                    }
                  }, icon: Icons.person_off_rounded, bg: Colors.white.withValues(alpha: .1)),
                ] else
                  BigButton('إنهاء الرحلة', () => Navigator.pop(context), icon: Icons.flag_rounded, bg: C.sun, fg: C.night),
                const SizedBox(height: 12),
                BigButton('طوارئ', () async {
                  final id = sim is LiveTrip ? (sim as LiveTrip).tripId : null;
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('بلاغ طوارئ'),
                      content: const Text('سيصل البلاغ فورا إلى إدارة المدرسة. هل أنت متأكد؟'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرسال البلاغ', style: TextStyle(color: C.coral))),
                      ],
                    ),
                  );
                  if (yes == true && id != null) {
                    await repo.raiseEmergency(id).catchError((Object e) => debugPrint('emergency failed: $e'));
                    if (context.mounted) setState(() => note = 'تم إرسال بلاغ الطوارئ إلى المدرسة');
                  }
                }, icon: Icons.warning_amber_rounded, bg: C.coral),
              ]),
            );
          },
        ),
      ),
    );
  }
}
