import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/services/impresora_service.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/numero_animado.dart';
import '../../data/repositories/credito_repository.dart';
import '../ventas/venta_detalle_screen.dart';

/// Cuenta de un cliente a crédito: saldo, notas y abonos.
class DeudorDetalleScreen extends StatefulWidget {
  final int clienteId;
  final String nombre;

  const DeudorDetalleScreen({
    super.key,
    required this.clienteId,
    required this.nombre,
  });

  @override
  State<DeudorDetalleScreen> createState() => _DeudorDetalleScreenState();
}

class _DeudorDetalleScreenState extends State<DeudorDetalleScreen> {
  List<NotaCredito> _notas = [];
  List<Abono> _abonos = [];
  bool _cargando = true;

  CreditoRepository get _repo => context.read<AppProvider>().creditoRepository;

  double get _saldo => _notas.fold<double>(0, (acc, n) => acc + n.saldo);

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final notas = await _repo.obtenerNotas(widget.clienteId);
    final abonos = await _repo.historialAbonos(widget.clienteId);
    if (!mounted) return;
    setState(() {
      _notas = notas;
      _abonos = abonos;
      _cargando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.nombre),
          bottom: TabBar(
            tabs: [
              Tab(text: 'Notas (${_notas.where((n) => n.saldo > 0).length})'),
              Tab(text: 'Abonos (${_abonos.length})'),
            ],
          ),
        ),
        floatingActionButton: _saldo > 0
            ? FloatingActionButton.extended(
                heroTag: null,
                onPressed: _registrarAbono,
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Registrar abono'),
              )
            : null,
        body: _cargando
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _encabezado(),
                  Expanded(
                    child: TabBarView(
                      children: [_listaNotas(), _listaAbonos()],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _encabezado() {
    final estados = context.estados;
    final textTheme = Theme.of(context).textTheme;
    final liquidado = _saldo <= 0;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: liquidado ? estados.exitoFondo : estados.avisoFondo,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            liquidado ? 'Cuenta liquidada' : 'Saldo pendiente',
            style: textTheme.bodyMedium,
          ),
          NumeroAnimado(
            valor: _saldo,
            formato: Formatters.moneda,
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: liquidado ? estados.exito : estados.aviso,
            ),
          ),
          if (_abonos.isNotEmpty)
            Text(
              'Último abono: ${Formatters.moneda(_abonos.first.monto)} '
              'el ${Formatters.fecha(_abonos.first.fecha)}',
              style: textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  Widget _listaNotas() {
    if (_notas.isEmpty) {
      return const EmptyState(
        icono: Icons.receipt_long_outlined,
        titulo: 'Sin notas a crédito',
      );
    }
    final colorScheme = Theme.of(context).colorScheme;
    final estados = context.estados;
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 96, top: 8),
      itemCount: _notas.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final n = _notas[i];
        final pagada = n.saldo <= 0;
        return ListTile(
          title: Text('${n.folio}, ${Formatters.fecha(n.fecha)}'),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: n.total > 0 ? n.pagado / n.total : 1,
                ),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 5,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    color: pagada ? estados.exito : colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Pagado ${Formatters.moneda(n.pagado)} de '
                '${Formatters.moneda(n.total)}',
              ),
            ],
          ),
          trailing: pagada
              ? Icon(Icons.check_circle, color: estados.exito)
              : Text(
                  Formatters.moneda(n.saldo),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: estados.aviso,
                  ),
                ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => VentaDetalleScreen(ventaId: n.ventaId),
            ),
          ).then((_) => _cargar()),
        );
      },
    );
  }

  Widget _listaAbonos() {
    if (_abonos.isEmpty) {
      return const EmptyState(
        icono: Icons.history,
        titulo: 'Todavía no hay abonos',
        subtitulo: 'Cada pago que registres quedará aquí con su fecha.',
      );
    }
    final estados = context.estados;
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 96, top: 8),
      itemCount: _abonos.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final a = _abonos[i];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: estados.exitoFondo,
            foregroundColor: estados.exito,
            child: const Icon(Icons.south_west),
          ),
          title: Text(
            Formatters.moneda(a.monto),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${Formatters.fechaHora(a.fecha)}, ${_metodo(a.metodoPago)}\n'
            'Aplicado a ${a.folios.join(', ')}',
          ),
          isThreeLine: true,
        );
      },
    );
  }

  static String _metodo(String m) => switch (m) {
    'EFECTIVO' => 'efectivo',
    'TARJETA' => 'tarjeta',
    'TRANSFERENCIA' => 'transferencia',
    _ => m.toLowerCase(),
  };

  Future<void> _registrarAbono() async {
    final impresora = context.read<ImpresoraService>();
    final datos =
        await showModalBottomSheet<
          ({double monto, String metodo, bool imprimir})
        >(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) =>
              _FormAbono(saldo: _saldo, puedeImprimir: impresora.disponible),
        );
    if (datos == null || !mounted) return;

    final r = await _repo.registrarAbono(
      clienteId: widget.clienteId,
      monto: datos.monto,
      metodoPago: datos.metodo,
    );
    await _cargar();
    if (!mounted) return;

    final mensaje = r.saldoNuevo <= 0
        ? 'Abono registrado. ¡Cuenta liquidada!'
        : 'Abono registrado. Saldo pendiente ${Formatters.moneda(r.saldoNuevo)}';
    if (!datos.imprimir) {
      mostrarSnack(context, mensaje);
      return;
    }
    try {
      await impresora.imprimirAbono(
        cliente: widget.nombre,
        monto: r.aplicado,
        metodoPago: datos.metodo,
        saldoAnterior: r.saldoAnterior,
        saldoNuevo: r.saldoNuevo,
        folios: r.folios,
      );
      if (mounted) mostrarSnack(context, '$mensaje. Comprobante impreso');
    } on ImpresoraException catch (e) {
      if (mounted) mostrarSnack(context, '$mensaje. ${e.mensaje}', error: true);
    }
  }
}

