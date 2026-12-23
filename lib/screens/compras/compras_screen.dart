import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/compra.dart';
import 'compra_detalle_screen.dart';
import 'nueva_compra_screen.dart';

class ComprasScreen extends StatefulWidget {
  const ComprasScreen({super.key});

  @override
  State<ComprasScreen> createState() => _ComprasScreenState();
}

class _ComprasScreenState extends State<ComprasScreen> {
  late Future<List<Compra>> _compras;
  int _filtro = 0; // 0 hoy, 1 semana, 2 mes, 3 todas

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    final repo = context.read<AppProvider>().compraRepository;
    final ahora = DateTime.now();
    switch (_filtro) {
      case 0:
        _compras = repo.obtenerComprasPorFecha(
          ahora.copyWith(hour: 0, minute: 0, second: 0),
          ahora,
        );
      case 1:
        _compras = repo.obtenerComprasPorFecha(
          ahora.subtract(const Duration(days: 7)),
          ahora,
        );
      case 2:
        _compras = repo.obtenerComprasPorFecha(
          DateTime(ahora.year, ahora.month, 1),
          ahora,
        );
      default:
        _compras = repo.obtenerCompras();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarConMenu(
        title: const Text('Historial de compras'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Hoy')),
                    ButtonSegment(value: 1, label: Text('7 días')),
                    ButtonSegment(value: 2, label: Text('Mes')),
                    ButtonSegment(value: 3, label: Text('Todas')),
                  ],
                  selected: {_filtro},
                  onSelectionChanged: (s) {
                    setState(() {
                      _filtro = s.first;
                      _cargar();
                    });
                  },
                  showSelectedIcon: false,
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NuevaCompraScreen()),
        ).then((_) => setState(_cargar)),
        icon: const Icon(Icons.add),
        label: const Text('Nueva compra'),
      ),
      body: FutureBuilder<List<Compra>>(
        future: _compras,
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
          final compras = snapshot.data ?? [];
          if (compras.isEmpty) {
            return const EmptyState(
              icono: Icons.shopping_cart_outlined,
              titulo: 'Sin compras en este periodo',
            );
          }
          final total = compras.fold(0.0, (acc, c) => acc + c.total);
          return Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Total del periodo: ${Formatters.moneda(total)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: compras.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) => _filaCompra(compras[i]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filaCompra(Compra c) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colorScheme.tertiaryContainer,
        child: Icon(
          Icons.local_shipping,
          color: colorScheme.onTertiaryContainer,
        ),
      ),
      title: Text(
        '${c.folio} · ${c.proveedorNombre ?? 'Sin proveedor'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        Formatters.fechaHora(c.fecha),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          Formatters.moneda(c.total),
          maxLines: 1,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CompraDetalleScreen(compraId: c.id!)),
      ),
    );
  }
}
