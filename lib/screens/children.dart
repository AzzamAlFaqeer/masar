import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ChildrenScreen extends StatefulWidget {
  const ChildrenScreen({super.key});
  @override
  State<ChildrenScreen> createState() => _ChildrenScreenState();
}

class _ChildrenScreenState extends State<ChildrenScreen> {
  Set<String> absent = {};

  @override
  void initState() {
    super.initState();
    repo.absencesToday().then((a) { if (mounted) setState(() => absent = a); });
  }

  Future<void> _toggle(Student s, bool v) async {
    setState(() => v ? absent.add(s.id) : absent.remove(s.id));
    try {
      await repo.setAbsentToday(s.id, v);
    } catch (e) {
      if (mounted) setState(() => v ? absent.remove(s.id) : absent.add(s.id));
    }
  }

  int _tick = 0;

  Future<void> _addChild() async {
    final ctl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إضافة ابن'),
        content: TextField(
          controller: ctl,
          textAlign: TextAlign.center,
          decoration: const InputDecoration(hintText: 'أدخل الرمز الذي أعطته المدرسة', hintStyle: TextStyle(fontSize: 13)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('إضافة')),
        ],
      ),
    );
    if (code == null || code.isEmpty || !mounted) return;
    final name = await repo.joinChild(code);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(name != null ? 'تمت إضافة $name' : 'الرمز غير صحيح'),
      backgroundColor: name != null ? C.mint : C.coral,
    ));
    if (name != null) setState(() => _tick++);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Student>>(
        key: ValueKey(_tick),
        future: repo.children(),
        builder: (context, snap) => _list(snap.data ?? const []),
      );

  Widget _list(List<Student> students) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          const Text('الأبناء', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          for (final s in students) Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card0(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Avatar(s.name.characters.first, s.tint, size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('${s.grade} • ${s.school}', style: const TextStyle(color: C.ink2, fontSize: 13)),
                    ]),
                  ),
                ]),
                const Divider(height: 28, color: C.line),
                _kv(Icons.location_on_outlined, 'نقطة الاستلام', s.stopName),
                const SizedBox(height: 10),
                _kv(Icons.schedule_rounded, 'وقت الاستلام التقريبي', s.pickupTime.isEmpty ? '-' : _arTime(s.pickupTime)),
                const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.notifications_active_outlined, size: 19, color: C.ink2),
                  const SizedBox(width: 10),
                  const Text('تنبيه الاقتراب', style: TextStyle(color: C.ink2, fontSize: 13.5)),
                  const Spacer(),
                  DropdownButton<int>(
                    value: s.approachMin,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 3, child: Text('قبل 3 دقائق')),
                      DropdownMenuItem(value: 5, child: Text('قبل 5 دقائق')),
                      DropdownMenuItem(value: 10, child: Text('قبل 10 دقائق')),
                      DropdownMenuItem(value: 15, child: Text('قبل 15 دقيقة')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => s.approachMin = v);
                      repo.setApproachMin(s.id, v).catchError((Object e) => debugPrint('approach failed: $e'));
                    },
                  ),
                ]),
                const Divider(height: 28, color: C.line),
                Row(children: [
                  Icon(Icons.event_busy_outlined, size: 19, color: absent.contains(s.id) ? C.coral : C.ink2),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('غائب اليوم (لن يركب الحافلة)', style: TextStyle(fontSize: 13.5))),
                  Switch(value: absent.contains(s.id), activeColor: C.coral, onChanged: (v) => _toggle(s, v)),
                ]),
              ]),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _addChild,
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54), shape: RoundedRectangleBorder(borderRadius: rMd), side: const BorderSide(color: C.line)),
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة ابن'),
          ),
        ],
      );

  static String _arTime(String hhmm) {
    final h = int.tryParse(hhmm.substring(0, 2)) ?? 0;
    final m = hhmm.substring(3, 5);
    final suffix = h < 12 ? 'ص' : 'م';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m $suffix';
  }

  Widget _kv(IconData i, String k, String v) => Row(children: [
        Icon(i, size: 19, color: C.ink2),
        const SizedBox(width: 10),
        Text(k, style: const TextStyle(color: C.ink2, fontSize: 13.5)),
        const Spacer(),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      ]);
}
