import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/menu_scope.dart';
import '../../core/widgets/numero_animado.dart';
import '../../data/repositories/credito_repository.dart';
import '../shell.dart';
import 'deudor_detalle_screen.dart';

/// Clientes que compran a crédito y pagan en abonos.
class DeudoresScreen extends StatefulWidget {
  const DeudoresScreen({super.key});

  @override
  State<DeudoresScreen> createState() => _DeudoresScreenState();
}

class _DeudoresScreenState extends State<DeudoresScreen> {
  late Future<List<Deudor>> _deudores;
  ValueListenable<int>? _indice;
  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _deudores = _consultar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
    if (_indice?.value == Modulo.deudores) _recargar();
  }

  Future<List<Deudor>> _consultar() =>
      context.read<AppProvider>().creditoRepository.obtenerDeudores();

  void _recargar() {
    if (!mounted) return;
    setState(() {
      _deudores = _consultar();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBarConMenu(title: Text('Deudores')),
      body: FutureBuilder<List<Deudor>>(
        future: _deudores,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(
              icono: Icons.error_outline,
              titulo: 'No se pudieron cargar los deudores',
              subtitulo: snapshot.error.toString(),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final todos = snapshot.data!;
          if (todos.isEmpty) {
            return const EmptyState(
              icono: Icons.verified_outlined,
              titulo: 'Nadie te debe',
              subtitulo:
                  'Cuando guardes un pedido "a crédito", el cliente '
                  'aparecerá aquí para registrar sus abonos.',
            );
          }
          final total = todos.fold<double>(0, (acc, d) => acc + d.saldo);
          final q = _busqueda.trim().toLowerCase();
          final deudores = q.isEmpty
              ? todos
              : todos.where((d) => d.nombre.toLowerCase().contains(q)).toList();
          return RefreshIndicator(
            onRefresh: () async {
              _recargar();
              await _deudores;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _resumen(total, todos.length),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar deudor',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _busqueda = v),
                  ),
                ),
                for (final d in deudores) _fila(d),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _resumen(double total, int personas) {
    final estados = context.estados;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: estados.avisoFondo,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Te deben en total', style: textTheme.bodyMedium),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: NumeroAnimado(
                    valor: total,
                    formato: Formatters.moneda,
                    style: textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: estados.aviso,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text(
            personas == 1 ? '1 cliente' : '$personas clientes',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _fila(Deudor d) {
    final colorScheme = Theme.of(context).colorScheme;
    final notas = d.notasPendientes == 1
        ? '1 nota pendiente'
        : '${d.notasPendientes} notas pendientes';
    final abono = d.ultimoAbono == null
        ? 'sin abonos'
        : 'último abono ${Formatters.fecha(d.ultimoAbono!)}';
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colorScheme.secondaryContainer,
        foregroundColor: colorScheme.onSecondaryContainer,
        child: Text(d.nombre.isEmpty ? '?' : d.nombre[0].toUpperCase()),
      ),
      title: Text(d.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('$notas, $abono'),
      trailing: Text(
        Formatters.moneda(d.saldo),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: context.estados.aviso,
        ),
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              DeudorDetalleScreen(clienteId: d.clienteId, nombre: d.nombre),
        ),
      ).then((_) => _recargar()),
    );
  }
}
