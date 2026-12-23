import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../data/repositories/compra_repository.dart';
import '../../models/producto.dart';
import '../../models/proveedor.dart';

class _ItemCompra {
  final Producto producto;
  double cantidad;
  double costoUnitario;

  _ItemCompra({
    required this.producto,
    required this.cantidad,
    required this.costoUnitario,
  });

  double get subtotal => cantidad * costoUnitario;
}

class NuevaCompraScreen extends StatefulWidget {
  const NuevaCompraScreen({super.key});

  @override
  State<NuevaCompraScreen> createState() => _NuevaCompraScreenState();
}

class _NuevaCompraScreenState extends State<NuevaCompraScreen> {
  final _busqueda = TextEditingController();
  final List<_ItemCompra> _items = [];

  List<Producto> _productos = [];
  List<Proveedor> _proveedores = [];
  int? _proveedorId;
  double _impuestos = 0;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    final app = context.read<AppProvider>();
    final productos = await app.productoRepository.obtenerProductos();
    final proveedores = await app.proveedorRepository.obtenerProveedores();
    if (mounted) {
      setState(() {
        _productos = productos;
        _proveedores = proveedores;
      });
    }
  }

  List<Producto> get _resultados {
    final q = _busqueda.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _productos
        .where(
          (p) =>
              p.nombre.toLowerCase().contains(q) ||
              p.codigo.toLowerCase().contains(q),
        )
        .take(8)
        .toList();
  }

  double get _subtotal => _items.fold(0.0, (acc, i) => acc + i.subtotal);
  double get _total => _subtotal + _impuestos;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva compra')),
      body: Column(
        children: [
          _seccionProveedor(),
          _buscador(),
          Expanded(
            child: _items.isEmpty
                ? const EmptyState(
                    icono: Icons.inventory_2_outlined,
                    titulo: 'Sin productos',
                    subtitulo: 'Agrega los productos de esta compra',
                  )
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) => _filaItem(_items[i], i),
                  ),
          ),
          _resumen(),
        ],
      ),
    );
  }

  Widget _seccionProveedor() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Row(
        children: [
          const Icon(Icons.local_shipping_outlined),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<int?>(
              isExpanded: true,
              hint: const Text('Proveedor'),
              value: _proveedorId,
              items: [
                for (final p in _proveedores)
                  DropdownMenuItem<int?>(value: p.id, child: Text(p.nombre)),
              ],
              onChanged: (v) => setState(() => _proveedorId = v),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buscador() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        children: [
          TextField(
            controller: _busqueda,
            decoration: const InputDecoration(
              hintText: 'Buscar producto…',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_resultados.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 4),
              constraints: const BoxConstraints(maxHeight: 200),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in _resultados)
                    ListTile(
                      dense: true,
                      title: Text(
                        p.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'Costo actual ${Formatters.moneda(p.costoActual)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () {
                        _busqueda.clear();
                        _agregarItem(p);
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _agregarItem(Producto p) async {
    var cantidad = 1.0;
    var costo = p.costoActual;

    final agregar = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(p.nombre),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Cantidad'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                initialValue: '1',
                onChanged: (v) => cantidad = double.tryParse(v) ?? 0,
              ),
              const SizedBox(height: 12),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Costo unitario'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                initialValue: costo.toStringAsFixed(2),
                onChanged: (v) => costo = double.tryParse(v) ?? 0,
              ),
              const SizedBox(height: 12),
              Text(
                'Subtotal: ${Formatters.moneda(cantidad * costo)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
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
              child: const Text('Agregar'),
            ),
          ],
        ),
      ),
    );
    if (agregar != true || cantidad <= 0) return;

    final existe = _items.indexWhere((i) => i.producto.id == p.id);
    setState(() {
      if (existe >= 0) {
        _items[existe] = _ItemCompra(
          producto: p,
          cantidad: _items[existe].cantidad + cantidad,
          costoUnitario: costo,
        );
      } else {
        _items.add(
          _ItemCompra(producto: p, cantidad: cantidad, costoUnitario: costo),
        );
      }
    });
  }

  Widget _filaItem(_ItemCompra item, int index) {
    return ListTile(
      title: Text(item.producto.nombre),
      subtitle: Text(
        '${Formatters.numero(item.cantidad)} ${item.producto.etiquetaUnidad} '
        '× ${Formatters.moneda(item.costoUnitario)}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Formatters.moneda(item.subtotal),
              maxLines: 1,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => setState(() => _items.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _resumen() {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      elevation: 8,
      color: colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Subtotal'),
                  Text(Formatters.moneda(_subtotal)),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('IVA / impuestos'),
                  SizedBox(
                    width: 80,
                    child: TextField(
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.right,
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: '0',
                      ),
                      onChanged: (v) =>
                          setState(() => _impuestos = double.tryParse(v) ?? 0),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    Formatters.moneda(_total),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _guardando ? null : _guardar,
                  icon: _guardando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: const Text('Registrar compra'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _guardar() async {
    if (_items.isEmpty) {
      mostrarSnack(context, 'Agrega al menos un producto', error: true);
      return;
    }
    setState(() => _guardando = true);
    try {
      final app = context.read<AppProvider>();
      await app.compraRepository.crearCompra(
        proveedorId: _proveedorId,
        fecha: DateTime.now(),
        lineas: [
          for (final item in _items)
            LineaCompra(
              productoId: item.producto.id!,
              cantidad: item.cantidad,
              costoUnitario: item.costoUnitario,
              unidadId: item.producto.unidadId,
            ),
        ],
        impuestos: _impuestos,
      );
      if (mounted) {
        mostrarSnack(context, 'Compra registrada: inventario aumentado');
        setState(() {
          _items.clear();
          _impuestos = 0;
          _proveedorId = null;
        });
        _cargarDatos();
      }
    } catch (e) {
      if (mounted) mostrarSnack(context, 'Error al guardar: $e', error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }
}
