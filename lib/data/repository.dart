import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'models.dart';

/// Single entry point for data. UI never talks to a backend directly.
abstract class MasarRepository {
  bool get isDemo;
  Future<void> sendOtp(String phone);
  /// Returns true when the code is accepted.
  Future<bool> verifyOtp(String phone, String code);
  Future<List<Student>> children();
  TripSim liveTrip();
  Future<List<AlertItem>> alerts();
  /// Driver: start publishing this device's GPS position for the trip. Returns false when not allowed/available.
  Future<bool> startSharing(String tripId);
  void stopSharing();
  /// Driver: record a stop event (boarded/dropped/absent/arrived). Server trigger alerts the guardians.
  Future<void> recordEvent(String tripId, String stopId, String? studentId, String kind);
  /// Driver: send an emergency report to the school.
  Future<void> raiseEmergency(String tripId);
  /// Guardian: today's absences for own children (student ids).
  Future<Set<String>> absencesToday();
  Future<void> setAbsentToday(String studentId, bool absent);
  Future<void> setApproachMin(String studentId, int minutes);
  /// Guardian: link a child using the school's join code. Returns the child's name, or null if the code is wrong.
  Future<String?> joinChild(String code);
  bool get sharing;
  Future<void> signOut();
}

/// Demo mode: no network. Any phone works, the code is 123456.
class MockRepository implements MasarRepository {
  @override
  bool get isDemo => true;
  @override
  Future<void> sendOtp(String phone) async => Future<void>.delayed(const Duration(milliseconds: 500));
  @override
  Future<bool> verifyOtp(String phone, String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return code == '123456';
  }
  @override
  Future<List<Student>> children() async => students;
  @override
  TripSim liveTrip() => TripSim();
  @override
  Future<List<AlertItem>> alerts() async => alerts_;
  @override
  Future<bool> startSharing(String tripId) async => false;
  @override
  void stopSharing() {}
  @override
  Future<void> recordEvent(String tripId, String stopId, String? studentId, String kind) async {}
  @override
  Future<void> raiseEmergency(String tripId) async {}
  @override
  Future<Set<String>> absencesToday() async => {};
  @override
  Future<void> setAbsentToday(String studentId, bool absent) async {}
  @override
  Future<void> setApproachMin(String studentId, int minutes) async {}
  @override
  Future<String?> joinChild(String code) async => null;
  @override
  bool get sharing => false;
  @override
  Future<void> signOut() async {}
}

/// Real backend (Supabase: Postgres + phone auth). Enabled with
/// --dart-define=DEMO=false (URL and key default to the masar-school project)
class SupabaseRepository implements MasarRepository {
  SupabaseClient get _db => Supabase.instance.client;
  @override
  bool get isDemo => false;

  @override
  Future<void> sendOtp(String phone) => _db.auth.signInWithOtp(phone: phone);

  @override
  Future<bool> verifyOtp(String phone, String code) async {
    final res = await _db.auth.verifyOTP(phone: phone, token: code, type: OtpType.sms);
    return res.session != null;
  }

  @override
  Future<List<Student>> children() async {
    final rows = await _db.from('students').select('id, full_name, grade, organizations!students_school_id_fkey(name)');
    final stops = await _db.from('route_stops').select('student_id, name, pickup_time').not('student_id', 'is', null);
    final stopOf = {for (final st in stops) st['student_id'] as String: st['name'] as String};
    final timeOf = {for (final st in stops) st['student_id'] as String: ((st['pickup_time'] as String?) ?? '').substring(0, (st['pickup_time'] as String?) != null && (st['pickup_time'] as String).length >= 5 ? 5 : 0)};
    final settings = await _db.from('guardian_settings').select('student_id, approach_min');
    final approachOf = {for (final st in settings) st['student_id'] as String: (st['approach_min'] as num).toInt()};
    const tints = [C0.coral, C0.sun];
    var i = 0;
    return [
      for (final r in rows)
        Student(r['id'] as String, r['full_name'] as String, (r['grade'] ?? '') as String,
            ((r['organizations'] as Map?)?['name'] ?? '') as String, stopOf[r['id']] ?? '', tints[i++ % 2],
            pickupTime: timeOf[r['id']] ?? '', approachMin: approachOf[r['id']] ?? 5),
    ];
  }

