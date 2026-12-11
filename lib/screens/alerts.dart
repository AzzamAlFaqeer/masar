import 'package:flutter/material.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<AlertItem>>(
        future: repo.alerts(),
        builder: (context, snap) => _list(snap.data ?? const []),
      );

  Widget _list(List<AlertItem> alerts) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          const Text('التنبيهات', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('قليلة ومهمة فقط.', style: TextStyle(color: C.ink2)),
          const SizedBox(height: 16),
          for (final a in alerts) Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card0(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(color: a.color.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
                  child: Icon(a.icon, color: a.color == C.sun ? const Color(0xFF8A5F00) : a.color),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                    const SizedBox(height: 4),
                    Text(a.body, style: const TextStyle(color: C.ink2, height: 1.5, fontSize: 13.5)),
                  ]),
                ),
                Text(a.time, style: const TextStyle(color: C.ink2, fontSize: 12)),
              ]),
            ),
          ),
        ],
      );
}
