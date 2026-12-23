import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/producto.dart';

class StockBajoScreen extends StatefulWidget {
  const StockBajoScreen({super.key});

  @override
  State<StockBajoScreen> createState() => _StockBajoScreenState();
}

class _StockBajoScreenState extends State<StockBajoScreen> {
  late Future<List<Producto>> _productos;

  @override
  void initState() {
    super.initState();
    _productos = context
        .read<AppProvider>()
        .inventarioRepository
        .obtenerStockBajo();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stock bajo')),
      body: FutureBuilder<List<Producto>>(
        future: _productos,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final productos = snapshot.data ?? [];
          if (productos.isEmpty) {
            return const EmptyState(
              icono: Icons.check_circle_outline,
              titulo: 'Todo en orden',
              subtitulo: 'No hay productos por debajo de su stock mínimo',
            );
          }
          return ListView.separated(
            itemCount: productos.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final p = productos[i];
              return ListTile(
                leading: Icon(
                  Icons.warning_amber,
                  color: context.estados.aviso,
                ),
                title: Text(
                  p.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  'Stock mínimo ${Formatters.numero(p.stockMinimo)} ${p.etiquetaUnidad}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  '${Formatters.numero(p.existencia ?? 0)} ${p.etiquetaUnidad}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: context.estados.aviso,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
