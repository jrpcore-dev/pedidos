import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../data/repositories/reporte_repository.dart';

class _ReporteDef {
  final String titulo;
  final IconData icono;
  final Future<List<Map<String, dynamic>>> Function(
    ReporteRepository,
    DateTime,
    DateTime,
  )
  consulta;
  final List<String> columnas; // [nombreColumna, totalColumna]

  const _ReporteDef({
    required this.titulo,
    required this.icono,
    required this.consulta,
    required this.columnas,
  });
}

class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key});

  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  static final List<_ReporteDef> _reportes = [
    _ReporteDef(
      titulo: 'Ventas por fecha',
      icono: Icons.calendar_month_outlined,
      consulta: (r, d, h) => r.ventasPorDia(d, h),
      columnas: const ['periodo', 'total'],
    ),
    _ReporteDef(
      titulo: 'Ventas por cliente',
      icono: Icons.people_outline,
      consulta: (r, d, h) => r.ventasPorCliente(d, h),
      columnas: const ['nombre', 'total'],
    ),
    _ReporteDef(
      titulo: 'Ventas por producto',
      icono: Icons.sell_outlined,
      consulta: (r, d, h) => r.ventasPorProducto(d, h),
      columnas: const ['nombre', 'cantidad'],
    ),
    _ReporteDef(
      titulo: 'Ventas por método de pago',
      icono: Icons.payments_outlined,
      consulta: (r, d, h) => r.ventasPorMetodo(d, h),
      columnas: const ['metodo_pago', 'total'],
    ),
    _ReporteDef(
      titulo: 'Compras por fecha',
      icono: Icons.calendar_today_outlined,
      consulta: (r, d, h) => r.comprasPorDia(d, h),
      columnas: const ['periodo', 'total'],
    ),
    _ReporteDef(
      titulo: 'Compras por proveedor',
      icono: Icons.local_shipping_outlined,
      consulta: (r, d, h) => r.comprasPorProveedor(d, h),
      columnas: const ['nombre', 'total'],
    ),
    _ReporteDef(
      titulo: 'Utilidad por producto',
      icono: Icons.trending_up,
      consulta: (r, d, h) => r.utilidadPorProducto(d, h),
      columnas: const ['nombre', 'utilidad'],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBarConMenu(title: Text('Reportes')),
      body: GridView(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 130,
        ),
        children: [
          for (final r in _reportes)
            Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _abrirReporte(r),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          r.icono,
                          size: 22,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            r.titulo,
                            style: Theme.of(context).textTheme.titleSmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _abrirReporte(_ReporteDef def) async {
    final ahora = DateTime.now();
    var desde = DateTime(ahora.year, ahora.month, 1);
    var hasta = ahora;

    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: desde, end: hasta),
    );
    if (rango == null || !mounted) return;
    desde = rango.start;
    hasta = rango.end;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ResultadoReporteScreen(
          titulo: def.titulo,
          consulta: () => def.consulta(
            context.read<AppProvider>().reporteRepository,
            desde,
            hasta,
          ),
          columnas: def.columnas,
          desde: desde,
          hasta: hasta,
        ),
      ),
    );
  }
}

class _ResultadoReporteScreen extends StatefulWidget {
  final String titulo;
  final Future<List<Map<String, dynamic>>> Function() consulta;
  final List<String> columnas;
  final DateTime desde;
  final DateTime hasta;

  const _ResultadoReporteScreen({
    required this.titulo,
    required this.consulta,
    required this.columnas,
    required this.desde,
    required this.hasta,
  });

  @override
  State<_ResultadoReporteScreen> createState() =>
      _ResultadoReporteScreenState();
}

class _ResultadoReporteScreenState extends State<_ResultadoReporteScreen> {
  late Future<List<Map<String, dynamic>>> _datos;

  @override
  void initState() {
    super.initState();
    _datos = widget.consulta();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _datos,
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
          final datos = snapshot.data ?? [];
          if (datos.isEmpty) {
            return const EmptyState(
              icono: Icons.insert_chart_outlined,
              titulo: 'Sin datos en el periodo',
            );
          }
          final nombreCol = widget.columnas[0];
          final totalCol = widget.columnas[1];
          final total = datos.fold<double>(
            0,
            (acc, d) => acc + _valorColumna(d[totalCol]),
          );
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  '${Formatters.fecha(widget.desde)} – '
                  '${Formatters.fecha(widget.hasta)}\n'
                  'Total: ${Formatters.moneda(total)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: datos.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final d = datos[i];
                    return ListTile(
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text(
                        d[nombreCol].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${d['registros']} registros',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Formatters.moneda(_valorColumna(d[totalCol])),
                          maxLines: 1,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  double _valorColumna(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }
}
