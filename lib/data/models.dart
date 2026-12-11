import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

enum StopState { done, current, upcoming }

class Student {
  final String id, name, grade, school, stopName;
  final Color tint;
  String pickupTime;
  int approachMin;
  Student(this.id, this.name, this.grade, this.school, this.stopName, this.tint, {this.pickupTime = '', this.approachMin = 5});
}

class Driver {
  final String name, plate, vehicle, phone;
  final double rating;
  final String licenseValidUntil;
  const Driver(this.name, this.plate, this.vehicle, this.phone, this.rating, this.licenseValidUntil);
}

class RouteStop {
  final String name;
  final Offset pos; // normalised 0..1 on the stylised map
  final double at; // progress along the route 0..1
  final String? studentId;
  final String? stopId;
  const RouteStop(this.name, this.pos, this.at, {this.studentId, this.stopId});
}

class AlertItem {
  final String title, body, time;
  final IconData icon;
  final Color color;
  const AlertItem(this.title, this.body, this.time, this.icon, this.color);
}

/// Stylised route used by the prototype map (no real map SDK yet).
const routePoints = <Offset>[
  Offset(.10, .88), Offset(.10, .62), Offset(.28, .62), Offset(.28, .40),
  Offset(.52, .40), Offset(.52, .66), Offset(.74, .66), Offset(.74, .26), Offset(.90, .14),
];

const routeStops = <RouteStop>[
  RouteStop('نقطة الانطلاق', Offset(.10, .88), 0.0),
  RouteStop('حي الياسمين، شارع الأمير سلطان', Offset(.10, .62), .16),
  RouteStop('بيت سارة', Offset(.28, .51), .34, studentId: 's1'),
  RouteStop('بيت يوسف', Offset(.52, .50), .56, studentId: 's2'),
  RouteStop('مدرسة النخبة الأهلية', Offset(.90, .14), 1.0),
];

final students = <Student>[
  Student('s1', 'سارة', 'الصف الثالث', 'مدرسة النخبة الأهلية', 'بيت سارة', C0.coral, pickupTime: '06:48', approachMin: 5),
  Student('s2', 'يوسف', 'الصف الأول', 'مدرسة النخبة الأهلية', 'بيت يوسف', C0.sun, pickupTime: '06:52', approachMin: 5),
];

class C0 {
  static const coral = Color(0xFFE5604D);
  static const sun = Color(0xFFF2B33D);
}

const driver = Driver('أبو خالد الحربي', 'ب ك ر 4821', 'حافلة تويوتا كوستر', '+966500000000', 4.9, '2027/03');

final alerts_ = <AlertItem>[
  const AlertItem('الحافلة في الطريق', 'ستصل إلى بيت سارة خلال دقائق.', 'الآن', Icons.directions_bus_rounded, Color(0xFF3FB38F)),
  const AlertItem('تم تأكيد صعود يوسف', 'صعد الحافلة عند بيت يوسف 6:52 ص.', 'أمس', Icons.check_circle_rounded, Color(0xFF3FB38F)),
  const AlertItem('تأخر بسيط', 'تأخرت الرحلة 4 دقائق بسبب الازدحام.', 'الأحد', Icons.schedule_rounded, Color(0xFFF2B33D)),
  const AlertItem('تم الوصول للمدرسة', 'نزل سارة ويوسف عند المدرسة 7:21 ص.', 'الأحد', Icons.school_rounded, Color(0xFF10282C)),
];

/// A simulated live trip. The real app swaps this for a realtime backend feed.
class TripSim extends ChangeNotifier {
  TripSim({bool simulate = true}) {
    if (simulate) _t = Timer.periodic(const Duration(milliseconds: 80), (_) => _tick());
  }
  Timer? _t;
  /// Stops of the current trip. Mock mode uses the sample route; live mode replaces them with the database route.
  List<RouteStop> stops = routeStops;
  Map<String, String> studentNames = {for (final s in students) s.id: s.name};
  String? nameOf(String? id) => id == null ? null : studentNames[id];
  double progress = .22; // 0..1
  bool paused = false;
  static const tripMinutes = 22.0;

  void _tick() {
    if (paused) return;
    progress += .0007;
    if (progress >= 1) progress = 0;
    notifyListeners();
  }

  Offset get busPos => pointAt(progress);

  static Offset pointAt(double p) {
    final lens = <double>[];
    double total = 0;
    for (var i = 0; i < routePoints.length - 1; i++) {
      final d = (routePoints[i + 1] - routePoints[i]).distance;
      lens.add(d);
      total += d;
    }
    var target = p.clamp(0, 1) * total;
    for (var i = 0; i < lens.length; i++) {
      if (target <= lens[i]) {
        final f = lens[i] == 0 ? 0.0 : target / lens[i];
        return Offset.lerp(routePoints[i], routePoints[i + 1], f)!;
      }
      target -= lens[i];
    }
    return routePoints.last;
  }

  int get minutesLeft => max(1, ((1 - progress) * tripMinutes).round());

  StopState stateOf(RouteStop s) {
    if (progress >= s.at) return StopState.done;
    final next = stops.firstWhere((x) => x.at > progress, orElse: () => stops.last);
    return identical(next, s) ? StopState.current : StopState.upcoming;
  }

  RouteStop get nextStop => stops.firstWhere((x) => x.at > progress, orElse: () => stops.last);

  int minutesTo(RouteStop s) => max(1, ((s.at - progress) * tripMinutes).round());

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }
}
