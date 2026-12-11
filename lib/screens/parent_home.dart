import 'package:flutter/material.dart';
import '../data/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';

class ParentHome extends StatelessWidget {
  final TripSim sim;
  const ParentHome({super.key, required this.sim});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sim,
      builder: (context, _) {
        final next = sim.nextStop;
        final arrived = sim.progress >= .995;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('صباح الخير', style: TextStyle(color: C.ink2, fontSize: 14)),
                  SizedBox(height: 2),
                  Text('رحلة سارة ويوسف', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ]),
              ),
              CircleAvatar(radius: 22, backgroundColor: Colors.white, child: Icon(Icons.person_outline_rounded, color: C.ink)),
            ]),
            const SizedBox(height: 18),
            // status card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: C.night, borderRadius: rLg, boxShadow: softShadow),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Pill('الحافلة في الطريق', C.mint, icon: Icons.circle),
                const SizedBox(height: 14),
                Text(arrived ? 'وصلت إلى المدرسة' : 'تصل إلى ${next.name}', style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${sim.minutesTo(next)}', style: TextStyle(color: C.sun, fontSize: 54, height: 1.1, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('دقائق', style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 16)),
                  ),
                ]),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: sim.progress, minHeight: 6, backgroundColor: Colors.white12, color: C.sun),
                ),
                const SizedBox(height: 8),
                Text('المدرسة بعد ${sim.minutesLeft} دقيقة تقريبا', style: TextStyle(color: Colors.white.withValues(alpha: .6), fontSize: 13)),
              ]),
            ),
            const SizedBox(height: 16),
            RouteMap(sim: sim, height: 270),
            const SizedBox(height: 16),
            Card0(
              child: Column(children: [
                for (final s in sim.stops.where((s) => s.studentId != null || s == sim.stops.last)) _StopRow(s: s, sim: sim),
              ]),
            ),
            const SizedBox(height: 16),
            Card0(
              child: Row(children: [
                Avatar('أ', C.sun, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(driver.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('${driver.vehicle} • ${driver.plate}', style: const TextStyle(color: C.ink2, fontSize: 13)),
                    const SizedBox(height: 6),
                    Row(children: [
                      const Icon(Icons.verified_rounded, size: 16, color: C.mint),
                      const SizedBox(width: 4),
                      Text('موثّق • رخصة حتى ${driver.licenseValidUntil}', style: const TextStyle(color: C.ink2, fontSize: 12.5)),
                    ]),
                  ]),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: C.night, foregroundColor: Colors.white),
                  onPressed: () {},
                  icon: const Icon(Icons.call_rounded),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _Action(Icons.event_busy_rounded, 'إبلاغ غياب', C.night, () {})),
              const SizedBox(width: 12),
              Expanded(child: _Action(Icons.warning_amber_rounded, 'طوارئ', C.coral, () => _sos(context))),
            ]),
          ],
        );
      },
    );
  }

  void _sos(BuildContext context) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('زر الطوارئ', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('سيتم إبلاغ المدرسة والمشغل بموقعك وموقع الحافلة، ويمكنك الاتصال بالسائق مباشرة. (نموذج تجريبي: لا يرسل شيئا.)', style: TextStyle(color: C.ink2, height: 1.6)),
          const SizedBox(height: 20),
          BigButton('إبلاغ المدرسة الآن', () => Navigator.pop(context), icon: Icons.warning_amber_rounded, bg: C.coral),
        ]),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _Action(this.icon, this.label, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: rLg,
        child: Container(
          height: 64,
          decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: rLg),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
          ]),
        ),
      );
}

class _StopRow extends StatelessWidget {
  final RouteStop s;
  final TripSim sim;
  const _StopRow({required this.s, required this.sim});
  @override
  Widget build(BuildContext context) {
    final st = sim.stateOf(s);
    final isSchool = s == sim.stops.last;
    final color = st == StopState.done ? C.mint : (st == StopState.current ? C.sun : C.line);
    final label = st == StopState.done ? (isSchool ? 'وصلت' : 'تم الصعود') : (st == StopState.current ? 'بعد ${sim.minutesTo(s)} د' : 'لاحقا');
    final studentName = sim.nameOf(s.studentId);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Container(
          width: 36, height: 36,
          decoration: BoxDecoration(color: color.withValues(alpha: .25), shape: BoxShape.circle),
          child: Icon(isSchool ? Icons.school_rounded : (st == StopState.done ? Icons.check_rounded : Icons.location_on_rounded), size: 19, color: C.ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(studentName ?? 'المدرسة', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text(s.name, style: const TextStyle(color: C.ink2, fontSize: 12.5)),
          ]),
        ),
        Pill(label, st == StopState.done ? C.mint : (st == StopState.current ? C.sun : C.ink2)),
      ]),
    );
  }
}
