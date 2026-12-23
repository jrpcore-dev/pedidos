import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/constantes.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/movimiento.dart';

class MovimientosScreen extends StatefulWidget {
  const MovimientosScreen({super.key});

  @override
  State<MovimientosScreen> createState() => _MovimientosScreenState();
}

class _MovimientosScreenState extends State<MovimientosScreen> {
  late Future<List<Movimiento>> _movimientos;
  String? _tipo;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _movimientos = context
        .read<AppProvider>()
        .inventarioRepository
        .obtenerMovimientos(tipo: _tipo);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Movimientos'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('Todos'),
                    selected: _tipo == null,
                    onSelected: (_) => setState(() {
                      _tipo = null;
                      _cargar();
                    }),
                  ),
                  for (final t in AppConstantes.tiposMovimiento)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text(_etiqueta(t)),
                        selected: _tipo == t,
                        onSelected: (_) => setState(() {
                          _tipo = t;
                          _cargar();
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: FutureBuilder<List<Movimiento>>(
        future: _movimientos,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final movimientos = snapshot.data ?? [];
          if (movimientos.isEmpty) {
            return const EmptyState(
              icono: Icons.swap_vert,
              titulo: 'Sin movimientos',
            );
          }
          return ListView.separated(
            itemCount: movimientos.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final m = movimientos[i];
              final esEntrada = m.esEntrada;
              return ListTile(
                leading: Icon(
                  esEntrada ? Icons.arrow_downward : Icons.arrow_upward,
                  color: esEntrada
                      ? context.estados.exito
                      : context.estados.peligro,
                ),
                title: Text(
                  m.productoNombre ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${m.tipoEtiqueta} · ${Formatters.fechaHora(m.fecha)}'
                  '${m.nota != null ? '\n${m.nota}' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${esEntrada ? '+' : ''}${Formatters.numero(m.cantidad)} '
                      '${m.unidadAbreviatura ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: esEntrada
                            ? context.estados.exito
                            : colorScheme.error,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _etiqueta(String tipo) {
    switch (tipo) {
      case 'COMPRA':
        return 'Compras';
      case 'VENTA':
        return 'Ventas';
      case 'DEVOLUCION_VENTA':
        return 'Dev. venta';
      case 'DEVOLUCION_COMPRA':
        return 'Dev. compra';
      case 'AJUSTE':
        return 'Ajustes';
      case 'MERMA':
        return 'Mermas';
      default:
        return tipo;
    }
  }
}
