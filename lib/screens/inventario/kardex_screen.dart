import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/movimiento.dart';
import '../../models/producto.dart';

/// Kardex de un producto: tabla de entradas/salidas/existencia acumulada.
class KardexScreen extends StatefulWidget {
  final int productoId;

  const KardexScreen({super.key, required this.productoId});

  @override
  State<KardexScreen> createState() => _KardexScreenState();
}

class _KardexScreenState extends State<KardexScreen> {
  Producto? _producto;
  List<Movimiento> _movimientos = [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final app = context.read<AppProvider>();
    final producto = await app.productoRepository.obtenerProducto(
      widget.productoId,
    );
    final movimientos = await app.inventarioRepository.obtenerKardex(
      widget.productoId,
    );
    if (mounted) {
      setState(() {
        _producto = producto;
        _movimientos = movimientos;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final producto = _producto;
    return Scaffold(
      appBar: AppBar(title: const Text('Kardex')),
      body: producto == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        producto.nombre,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${producto.codigo} · '
                        'Existencia actual: ${Formatters.numero(producto.existencia ?? 0)} '
                        '${producto.etiquetaUnidad}',
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _movimientos.isEmpty
                      ? const EmptyState(
                          icono: Icons.receipt_long_outlined,
                          titulo: 'Sin movimientos',
                        )
                      : ListView(
                          padding: const EdgeInsets.all(8),
                          children: [
                            _encabezado(),
                            for (final m in _movimientos) _filaMovimiento(m),
                          ],
                        ),
                ),
              ],
            ),
    );
  }

  Widget _encabezado() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              'FECHA',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _encabezadoStyle(),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'MOVIMIENTO',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _encabezadoStyle(),
            ),
          ),
          Expanded(
            child: Text(
              'ENTRADA',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _encabezadoStyle(),
            ),
          ),
          Expanded(
            child: Text(
              'SALIDA',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _encabezadoStyle(),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'EXISTENCIA',
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _encabezadoStyle(),
            ),
          ),
        ],
      ),
    );
  }

  TextStyle _encabezadoStyle() => TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.bold,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  Widget _filaMovimiento(Movimiento m) {
    final acumulado = _existenciaAcumulada(m.id);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: m.esEntrada
            ? context.estados.exitoFondo.withValues(alpha: 0.6)
            : context.estados.peligroFondo.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              Formatters.fecha(m.fecha),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              m.tipoEtiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Expanded(
            child: m.esEntrada
                ? Text(
                    Formatters.numero(m.cantidad),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.estados.exito,
                    ),
                  )
                : const Text(''),
          ),
          Expanded(
            child: !m.esEntrada
                ? Text(
                    Formatters.numero(m.cantidad.abs()),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.estados.peligro,
                    ),
                  )
                : const Text(''),
          ),
          Expanded(
            flex: 2,
            child: Text(
              Formatters.numero(acumulado),
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  /// Existencia acumulada hasta un movimiento inclusive.
  double _existenciaAcumulada(int? hastaId) {
    if (hastaId == null) return 0;
    double acum = 0;
    for (final m in _movimientos) {
      acum += m.cantidad;
      if (m.id == hastaId) break;
    }
    return acum;
  }
}
