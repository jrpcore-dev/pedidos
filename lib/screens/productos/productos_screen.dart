import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/producto.dart';
import 'categorias_screen.dart';
import 'producto_detalle_screen.dart';
import 'producto_form_screen.dart';
import 'unidades_screen.dart';

class ProductosScreen extends StatefulWidget {
  const ProductosScreen({super.key});

  @override
  State<ProductosScreen> createState() => _ProductosScreenState();
}

class _ProductosScreenState extends State<ProductosScreen> {
  late Future<List<Producto>> _productos;
  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _productos = context
        .read<AppProvider>()
        .productoRepository
        .obtenerProductos();
  }

  void _recargar() {
    setState(() {
      _productos = context
          .read<AppProvider>()
          .productoRepository
          .obtenerProductos();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarConMenu(
        title: const Text('Productos'),
        actions: [
          PopupMenuButton<Widget>(
            tooltip: 'Catálogos',
            icon: const Icon(Icons.tune),
            onSelected: (pantalla) => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => pantalla),
            ).then((_) => _recargar()),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: CategoriasScreen(),
                child: ListTile(
                  leading: Icon(Icons.category_outlined),
                  title: Text('Categorías'),
                ),
              ),
              PopupMenuItem(
                value: UnidadesScreen(),
                child: ListTile(
                  leading: Icon(Icons.straighten_outlined),
                  title: Text('Unidades de medida'),
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProductoFormScreen()),
        ).then((_) => _recargar()),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo producto'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre, código o código de barras…',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _busqueda = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Producto>>(
              future: _productos,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return EmptyState(
                    icono: Icons.error_outline,
                    titulo: 'Error al cargar',
                    subtitulo: snapshot.error.toString(),
                  );
                }
                final todos = snapshot.data ?? [];
                final productos = _busqueda.isEmpty
                    ? todos
                    : todos
                          .where(
                            (p) =>
                                p.nombre.toLowerCase().contains(_busqueda) ||
                                p.codigo.toLowerCase().contains(_busqueda) ||
                                (p.codigoBarras ?? '').toLowerCase().contains(
                                  _busqueda,
                                ),
                          )
                          .toList();
                if (productos.isEmpty) {
                  return const EmptyState(
                    icono: Icons.inventory_2_outlined,
                    titulo: 'Sin productos',
                    subtitulo: 'Agrega tu primer producto con el botón +',
                  );
                }
                return ListView.separated(
                  itemCount: productos.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final p = productos[i];
                    return _filaProducto(p);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _filaProducto(Producto p) {
    final colorScheme = Theme.of(context).colorScheme;
    final stockBajo = p.stockBajo;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colorScheme.primaryContainer,
        child: Text(
          p.nombre.isNotEmpty ? p.nombre[0].toUpperCase() : '?',
          style: TextStyle(color: colorScheme.onPrimaryContainer),
        ),
      ),
      title: Text(p.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${p.codigo} · ${p.categoriaNombre ?? 'Sin categoría'}\n'
        'Existencias: ${Formatters.numero(p.existencia ?? 0)} ${p.etiquetaUnidad}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Formatters.moneda(p.precioActual),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                Formatters.moneda(p.costoActual),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colorScheme.outline),
              ),
            ],
          ),
          const SizedBox(width: 8),
          if (stockBajo)
            Icon(Icons.warning_amber, color: context.estados.aviso, size: 20),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProductoDetalleScreen(productoId: p.id!),
        ),
      ).then((_) => _recargar()),
    );
  }
}
