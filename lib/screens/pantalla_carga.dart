import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/providers/app_provider.dart';
import '../core/utils/constantes.dart';
import 'shell.dart';

/// Pantalla de arranque: se muestra mientras se abre la base de datos.
///
/// Dura al menos [_minimo] para que no parpadee y nunca más de [_maximo];
/// el mismo color de fondo que el arranque nativo de Android hace que la
/// transición sea continua.
class PantallaCarga extends StatefulWidget {
  const PantallaCarga({super.key});

  static const Color fondo = Color(0xFF46626E);

  @override
  State<PantallaCarga> createState() => _PantallaCargaState();
}

class _PantallaCargaState extends State<PantallaCarga> {
  static const _minimo = Duration(milliseconds: 700);
  static const _maximo = Duration(milliseconds: 2800);

  bool _lista = false;

  @override
  void initState() {
    super.initState();
    _arrancar();
  }

  Future<void> _arrancar() async {
    final app = context.read<AppProvider>();
    await Future.wait([
      app.iniciar().timeout(_maximo, onTimeout: () {}),
      Future<void>.delayed(_minimo),
    ]);
    if (mounted) setState(() => _lista = true);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOutCubic,
      child: _lista ? const HomeShell() : const _Logo(),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PantallaCarga.fondo,
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.85, end: 1),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutBack,
          builder: (context, escala, hijo) =>
              Transform.scale(scale: escala, child: hijo),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F4EF),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: const Icon(
                  Icons.receipt_long,
                  size: 56,
                  color: PantallaCarga.fondo,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                AppConstantes.nombreApp,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Pedidos y notas de venta',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
