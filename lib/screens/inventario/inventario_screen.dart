import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/producto.dart';
import 'ajuste_screen.dart';
import 'kardex_screen.dart';
import 'movimientos_screen.dart';

class InventarioScreen extends StatefulWidget {
  const InventarioScreen({super.key});

  @override
  State<InventarioScreen> createState() => _InventarioScreenState();
}

class _InventarioScreenState extends State<InventarioScreen> {
  late Future<List<Producto>> _productos;
  String _busqueda = '';
  bool _soloStockBajo = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _productos = context
        .read<AppProvider>()
        .productoRepository
        .obtenerProductos();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarConMenu(
        title: const Text('Inventario'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Historial de movimientos',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MovimientosScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AjusteScreen()),
        ).then((_) => setState(_cargar)),
        icon: const Icon(Icons.edit_note),
        label: const Text('Ajustar existencia'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar producto…',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _busqueda = v.toLowerCase()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                avatar: Icon(
                  Icons.warning_amber,
                  size: 18,
                  color: context.estados.aviso,
                ),
                label: const Text('Solo stock bajo'),
                selected: _soloStockBajo,
                showCheckmark: false,
                onSelected: (v) => setState(() => _soloStockBajo = v),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Producto>>(
              future: _productos,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final todos = snapshot.data ?? [];
                final productos = todos
                    .where(
                      (p) =>
                          (!_soloStockBajo || p.stockBajo) &&
                          (_busqueda.isEmpty ||
                              p.nombre.toLowerCase().contains(_busqueda) ||
                              p.codigo.toLowerCase().contains(_busqueda)),
                    )
                    .toList();
                if (productos.isEmpty) {
                  return const EmptyState(
                    icono: Icons.warehouse_outlined,
                    titulo: 'Sin productos',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: productos.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final p = productos[i];
                    return ListTile(
                      title: Text(
                        p.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${p.codigo} · Stock mínimo ${Formatters.numero(p.stockMinimo)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (p.stockBajo)
                            Icon(
                              Icons.warning_amber,
                              color: context.estados.aviso,
                              size: 20,
                            ),
                          const SizedBox(width: 8),
                          Text(
                            '${Formatters.numero(p.existencia ?? 0)} ${p.etiquetaUnidad}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: p.stockBajo ? context.estados.aviso : null,
                            ),
                          ),
                        ],
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => KardexScreen(productoId: p.id!),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
