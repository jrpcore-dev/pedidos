import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/services/impresora_service.dart';
import '../../core/theme.dart';
import '../../core/utils/constantes.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../models/detalle_venta.dart';
import '../../models/pago.dart';
import '../../models/venta.dart';

class VentaDetalleScreen extends StatefulWidget {
  final int ventaId;

  const VentaDetalleScreen({super.key, required this.ventaId});

  @override
  State<VentaDetalleScreen> createState() => _VentaDetalleScreenState();
}

class _VentaDetalleScreenState extends State<VentaDetalleScreen> {
  Venta? _venta;
  List<DetalleVenta> _detalle = [];
  List<Pago> _pagos = [];
  bool _imprimiendo = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final app = context.read<AppProvider>();
    final venta = await app.ventaRepository.obtenerVenta(widget.ventaId);
    final detalle = await app.ventaRepository.obtenerDetalle(widget.ventaId);
    final pagos = await app.ventaRepository.obtenerPagosVenta(widget.ventaId);
    if (mounted) {
      setState(() {
        _venta = venta;
        _detalle = detalle;
        _pagos = pagos;
      });
    }
  }

  double get _pagado => _pagos.fold(0.0, (acc, p) => acc + p.monto);
  double get _pendiente {
    final v = _venta;
    if (v == null) return 0;
    final saldo = v.total - _pagado;
    return saldo > 0 ? saldo : 0;
  }

  @override
  Widget build(BuildContext context) {
    final venta = _venta;
    if (venta == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final colorScheme = Theme.of(context).colorScheme;
    final esCredito = venta.estado == 'CREDITO';

    return Scaffold(
      appBar: AppBar(
        title: Text('Pedido ${venta.folio}'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (op) {
              if (op == 'devolucion') _devolucion(venta);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'devolucion',
                child: ListTile(
                  leading: Icon(Icons.assignment_return_outlined),
                  title: Text('Registrar devolución'),
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: context.watch<ImpresoraService>().disponible
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: _imprimiendo ? null : () => _imprimir(venta),
              icon: _imprimiendo
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print_outlined),
              label: const Text('Imprimir nota'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _fila('Folio', venta.folio),
                  _fila('Cliente', venta.clienteNombre ?? 'Público general'),
                  _fila('Fecha', Formatters.fechaHora(venta.fecha)),
                  _fila('Método de pago', venta.metodoPago),
                  _fila('Estado', venta.estado),
                  if (venta.nota != null) _fila('Nota', venta.nota!),
                  const Divider(),
                  _fila('Subtotal', Formatters.moneda(venta.subtotal)),
                  if (venta.descuento > 0)
                    _fila(
                      'Descuento',
                      '-${Formatters.moneda(venta.descuento)}',
                    ),
                  if (venta.impuestos > 0)
                    _fila('Impuestos', Formatters.moneda(venta.impuestos)),
                  _filaTotal('Total', Formatters.moneda(venta.total)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (esCredito) _tarjetaCredito(colorScheme),
          const SizedBox(height: 16),
          Text('Productos', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final d in _detalle) _filaProducto(d),
          const SizedBox(height: 96),
        ],
      ),
    );
  }

  Future<void> _imprimir(Venta v) async {
    setState(() => _imprimiendo = true);
    try {
      await context.read<ImpresoraService>().imprimirVenta(
        context.read<AppProvider>().ventaRepository,
        v.id!,
      );
      if (mounted) mostrarSnack(context, 'Ticket enviado a la impresora');
    } on ImpresoraException catch (e) {
      if (mounted) mostrarSnack(context, e.mensaje, error: true);
    } finally {
      if (mounted) setState(() => _imprimiendo = false);
    }
  }

  Widget _tarjetaCredito(ColorScheme colorScheme) {
    final v = _venta!;
    final estados = context.estados;
    return Card(
      color: estados.avisoFondo,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: estados.aviso,
                ),
                const SizedBox(width: 8),
                Text(
                  'Cuenta por cobrar',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: estados.aviso,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _fila('Total', Formatters.moneda(v.total)),
            _fila('Pagado', Formatters.moneda(_pagado)),
            _fila('Pendiente', Formatters.moneda(_pendiente)),
            const SizedBox(height: 4),
            if (_pagos.isNotEmpty) ...[
              const Divider(),
              Text(
                'Pagos registrados:',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (final p in _pagos)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.payments_outlined, size: 18),
                  title: Text(Formatters.moneda(p.monto)),
                  subtitle: Text(
                    '${Formatters.fechaHora(p.fecha)} · ${p.metodoPago}',
                  ),
                ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _pendiente > 0 ? () => _registrarPago(v) : null,
                icon: const Icon(Icons.add_card),
                label: Text(
                  _pendiente > 0
                      ? 'Registrar pago (${Formatters.moneda(_pendiente)})'
                      : 'Crédito liquidado',
                ),
              ),
            ),
          ],
        ),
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

  Widget _filaTotal(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              etiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              valor,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filaProducto(DetalleVenta d) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.sell_outlined),
        title: Text(
          d.productoNombre ?? 'Producto',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${Formatters.numero(d.cantidadVendida)} ${d.unidadVendida} '
          '× ${Formatters.moneda(d.precioVendido)}'
          '${d.descuento > 0 ? '\nDesc. ${Formatters.moneda(d.descuento)}' : ''}',
          maxLines: 2,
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
    );
  }

  Future<void> _registrarPago(Venta v) async {
    final app = context.read<AppProvider>();
    var monto = _pendiente;
    String metodo = 'EFECTIVO';

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final montoController = TextEditingController(
            text: monto.toStringAsFixed(2),
          );
          return AlertDialog(
            title: const Text('Registrar pago'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: montoController,
                  decoration: const InputDecoration(labelText: 'Monto'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (val) => monto = double.tryParse(val) ?? 0,
                ),
                const SizedBox(height: 12),
                DropdownButton<String>(
                  isExpanded: true,
                  value: metodo,
                  items: [
                    for (final m in AppConstantes.metodosPago)
                      if (m != 'CREDITO')
                        DropdownMenuItem(value: m, child: Text(m)),
                  ],
                  onChanged: (v) => setState(() => metodo = v!),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Registrar'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || monto <= 0) return;

    await app.ventaRepository.registrarPago(
      ventaId: v.id!,
      monto: monto,
      metodoPago: metodo,
    );
    if (mounted) {
      mostrarSnack(context, 'Pago registrado');
      _cargar();
    }
  }

  Future<void> _devolucion(Venta v) async {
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
            title: const Text('Devolución'),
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
                                  final c = double.tryParse(val) ?? 0;
                                  if (c > 0) {
                                    cantidades[d.productoId] = c;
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

    await app.ventaRepository.registrarDevolucion(
      ventaId: v.id!,
      cantidades: cantidades,
    );
    if (mounted) {
      mostrarSnack(context, 'Devolución registrada: inventario restaurado');
    }
  }
}
