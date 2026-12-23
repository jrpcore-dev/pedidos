import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Lector de códigos de barras / QR con la cámara.
///
/// Muestra un recuadro guía; al detectar un código el recuadro se pone verde,
/// aparece el código leído y el usuario lo confirma con "Capturar".
/// Devuelve el código con `Navigator.pop` o `null` si se cancela.
class EscanerScreen extends StatefulWidget {
  final String titulo;

  const EscanerScreen({super.key, this.titulo = 'Escanear código'});

  /// La cámara solo se usa en teléfonos y tabletas.
  static bool get disponible =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Abre el lector y devuelve el código capturado.
  static Future<String?> escanear(BuildContext context, {String? titulo}) {
    return Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => EscanerScreen(titulo: titulo ?? 'Escanear código'),
      ),
    );
  }

  @override
  State<EscanerScreen> createState() => _EscanerScreenState();
}

class _EscanerScreenState extends State<EscanerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
  );
  String? _codigo;
  bool _linterna = false;

  static const _verde = Color(0xFF8FCB9F);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _alDetectar(BarcodeCapture captura) {
    if (_codigo != null) return;
    for (final b in captura.barcodes) {
      final valor = b.rawValue?.trim();
      if (valor != null && valor.isNotEmpty) {
        HapticFeedback.mediumImpact();
        setState(() => _codigo = valor);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detectado = _codigo != null;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.titulo),
        actions: [
          IconButton(
            tooltip: _linterna ? 'Apagar linterna' : 'Encender linterna',
            icon: Icon(_linterna ? Icons.flash_on : Icons.flash_off),
            onPressed: () async {
              await _controller.toggleTorch();
              setState(() => _linterna = !_linterna);
            },
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _alDetectar,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  error.errorCode == MobileScannerErrorCode.permissionDenied
                      ? 'Permite el acceso a la cámara en los ajustes del '
                            'teléfono para escanear códigos.'
                      : 'No se pudo abrir la cámara.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          // Recuadro guía.
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 280,
              height: 180,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: detectado ? _verde : Colors.white70,
                  width: detectado ? 4 : 2,
                ),
                color: detectado
                    ? _verde.withValues(alpha: 0.15)
                    : Colors.transparent,
              ),
              child: detectado
                  ? const Icon(Icons.check_circle, color: _verde, size: 56)
                  : null,
            ),
          ),
          Positioned(left: 0, right: 0, bottom: 0, child: _panel(context)),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final codigo = _codigo;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: codigo == null
              ? Row(
                  key: const ValueKey('buscando'),
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text('Apunta la cámara al código de barras'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ],
                )
              : Column(
                  key: ValueKey(codigo),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Código detectado',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      codigo,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _codigo = null),
                            child: const Text('Escanear otro'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => Navigator.pop(context, codigo),
                            icon: const Icon(Icons.check),
                            label: const Text('Capturar'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