class _FormAbono extends StatefulWidget {
  final double saldo;
  final bool puedeImprimir;

  const _FormAbono({required this.saldo, required this.puedeImprimir});

  @override
  State<_FormAbono> createState() => _FormAbonoState();
}

class _FormAbonoState extends State<_FormAbono> {
  final _monto = TextEditingController();
  String _metodo = 'EFECTIVO';
  late bool _imprimir = widget.puedeImprimir;

  double get _valor => double.tryParse(_monto.text.replaceAll(',', '')) ?? 0;

  @override
  void dispose() {
    _monto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final valor = _valor;
    final excede = valor > widget.saldo + 0.005;
    final restante = (widget.saldo - valor)
        .clamp(0, double.infinity)
        .toDouble();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Registrar abono', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Debe ${Formatters.moneda(widget.saldo)}'),
            const SizedBox(height: 16),
            TextField(
              controller: _monto,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: textTheme.headlineSmall,
              decoration: InputDecoration(
                labelText: '¿Cuánto abona?',
                prefixText: r'$ ',
                errorText: excede
                    ? 'Es más de lo que debe. Se aplicarán '
                          '${Formatters.moneda(widget.saldo)}'
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: Text('Todo (${Formatters.moneda(widget.saldo)})'),
                  onPressed: () => setState(
                    () => _monto.text = widget.saldo.toStringAsFixed(2),
                  ),
                ),
                if (widget.saldo >= 100)
                  ActionChip(
                    label: Text(
                      'La mitad (${Formatters.moneda(widget.saldo / 2)})',
                    ),
                    onPressed: () => setState(
                      () => _monto.text = (widget.saldo / 2).toStringAsFixed(2),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('¿Cómo paga?', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final (valor, etiqueta) in const [
                  ('EFECTIVO', 'Efectivo'),
                  ('TARJETA', 'Tarjeta'),
                  ('TRANSFERENCIA', 'Transferencia'),
                ])
                  ChoiceChip(
                    label: Text(etiqueta),
                    selected: _metodo == valor,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _metodo = valor),
                  ),
              ],
            ),
            if (widget.puedeImprimir)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.print_outlined),
                title: const Text('Imprimir comprobante'),
                value: _imprimir,
                onChanged: (v) => setState(() => _imprimir = v),
              )
            else
              const SizedBox(height: 16),
            if (valor > 0 && !excede)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  restante <= 0
                      ? 'Con este abono la cuenta queda liquidada.'
                      : 'Después del abono deberá ${Formatters.moneda(restante)}.',
                  style: textTheme.bodyMedium,
                ),
              ),
            FilledButton.icon(
              onPressed: valor <= 0
                  ? null
                  : () => Navigator.pop(context, (
                      monto: valor,
                      metodo: _metodo,
                      imprimir: _imprimir,
                    )),
              icon: const Icon(Icons.check),
              label: Text(
                valor <= 0
                    ? 'Escribe el monto'
                    : 'Registrar abono de ${Formatters.moneda(excede ? widget.saldo : valor)}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