  @override
  Future<List<AlertItem>> alerts() async {
    final rows = await _db.from('alerts').select('title, body, severity, created_at').order('created_at', ascending: false).limit(30);
    return [
      for (final r in rows)
        AlertItem(
          r['title'] as String,
          r['body'] as String,
          _ago(DateTime.parse(r['created_at'] as String)),
          r['severity'] == 'warning' ? Icons.schedule_rounded : (r['severity'] == 'emergency' ? Icons.warning_rounded : Icons.directions_bus_rounded),
          r['severity'] == 'warning' ? C0.sun : (r['severity'] == 'emergency' ? C0.coral : const Color(0xFF3FB38F)),
        ),
    ];
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 2) return 'الآن';
    if (d.inHours < 1) return 'منذ ${d.inMinutes} د';
    if (d.inDays < 1) return 'منذ ${d.inHours} س';
    return 'منذ ${d.inDays} يوم';
  }

  StreamSubscription<Position>? _gps;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  @override
  bool get sharing => _gps != null;

  @override
  Future<bool> startSharing(String tripId) async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return false;
    await _gps?.cancel();
    _gps = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 15)).listen((p) {
      // at most one write every 4 s
      if (DateTime.now().difference(_last).inSeconds < 4) return;
      _last = DateTime.now();
      sendPosition(tripId, p.latitude, p.longitude, speed: p.speed >= 0 ? p.speed : null).catchError((Object e) => debugPrint('send position failed: $e'));
    }, onError: (Object e) => debugPrint('gps error: $e'));
    return true;
  }

  @override
  void stopSharing() {
    _gps?.cancel();
    _gps = null;
  }

  @override
  TripSim liveTrip() => LiveTrip(_db);

  /// Driver side: publish the bus position (RLS lets only the assigned driver write their own trip).
  @override
  Future<void> recordEvent(String tripId, String stopId, String? studentId, String kind) =>
      _db.from('stop_events').insert({'trip_id': tripId, 'stop_id': stopId, 'student_id': studentId, 'kind': kind});

  @override
  Future<void> raiseEmergency(String tripId) => _db.rpc('raise_emergency', params: {'tid': tripId});

  @override
  Future<Set<String>> absencesToday() async {
    final rows = await _db.from('absences').select('student_id').eq('day', DateTime.now().toIso8601String().substring(0, 10));
    return {for (final r in rows) r['student_id'] as String};
  }

  @override
  Future<void> setApproachMin(String studentId, int minutes) =>
      _db.from('guardian_settings').upsert({'student_id': studentId, 'approach_min': minutes});

  @override
  Future<void> setAbsentToday(String studentId, bool absent) async {
    final day = DateTime.now().toIso8601String().substring(0, 10);
    if (absent) {
      await _db.from('absences').upsert({'student_id': studentId, 'day': day});
    } else {
      await _db.from('absences').delete().eq('student_id', studentId).eq('day', day);
    }
  }

  @override
  Future<String?> joinChild(String code) async {
    final r = await _db.rpc('join_child', params: {'c': code});
    final name = r as String?;
    return (name == null || name == 'not_found' || name == 'denied') ? null : name;
  }

  Future<void> sendPosition(String tripId, double lat, double lon, {double? speed}) =>
      _db.from('trip_live').update({'location': 'SRID=4326;POINT($lon $lat)', 'speed_mps': speed, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('trip_id', tripId);

  @override
  Future<void> signOut() => _db.auth.signOut();
}

// Project URL and publishable key are public by design (access is enforced by row-level security).
const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://wdvwhtidcwanttvasaav.supabase.co');
const _key = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: 'sb_publishable_SnI8DimvIwiCoW918IP1DA_oH8gSLNF');
const _devPhone = String.fromEnvironment('DEV_PHONE');
const _devCode = String.fromEnvironment('DEV_CODE', defaultValue: '123456');
const _demo = bool.fromEnvironment('DEMO', defaultValue: true);

late final MasarRepository repo;

