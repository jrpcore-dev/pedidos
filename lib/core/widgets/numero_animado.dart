import 'package:flutter/material.dart';

/// Texto numérico que anima su valor (conteo) cada vez que cambia.
///
/// La primera vez cuenta desde 0; después, desde el valor anterior.
class NumeroAnimado extends StatelessWidget {
  final double valor;
  final String Function(double) formato;
  final TextStyle? style;
  final TextAlign? textAlign;
  final Duration duracion;

  const NumeroAnimado({
    super.key,
    required this.valor,
    required this.formato,
    this.style,
    this.textAlign,
    this.duracion = const Duration(milliseconds: 700),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: valor),
      duration: duracion,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) =>
          Text(formato(v), maxLines: 1, textAlign: textAlign, style: style),
    );
  }
}
