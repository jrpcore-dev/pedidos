import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/constantes.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/menu_scope.dart';
import '../../core/widgets/numero_animado.dart';
import '../../data/repositories/dashboard_repository.dart';
import '../../models/venta.dart';
import '../inventario/stock_bajo_screen.dart';
import '../shell.dart';
import '../ventas/venta_detalle_screen.dart';
import '../ventas/ventas_screen.dart';

/// Inicio pensado para el vendedor: elegir a quién venderle es lo primero.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DatosInicio {
  final ResumenDia resumen;
  final double porCobrar;
  final List<ClienteRuta> clientes;
  final List<Venta> pedidosHoy;
  final int stockBajo;

  const _DatosInicio({
    required this.resumen,
    required this.porCobrar,
    required this.clientes,
    required this.pedidosHoy,
    required this.stockBajo,
  });
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<_DatosInicio> _datos;
  ValueListenable<int>? _indice;
  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _datos = _consultar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Al volver a Inicio se recalcula todo: no hace falta botón de actualizar.
    final indice = MenuScope.of(context)?.indiceActual;
    if (indice != _indice) {
      _indice?.removeListener(_alCambiarModulo);
      _indice = indice?..addListener(_alCambiarModulo);
    }
  }

  @override
  void dispose() {
    _indice?.removeListener(_alCambiarModulo);
    super.dispose();
  }

  void _alCambiarModulo() {
    if (_indice?.value == Modulo.inicio) _recargar();
  }

  Future<_DatosInicio> _consultar() async {
    final app = context.read<AppProvider>();
    final repo = app.dashboardRepository;
    final ahora = DateTime.now();
    final resultados = await Future.wait([
      repo.resumenDelDia(),
      repo.porCobrar(),
      repo.clientesParaPedido(),
      app.ventaRepository.obtenerVentasPorFecha(
        DateTime(ahora.year, ahora.month, ahora.day),
        ahora,
      ),
      repo.contarAlertas(),
    ]);
    return _DatosInicio(
      resumen: resultados[0] as ResumenDia,
      porCobrar: resultados[1] as double,
      clientes: resultados[2] as List<ClienteRuta>,
      pedidosHoy: resultados[3] as List<Venta>,
      stockBajo: (resultados[4] as Map<String, int>)['stockBajo'] ?? 0,
    );
  }

  void _recargar() {
    if (!mounted) return;
    setState(() {
      _datos = _consultar();
    });
  }

  void _pedidoPara(int? clienteId) =>
      MenuScope.of(context)?.nuevoPedido(clienteId);

  @override
  Widget build(BuildContext context) {
    final fecha = DateFormat('EEEE d \'de\' MMMM', 'es').format(DateTime.now());
    return Scaffold(
      appBar: AppBarConMenu(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Hoy'),
            Text(
              '${fecha[0].toUpperCase()}${fecha.substring(1)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: FutureBuilder<_DatosInicio>(
        future: _datos,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(
              icono: Icons.error_outline,
              titulo: 'No se pudo cargar el inicio',
              subtitulo:
                  '${snapshot.error}\nDesliza hacia abajo para reintentar.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snapshot.data!;
          final q = _busqueda.trim().toLowerCase();
          final clientes = d.clientes
              .where(
                (c) =>
                    c.nombre != AppConstantes.sinCliente &&
                    (q.isEmpty ||
                        c.nombre.toLowerCase().contains(q) ||
                        (c.direccion ?? '').toLowerCase().contains(q)),
              )
              .toList();
          return RefreshIndicator(
            onRefresh: () async {
              _recargar();
              await _datos;
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      _resumen(d),
                      if (d.stockBajo > 0) ...[
                        const SizedBox(height: 8),
                        _avisoStock(d.stockBajo),
                      ],
                      const SizedBox(height: 20),
                      Text(
                        '¿A quién le vas a vender?',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Buscar cliente por nombre o dirección',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (v) => setState(() => _busqueda = v),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                SliverList.builder(
                  itemCount: clientes.length,
                  itemBuilder: (context, i) => _filaCliente(clientes[i]),
                ),
                if (clientes.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Ningún cliente coincide con "$_busqueda". '
                        'Puedes levantar el pedido sin cliente.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: OutlinedButton.icon(
                      onPressed: () => _pedidoPara(null),
                      icon: const Icon(Icons.person_off_outlined),
                      label: const Text('Pedido sin cliente (público general)'),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                  sliver: SliverList.list(
                    children: _pedidosDeHoy(d.pedidosHoy),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Tres cifras que le importan al vendedor, en una sola franja.
  Widget _resumen(_DatosInicio d) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    Widget cifra(String etiqueta, double valor, String Function(double) f) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: NumeroAnimado(
                valor: valor,
                formato: f,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            Text(
              etiqueta,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onPrimaryContainer.withValues(alpha: 0.75),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          cifra('Vendido hoy', d.resumen.ventas, Formatters.moneda),
          const SizedBox(width: 12),
          cifra(
            'Pedidos',
            d.resumen.numeroVentas.toDouble(),
            (v) => v.round().toString(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => MenuScope.of(context)?.irA(Modulo.deudores),
              child: Row(
                children: [cifra('Por cobrar', d.porCobrar, Formatters.moneda)],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avisoStock(int cantidad) {
    final estados = context.estados;
    return Material(
      color: estados.avisoFondo,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const StockBajoScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.inventory_2_outlined, size: 20, color: estados.aviso),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  cantidad == 1
                      ? '1 producto está por agotarse'
                      : '$cantidad productos están por agotarse',
                ),
              ),
              Icon(Icons.chevron_right, color: estados.aviso),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filaCliente(ClienteRuta c) {
    final colorScheme = Theme.of(context).colorScheme;
    final estados = context.estados;
    final detalle = [
      if (c.direccion != null && c.direccion!.isNotEmpty) c.direccion!,
      c.ultimoPedido == null
          ? 'Sin pedidos aún'
          : 'Último pedido ${_haceCuanto(c.ultimoPedido!)}',
    ].join('\n');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: CircleAvatar(
        backgroundColor: colorScheme.secondaryContainer,
        foregroundColor: colorScheme.onSecondaryContainer,
        child: Text(c.nombre.isEmpty ? '?' : c.nombre[0].toUpperCase()),
      ),
      title: Text(c.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(detalle, maxLines: 2, overflow: TextOverflow.ellipsis),
      isThreeLine: detalle.contains('\n'),
      trailing: c.saldo > 0
          ? Text(
              'Debe ${Formatters.moneda(c.saldo)}',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: estados.aviso),
            )
          : Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
      onTap: () => _pedidoPara(c.id),
    );
  }

  List<Widget> _pedidosDeHoy(List<Venta> pedidos) {
    final textTheme = Theme.of(context).textTheme;
    return [
      Row(
        children: [
          Expanded(child: Text('Pedidos de hoy', style: textTheme.titleMedium)),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VentasScreen()),
            ).then((_) => _recargar()),
            child: const Text('Ver todos'),
          ),
        ],
      ),
      if (pedidos.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Todavía no levantas pedidos hoy. Elige un cliente de la lista para empezar.',
            style: textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        )
      else
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final v in pedidos.take(8))
                ListTile(
                  title: Text(
                    v.clienteNombre ?? 'Público general',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${v.folio}, ${DateFormat('HH:mm').format(v.fecha)}'
                    '${v.estado == 'CREDITO' ? ', a crédito' : ''}',
                  ),
                  trailing: Text(
                    Formatters.moneda(v.total),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VentaDetalleScreen(ventaId: v.id!),
                    ),
                  ).then((_) => _recargar()),
                ),
            ],
          ),
        ),
    ];
  }

  static String _haceCuanto(DateTime fecha) {
    final hoy = DateTime.now();
    final dias = DateTime(
      hoy.year,
      hoy.month,
      hoy.day,
    ).difference(DateTime(fecha.year, fecha.month, fecha.day)).inDays;
    if (dias <= 0) return 'hoy';
    if (dias == 1) return 'ayer';
    if (dias < 7) return 'hace $dias días';
    return 'el ${Formatters.fecha(fecha)}';
  }
}