Future<void> initRepository() async {
  if (!_demo && _url.isNotEmpty && _key.isNotEmpty) {
    await Supabase.initialize(url: _url, anonKey: _key);
    repo = SupabaseRepository();
    // Test builds only: sign in a fixed-code test user so screenshots/CI can run without typing.
    if (_devPhone.isNotEmpty) {
      final c = Supabase.instance.client;
      await c.auth.signInWithOtp(phone: _devPhone);
      await c.auth.verifyOTP(phone: _devPhone, token: _devCode, type: OtpType.sms);
    }
  } else {
    repo = MockRepository();
  }
}

/// Live bus position from Postgres via Supabase Realtime (`trip_live`), mapped onto the stylised route.
/// Row-level security decides what a signed-in user may receive: a guardian only gets trips that carry their child.
class LiveTrip extends TripSim {
  LiveTrip(this._db) : super(simulate: false) {
    _start();
  }
  final SupabaseClient _db;
  RealtimeChannel? _ch;
  List<({double lat, double lon})> _stops = [];
  bool connected = false;
  String? tripId;

  Future<void> _start() async {
    final live = await _db.from('trip_live').select('trip_id, lat, lon').limit(1);
    if (live.isEmpty) return;
    tripId = live.first['trip_id'] as String;
    final trip = await _db.from('trips').select('route_id').eq('id', tripId!).single();
    final stops = await _db.from('route_stops').select('lat, lon, seq, name, student_id').eq('route_id', trip['route_id']).order('seq', ascending: true);
    _stops = [for (final s in stops) (lat: (s['lat'] as num).toDouble(), lon: (s['lon'] as num).toDouble())];
    final kids = await _db.from('students').select('id, full_name');
    studentNames = {for (final k in kids) k['id'] as String: k['full_name'] as String};
    // Place stops on the stylised map by their share of the route length.
    double total = 0;
    final cum = <double>[0];
    for (var i = 0; i < _stops.length - 1; i++) {
      total += _d(_stops[i].lat, _stops[i].lon, _stops[i + 1].lat, _stops[i + 1].lon);
      cum.add(total);
    }
    this.stops = [
      for (var i = 0; i < stops.length; i++)
        RouteStop(stops[i]['name'] as String, TripSim.pointAt(total == 0 ? 0 : cum[i] / total), total == 0 ? 0 : cum[i] / total, studentId: stops[i]['student_id'] as String?, stopId: stops[i]['id'] as String?),
    ];
    _apply((live.first['lat'] as num).toDouble(), (live.first['lon'] as num).toDouble());
    _ch = _db
        .channel('trip-$tripId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'trip_live',
          callback: (p) {
            final r = p.newRecord;
            if (r['lat'] != null && r['lon'] != null) _apply((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble());
          },
        )
        .subscribe();
    connected = true;
  }

  /// Project the position onto the stop polyline and convert it to 0..1 progress.
  void _apply(double lat, double lon) {
    if (_stops.length < 2) return;
    double total = 0, best = double.infinity, bestAt = 0;
    final segs = <double>[];
    for (var i = 0; i < _stops.length - 1; i++) {
      final d = _d(_stops[i].lat, _stops[i].lon, _stops[i + 1].lat, _stops[i + 1].lon);
      segs.add(d);
      total += d;
    }
    var run = 0.0;
    for (var i = 0; i < segs.length; i++) {
      final a = _stops[i], b = _stops[i + 1];
      final dx = b.lon - a.lon, dy = b.lat - a.lat, len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (((lon - a.lon) * dx + (lat - a.lat) * dy) / len2).clamp(0.0, 1.0);
      final off = _d(lat, lon, a.lat + dy * t, a.lon + dx * t);
      if (off < best) {
        best = off;
        bestAt = (run + segs[i] * t) / (total == 0 ? 1 : total);
      }
      run += segs[i];
    }
    progress = bestAt.clamp(0.0, 1.0);
    notifyListeners();
  }

  static double _d(double la1, double lo1, double la2, double lo2) {
    final dy = (la2 - la1) * 111320, dx = (lo2 - lo1) * 111320 * 0.91;
    return (dx * dx + dy * dy) == 0 ? 0 : sqrt(dx * dx + dy * dy);
  }

  @override
  void dispose() {
    _ch?.unsubscribe();
    super.dispose();
  }
}
