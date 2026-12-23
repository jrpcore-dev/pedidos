import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/impresora_service.dart';
import '../../core/theme.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/menu_scope.dart';
import '../shell.dart';

class ImpresoraScreen extends StatefulWidget {
  const ImpresoraScreen({super.key});

  @override
  State<ImpresoraScreen> createState() => _ImpresoraScreenState();
}

class _ImpresoraScreenState extends State<ImpresoraScreen> {
  List<DispositivoBt> _vinculados = [];
  final Map<String, DispositivoBt> _cercanos = {};
  StreamSubscription<DispositivoBt>? _suscripcion;
  bool _buscando = false;
  bool _cargoVinculados = false;
  String? _error;

  ValueListenable<int>? _indice;
  late final TextEditingController _negocio;
  late final TextEditingController _pie;

  @override
  void initState() {
    super.initState();
    final servicio = context.read<ImpresoraService>();
    _negocio = TextEditingController(text: servicio.nombreNegocio);
    _pie = TextEditingController(text: servicio.pieTicket);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Los vinculados se leen al abrir el módulo (no al iniciar la app) para no
    // pedir permisos de Bluetooth antes de que el usuario lo necesite.
    final indice = MenuScope.of(context)?.indiceActual;
    if (indice != _indice) {
      _indice?.removeListener(_alCambiarModulo);
      _indice = indice?..addListener(_alCambiarModulo);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _alCambiarModulo();
      });
    }
  }

  void _alCambiarModulo() {
    if (_indice?.value == Modulo.impresora && !_cargoVinculados) {
      _cargarVinculados();
    }
  }

  @override
  void dispose() {
    _indice?.removeListener(_alCambiarModulo);
    _suscripcion?.cancel();
    _negocio.dispose();
    _pie.dispose();
    super.dispose();
  }

  ImpresoraService get _servicio => context.read<ImpresoraService>();

  Future<void> _cargarVinculados() async {
    _cargoVinculados = true;
    try {
      final lista = await _servicio.emparejados();
      if (mounted) {
        setState(() {
          _vinculados = lista;
          _error = null;
        });
      }
    } on ImpresoraException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    }
  }

  Future<void> _alternarBusqueda() async {
    if (_buscando) {
      await _suscripcion?.cancel();
      setState(() => _buscando = false);
      return;
    }
    setState(() {
      _buscando = true;
      _cercanos.clear();
      _error = null;
    });
    if (!_cargoVinculados || _vinculados.isEmpty) await _cargarVinculados();
    _suscripcion = _servicio.buscar().listen(
      (d) {
        if (_vinculados.any((v) => v.direccion == d.direccion)) return;
        setState(() => _cercanos[d.direccion] = d);
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = e.toString());
      },
      onDone: () {
        if (mounted) setState(() => _buscando = false);
      },
    );
  }

  Future<void> _conectar(DispositivoBt d) async {
    await _suscripcion?.cancel();
    if (mounted) setState(() => _buscando = false);
    try {
      await _servicio.conectar(d);
      if (mounted) mostrarSnack(context, 'Conectado a ${d.nombreVisible}');
      // Al conectar a uno nuevo, Android lo vincula: refrescamos la lista.
      if (!d.emparejado) _cargarVinculados();
    } on ImpresoraException catch (e) {
      if (mounted) mostrarSnack(context, e.mensaje, error: true);
    }
  }

  Future<void> _ejecutar(Future<void> Function() accion, String exito) async {
    try {
      await accion();
      if (mounted) mostrarSnack(context, exito);
    } on ImpresoraException catch (e) {
      if (mounted) mostrarSnack(context, e.mensaje, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final servicio = context.watch<ImpresoraService>();
    return Scaffold(
      appBar: const AppBarConMenu(title: Text('Impresora')),
      body: !servicio.disponible
          ? const EmptyState(
              icono: Icons.print_disabled_outlined,
              titulo: 'Impresión Bluetooth no disponible',
              subtitulo:
                  'Abre la app en un teléfono o tableta Android '
                  'para conectar tu impresora de tickets.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _tarjetaEstado(servicio),
                const SizedBox(height: 24),
                _encabezadoDispositivos(),
                if (_error != null) _avisoError(_error!),
                _listaDispositivos(servicio),
                const SizedBox(height: 24),
                _tituloSeccion('Ticket'),
                _tarjetaTicket(servicio),
              ],
            ),
    );
  }

  Widget _tarjetaEstado(ImpresoraService s) {
    final colorScheme = Theme.of(context).colorScheme;
    final estados = context.estados;
    final g = s.guardada;
    final conectada = s.conectada;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: AppTema.duracionTransicion,
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: conectada
                        ? estados.exitoFondo
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    conectada ? Icons.print : Icons.print_outlined,
                    color: conectada
                        ? estados.exito
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g?.nombreVisible ?? 'Sin impresora',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      AnimatedSwitcher(
                        duration: AppTema.duracionTransicion,
                        child: Text(
                          key: ValueKey(
                            '${g?.direccion}$conectada${s.ocupada}',
                          ),
                          s.ocupada
                              ? 'Trabajando…'
                              : g == null
                              ? 'Busca y elige tu impresora abajo'
                              : conectada
                              ? 'Conectada'
                              : 'Desconectada · se conectará al imprimir',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: conectada
                                    ? estados.exito
                                    : colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.ocupada)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            if (g != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: s.ocupada
                          ? null
                          : () => _ejecutar(
                              s.imprimirPrueba,
                              'Prueba enviada a la impresora',
                            ),
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Imprimir prueba'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'Más opciones',
                    enabled: !s.ocupada,
                    onSelected: (op) {
                      switch (op) {
                        case 'desconectar':
                          _ejecutar(s.desconectar, 'Impresora desconectada');
                        case 'olvidar':
                          _ejecutar(s.olvidar, 'Impresora olvidada');
                      }
                    },
                    itemBuilder: (_) => [
                      if (conectada)
                        const PopupMenuItem(
                          value: 'desconectar',
                          child: ListTile(
                            leading: Icon(Icons.link_off),
                            title: Text('Desconectar'),
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'olvidar',
                        child: ListTile(
                          leading: Icon(Icons.delete_outline),
                          title: Text('Olvidar impresora'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tituloSeccion(String titulo, {Widget? accion}) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?accion,
        ],
      ),
    );
  }

  Widget _encabezadoDispositivos() {
    return _tituloSeccion(
      'Dispositivos Bluetooth',
      accion: FilledButton.tonalIcon(
        onPressed: _alternarBusqueda,
        icon: _buscando
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.bluetooth_searching),
        label: Text(_buscando ? 'Detener' : 'Buscar'),
      ),
    );
  }

  Widget _avisoError(String mensaje) {
    final estados = context.estados;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: estados.avisoFondo,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: estados.aviso),
          const SizedBox(width: 12),
          Expanded(child: Text(mensaje)),
        ],
      ),
    );
  }

  Widget _listaDispositivos(ImpresoraService s) {
    final cercanos = _cercanos.values.toList()
      ..sort((a, b) {
        if (a.esImpresora != b.esImpresora) return a.esImpresora ? -1 : 1;
        if (a.nombre.isEmpty != b.nombre.isEmpty) {
          return a.nombre.isEmpty ? 1 : -1;
        }
        return a.nombreVisible.compareTo(b.nombreVisible);
      });
    if (_vinculados.isEmpty && cercanos.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            _buscando
                ? 'Buscando impresoras cercanas…\nMantén la impresora encendida.'
                : 'Enciende tu impresora de tickets y toca "Buscar".',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Card(
      child: AnimatedSize(
        duration: AppTema.duracionTransicion,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          children: [
            if (_vinculados.isNotEmpty) ...[
              _subtitulo('Vinculados'),
              for (final d in _vinculados) _filaDispositivo(d, s),
            ],
            if (cercanos.isNotEmpty) ...[
              _subtitulo('Cercanos'),
              for (final d in cercanos) _filaDispositivo(d, s),
            ],
            if (_buscando) const LinearProgressIndicator(minHeight: 2),
          ],
        ),
      ),
    );
  }

  Widget _subtitulo(String texto) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          texto,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _filaDispositivo(DispositivoBt d, ImpresoraService s) {
    final colorScheme = Theme.of(context).colorScheme;
    final esActual = s.guardada?.direccion == d.direccion;
    return ListTile(
      leading: Icon(
        d.esImpresora ? Icons.print_outlined : Icons.bluetooth,
        color: esActual ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
      title: Text(
        d.nombreVisible,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(d.direccion),
      trailing: esActual && s.conectada
          ? Icon(Icons.check_circle, color: context.estados.exito)
          : Text(
              'Usar',
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
      onTap: s.ocupada ? null : () => _conectar(d),
    );
  }

  Widget _tarjetaTicket(ImpresoraService s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ancho del papel'),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 58, label: Text('58 mm')),
                ButtonSegment(value: 80, label: Text('80 mm')),
              ],
              selected: {s.anchoPapel},
              showSelectedIcon: false,
              onSelectionChanged: (v) =>
                  s.actualizarConfig(anchoPapel: v.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _negocio,
              decoration: const InputDecoration(
                labelText: 'Nombre en el encabezado',
                prefixIcon: Icon(Icons.storefront_outlined),
              ),
              onChanged: (v) => s.actualizarConfig(nombreNegocio: v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pie,
              decoration: const InputDecoration(
                labelText: 'Mensaje al pie',
                prefixIcon: Icon(Icons.short_text),
              ),
              onChanged: (v) => s.actualizarConfig(pieTicket: v),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Imprimir la nota al guardar un pedido'),
              subtitle: const Text('Puedes cambiarlo en cada pedido'),
              value: s.preguntarAlVender,
              onChanged: (v) => s.actualizarConfig(preguntarAlVender: v),
            ),
          ],
        ),
      ),
    );
  }
}
