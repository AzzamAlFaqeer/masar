import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'parent_shell.dart';
import 'driver_trip.dart';
import 'login.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.night,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 28, 26, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 46, height: 46,
                decoration: BoxDecoration(color: C.sun, borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.route_rounded, color: C.night, size: 26),
              ),
              const SizedBox(width: 12),
              const Text('مسار', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
            ]),
            const Spacer(),
            const Text('وصل ابنك بأمان،\nوأنت مطمئن.',
                style: TextStyle(color: Colors.white, fontSize: 38, height: 1.25, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Text('تابع الرحلة لحظة بلحظة، واعرف متى صعد ومتى وصل، بدون اتصالات ولا قلق.',
                style: TextStyle(color: Colors.white.withValues(alpha: .72), fontSize: 16, height: 1.6)),
            const SizedBox(height: 36),
            BigButton('أنا ولي أمر', () => Navigator.push(context, MaterialPageRoute(builder: (_) => LoginScreen(role: Role.parent, next: () => const ParentShell()))),
                icon: Icons.family_restroom_rounded, bg: C.sun, fg: C.night),
            const SizedBox(height: 12),
            BigButton('أنا سائق', () => Navigator.push(context, MaterialPageRoute(builder: (_) => LoginScreen(role: Role.driver, next: () => const DriverTripScreen()))),
                icon: Icons.drive_eta_rounded, bg: Colors.white.withValues(alpha: .1)),
            const SizedBox(height: 18),
            Center(child: Text('نسخة تجريبية • بيانات افتراضية', style: TextStyle(color: Colors.white.withValues(alpha: .45), fontSize: 12.5))),
          ]),
        ),
      ),
    );
  }
}
