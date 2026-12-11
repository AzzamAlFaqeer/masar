import 'package:flutter/material.dart';
import '../data/repository.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum Role { parent, driver }

class LoginScreen extends StatefulWidget {
  final Role role;
  final Widget Function() next;
  const LoginScreen({super.key, required this.role, required this.next});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phone = TextEditingController();
  final code = TextEditingController();
  bool codeStep = false, busy = false;
  String? error;

  Future<void> _go() async {
    setState(() { busy = true; error = null; });
    try {
      final full = '+966${phone.text.replaceFirst(RegExp(r'^0'), '').trim()}';
      if (!codeStep) {
        await repo.sendOtp(full);
        setState(() => codeStep = true);
      } else {
        final ok = await repo.verifyOtp(full, code.text.trim());
        if (ok && !repo.isDemo) loadBrandForUser();
        if (!mounted) return;
        if (ok) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => widget.next()));
        } else {
          setState(() => error = 'الرمز غير صحيح، حاول مرة ثانية.');
        }
      }
    } catch (e) {
      setState(() => error = 'تعذر الإرسال. تأكد من الرقم وحاول مرة ثانية.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final parent = widget.role == Role.parent;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Pill(parent ? 'ولي أمر' : 'سائق', parent ? C.sun : C.mint),
            const SizedBox(height: 16),
            Text(codeStep ? 'أدخل رمز التحقق' : 'أدخل رقم جوالك', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(codeStep ? 'أرسلنا رمزا من 6 أرقام إلى جوالك.' : 'نرسل لك رمز تحقق. لا حاجة لكلمة مرور.', style: const TextStyle(color: C.ink2, height: 1.5)),
            const SizedBox(height: 28),
            if (!codeStep)
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(fontSize: 20, letterSpacing: 1),
                  decoration: InputDecoration(
                    prefixText: '+966  ',
                    hintText: '5X XXX XXXX',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: rMd, borderSide: BorderSide.none),
                  ),
                ),
              )
            else
              Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(filled: true, fillColor: Colors.white, counterText: '', border: OutlineInputBorder(borderRadius: rMd, borderSide: BorderSide.none)),
                ),
              ),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: C.coral, fontWeight: FontWeight.w600))),
            if (repo.isDemo && codeStep)
              const Padding(padding: EdgeInsets.only(top: 12), child: Text('وضع تجريبي: الرمز 123456', style: TextStyle(color: C.ink2, fontSize: 13))),
            const Spacer(),
            BigButton(busy ? '...' : (codeStep ? 'تأكيد' : 'إرسال الرمز'), busy ? () {} : _go),
          ]),
        ),
      ),
    );
  }
}
