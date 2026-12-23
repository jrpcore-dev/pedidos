import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/conversion_unidad.dart';
import '../../models/costo_historial.dart';
import '../../models/precio_historial.dart';
import '../../models/producto.dart';
import '../inventario/kardex_screen.dart';
import 'producto_form_screen.dart';

class ProductoDetalleScreen extends StatefulWidget {
  final int productoId;

  const ProductoDetalleScreen({super.key, required this.productoId});

  @override
  State<ProductoDetalleScreen> createState() => _ProductoDetalleScreenState();
}

class _ProductoDetalleScreenState extends State<ProductoDetalleScreen> {
  Producto? _producto;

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
    if (mounted) setState(() => _producto = producto);
  }

  @override
  Widget build(BuildContext context) {
    final producto = _producto;
    if (producto == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(producto.nombre),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductoFormScreen(producto: producto),
                ),
              ).then((_) => _cargar()),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Info'),
              Tab(text: 'Precios'),
              Tab(text: 'Costos'),
              Tab(text: 'Conversiones'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _infoTab(producto),
            _preciosTab(producto),
            _costosTab(producto),
            _conversionesTab(producto),
          ],
        ),
      ),
    );
  }

  Widget _infoTab(Producto p) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: colorScheme.primaryContainer,
                  child: Text(
                    p.nombre.isNotEmpty ? p.nombre[0].toUpperCase() : '?',
                    style: textTheme.displaySmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(p.nombre, style: textTheme.titleLarge),
                Text(
                  '${p.codigo}${p.codigoBarras != null ? ' · ${p.codigoBarras}' : ''}',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.outline,
                  ),
                ),
                const Divider(height: 32),
                _filaInfo('Categoría', p.categoriaNombre ?? 'Sin categoría'),
                _filaInfo('Unidad de venta', p.unidadNombre ?? '—'),
                _filaInfo('Costo actual', Formatters.moneda(p.costoActual)),
                _filaInfo('Precio de venta', Formatters.moneda(p.precioActual)),
                _filaInfo('Margen', '${Formatters.numero(p.margen)}%'),
                _filaInfo(
                  'Existencias',
                  '${Formatters.numero(p.existencia ?? 0)} ${p.etiquetaUnidad}',
                ),
                _filaInfo('Stock mínimo', Formatters.numero(p.stockMinimo)),
                _filaInfo('Estado', p.activo ? 'Activo' : 'Inactivo'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => KardexScreen(productoId: p.id!)),
          ),
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text('Ver kardex del producto'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _eliminar(p),
          style: OutlinedButton.styleFrom(foregroundColor: colorScheme.error),
          icon: const Icon(Icons.delete_outline),
          label: const Text('Eliminar producto'),
        ),
      ],
    );
  }

  Widget _filaInfo(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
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
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _preciosTab(Producto p) {
    return FutureBuilder<List<PrecioHistorial>>(
      future: context
          .read<AppProvider>()
          .productoRepository
          .obtenerHistorialPrecios(p.id!),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final historial = snapshot.data ?? [];
        if (historial.isEmpty) {
          return const EmptyState(
            icono: Icons.sell_outlined,
            titulo: 'Sin historial',
            subtitulo: 'El precio se registrará al actualizarlo',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: historial.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final h = historial[i];
            return ListTile(
              leading: const Icon(Icons.attach_money),
              title: Text(Formatters.moneda(h.precio)),
              subtitle: Text(
                '${Formatters.fechaHora(h.fecha)}${h.nota != null ? ' · ${h.nota}' : ''}',
              ),
              trailing: i > 0
                  ? _cambio(h.precio, historial[i - 1].precio)
                  : null,
            );
          },
        );
      },
    );
  }

  Widget _costosTab(Producto p) {
    return FutureBuilder<List<CostoHistorial>>(
      future: context
          .read<AppProvider>()
          .productoRepository
          .obtenerHistorialCostos(p.id!),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final historial = snapshot.data ?? [];
        if (historial.isEmpty) {
          return const EmptyState(
            icono: Icons.payments_outlined,
            titulo: 'Sin historial de costos',
            subtitulo: 'Los costos se registran en cada compra',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: historial.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final h = historial[i];
            return ListTile(
              leading: const Icon(Icons.shopping_cart_outlined),
              title: Text(Formatters.moneda(h.costo)),
              subtitle: Text(
                '${Formatters.fechaHora(h.fecha)}'
                '${h.proveedorNombre != null ? ' · ${h.proveedorNombre}' : ''}'
                '${h.nota != null ? ' · ${h.nota}' : ''}',
              ),
              trailing: i > 0 ? _cambio(h.costo, historial[i - 1].costo) : null,
            );
          },
        );
      },
    );
  }

  Widget _cambio(double actual, double anterior) {
    final dif = actual - anterior;
    final color = dif >= 0 ? context.estados.peligro : context.estados.exito;
    final icono = dif >= 0 ? Icons.arrow_upward : Icons.arrow_downward;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 16, color: color),
        Text(
          '${anterior == 0 ? 0 : (dif.abs() / anterior * 100).toStringAsFixed(1)}%',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _conversionesTab(Producto p) {
    return FutureBuilder<List<ConversionUnidad>>(
      future: context
          .read<AppProvider>()
          .productoRepository
          .obtenerConversiones(p.id!),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final conversiones = snapshot.data ?? [];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Conversiones de unidad',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Ejemplo: 1 caja = 50 piezas, 1 rollo = 100 m. '
              'Sirven para comprar y vender en unidades distintas.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (conversiones.isEmpty)
              const EmptyState(
                icono: Icons.swap_horiz,
                titulo: 'Sin conversiones',
              ),
            for (final c in conversiones)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.swap_horiz),
                title: Text(
                  '1 ${c.unidadNombre ?? ''} = ${Formatters.numero(c.factor)} '
                  '${p.etiquetaUnidad}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _eliminarConversion(c.id!, p),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => _agregarConversion(p),
              icon: const Icon(Icons.add),
              label: const Text('Agregar conversión'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _agregarConversion(Producto p) async {
    final app = context.read<AppProvider>();
    final unidades = await app.productoRepository.obtenerUnidades();
    if (!mounted) return;

    int? unidadId;
    double factor = 1;
    final resultado = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Nueva conversión'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: unidadId,
                decoration: const InputDecoration(labelText: 'Unidad'),
                items: [
                  for (final u in unidades)
                    if (u.id != p.unidadId)
                      DropdownMenuItem(value: u.id, child: Text(u.nombre)),
                ],
                onChanged: (v) => setState(() => unidadId = v),
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  labelText: '1 unidad = ¿cuántas piezas base?',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (v) => factor = double.tryParse(v) ?? 0,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, unidadId != null && factor > 0),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (resultado != true || unidadId == null) return;
    await app.productoRepository.guardarConversion(
      ConversionUnidad(productoId: p.id!, unidadId: unidadId!, factor: factor),
    );
    setState(() {});
  }

  Future<void> _eliminarConversion(int id, Producto p) async {
    final ok = await confirmarDialogo(
      context,
      titulo: 'Eliminar conversión',
      mensaje: '¿Deseas eliminar esta conversión?',
    );
    if (!ok || !mounted) return;
    await context.read<AppProvider>().productoRepository.eliminarConversion(id);
    setState(() {});
  }

  Future<void> _eliminar(Producto p) async {
    final ok = await confirmarDialogo(
      context,
      titulo: 'Eliminar producto',
      mensaje:
          '¿Seguro que quieres eliminar "${p.nombre}"?\n'
          'Esta acción no se puede deshacer.',
    );
    if (!ok || !mounted) return;
    await context.read<AppProvider>().productoRepository.eliminarProducto(
      p.id!,
    );
    if (mounted) {
      mostrarSnack(context, 'Producto eliminado');
      Navigator.pop(context);
    }
  }
}
