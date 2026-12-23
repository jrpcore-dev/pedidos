import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../models/compra.dart';
import '../../models/detalle_compra.dart';

class CompraDetalleScreen extends StatefulWidget {
  final int compraId;

  const CompraDetalleScreen({super.key, required this.compraId});

  @override
  State<CompraDetalleScreen> createState() => _CompraDetalleScreenState();
}

class _CompraDetalleScreenState extends State<CompraDetalleScreen> {
  Compra? _compra;
  List<DetalleCompra> _detalle = [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final app = context.read<AppProvider>();
    final compra = await app.compraRepository.obtenerCompra(widget.compraId);
    final detalle = await app.compraRepository.obtenerDetalle(widget.compraId);
    if (mounted) {
      setState(() {
        _compra = compra;
        _detalle = detalle;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final compra = _compra;
    if (compra == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('Compra ${compra.folio}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.replay_outlined),
            tooltip: 'Devolución a proveedor',
            onPressed: () => _devolucion(compra),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _fila('Folio', compra.folio),
                  _fila('Proveedor', compra.proveedorNombre ?? 'Sin proveedor'),
                  _fila('Fecha', Formatters.fechaHora(compra.fecha)),
                  _fila('Estado', compra.estado),
                  if (compra.nota != null) _fila('Nota', compra.nota!),
                  const Divider(),
                  _fila('Subtotal', Formatters.moneda(compra.subtotal)),
                  if (compra.impuestos > 0)
                    _fila('Impuestos', Formatters.moneda(compra.impuestos)),
                  _fila('Total', Formatters.moneda(compra.total)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Productos', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final d in _detalle)
            Card(
              child: ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(
                  d.productoNombre ?? 'Producto',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${Formatters.numero(d.cantidad)} ${d.unidadAbreviatura ?? ''} '
                  '× ${Formatters.moneda(d.costoUnitario)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    Formatters.moneda(d.subtotal),
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _fila(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(etiqueta, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              valor,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _devolucion(Compra c) async {
    final app = context.read<AppProvider>();
    final cantidades = <int, double>{};

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final controllers = <int, TextEditingController>{
            for (final d in _detalle)
              d.productoId: TextEditingController(text: '0'),
          };
          return AlertDialog(
            title: const Text('Devolución a proveedor'),
            content: SizedBox(
              width: 320,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('¿Qué cantidad se devuelve?'),
                    const SizedBox(height: 8),
                    for (final d in _detalle)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(child: Text(d.productoNombre ?? '')),
                            SizedBox(
                              width: 80,
                              child: TextField(
                                controller: controllers[d.productoId],
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  hintText: '0',
                                ),
                                onChanged: (val) {
                                  final x = double.tryParse(val) ?? 0;
                                  if (x > 0) {
                                    cantidades[d.productoId] = x;
                                  } else {
                                    cantidades.remove(d.productoId);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Devolver'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || cantidades.isEmpty) return;

    await app.compraRepository.registrarDevolucion(
      compraId: c.id!,
      cantidades: cantidades,
    );
    if (mounted) {
      mostrarSnack(context, 'Devolución registrada: inventario descontado');
    }
  }
}
