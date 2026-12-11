import 'package:flutter/material.dart';
import '../theme.dart';

class Card0 extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  const Card0({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color = Colors.white});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: rLg, boxShadow: softShadow),
        child: child,
      );
}

class Avatar extends StatelessWidget {
  final String letter;
  final Color color;
  final double size;
  const Avatar(this.letter, this.color, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: .22), shape: BoxShape.circle),
        child: Text(letter, style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w700, color: C.ink)),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, this.color, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(40)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 15, color: color), const SizedBox(width: 6)],
          Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color == C.sun ? const Color(0xFF8A5F00) : color)),
        ]),
      );
}

class BigButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final Color? bg;
  final Color fg;
  const BigButton(this.label, this.onTap, {super.key, this.icon, this.bg, this.fg = Colors.white});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 58,
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: bg ?? C.night, foregroundColor: fg, shape: RoundedRectangleBorder(borderRadius: rMd)),
          onPressed: onTap,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 10)],
            Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
}
