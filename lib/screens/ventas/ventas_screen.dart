import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/venta.dart';
import 'venta_detalle_screen.dart';

class VentasScreen extends StatefulWidget {
  const VentasScreen({super.key});

  @override
  State<VentasScreen> createState() => _VentasScreenState();
}

class _VentasScreenState extends State<VentasScreen> {
  late Future<List<Venta>> _ventas;
  int _filtro = 0; // 0 hoy, 1 semana, 2 mes, 3 todas

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    final repo = context.read<AppProvider>().ventaRepository;
    final ahora = DateTime.now();
    switch (_filtro) {
      case 0:
        _ventas = repo.obtenerVentasPorFecha(
          ahora.copyWith(hour: 0, minute: 0, second: 0),
          ahora,
        );
      case 1:
        _ventas = repo.obtenerVentasPorFecha(
          ahora.subtract(const Duration(days: 7)),
          ahora,
        );
      case 2:
        _ventas = repo.obtenerVentasPorFecha(
          DateTime(ahora.year, ahora.month, 1),
          ahora,
        );
      default:
        _ventas = repo.obtenerVentas();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pedidos'),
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
      body: FutureBuilder<List<Venta>>(
        future: _ventas,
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
          final ventas = snapshot.data ?? [];
          if (ventas.isEmpty) {
            return const EmptyState(
              icono: Icons.receipt_outlined,
              titulo: 'Sin pedidos en este periodo',
            );
          }
          final total = ventas.fold(0.0, (acc, v) => acc + v.total);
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
                  itemCount: ventas.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final v = ventas[i];
                    return _filaVenta(v);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filaVenta(Venta v) {
    final colorScheme = Theme.of(context).colorScheme;
    final esCredito = v.estado == 'CREDITO';
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: esCredito
            ? context.estados.avisoFondo
            : colorScheme.primaryContainer,
        child: Icon(
          esCredito ? Icons.schedule : Icons.check,
          color: esCredito ? context.estados.aviso : colorScheme.primary,
        ),
      ),
      title: Text(
        '${v.folio} · ${v.clienteNombre ?? 'Público general'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        Formatters.fechaHora(v.fecha),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Formatters.moneda(v.total),
              maxLines: 1,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            v.metodoPago,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colorScheme.outline),
          ),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VentaDetalleScreen(ventaId: v.id!)),
      ).then((_) => setState(_cargar)),
    );
  }
}
