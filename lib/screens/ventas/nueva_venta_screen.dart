import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/services/ajustes_service.dart';
import '../../core/services/impresora_service.dart';
import '../../core/theme.dart';
import '../../core/utils/constantes.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_bar_con_menu.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/escaner_screen.dart';
import '../../core/widgets/menu_scope.dart';
import '../../core/widgets/numero_animado.dart';
import '../../data/repositories/venta_repository.dart';
import '../../models/cliente.dart';
import '../../models/conversion_unidad.dart';
import '../../models/producto.dart';
import '../shell.dart';
import 'ventas_screen.dart';

class _ItemCarrito {
  final Producto producto;
  double cantidad;
  int? unidadId;
  String unidadAbreviatura;
  double factor = 1; // cuántas unidades base contiene la unidad elegida
  double precioUnitario; // precio por la unidad elegida
  double descuento = 0;

  _ItemCarrito({
    required this.producto,
    required this.cantidad,
    this.unidadId,
    required this.unidadAbreviatura,
    required this.precioUnitario,
  });

  double get cantidadBase => cantidad * factor;
  double get subtotal => (cantidad * precioUnitario) - descuento;
  bool get sinExistencia => cantidadBase > (producto.existencia ?? 0);
}

/// Levantar un pedido en tres pasos: cliente, productos y confirmar.
class NuevaVentaScreen extends StatefulWidget {
  const NuevaVentaScreen({super.key});

  @override
  State<NuevaVentaScreen> createState() => _NuevaVentaScreenState();
}

class _NuevaVentaScreenState extends State<NuevaVentaScreen> {
  final List<_ItemCarrito> _carrito = [];
  ValueListenable<int>? _indice;
  ValueListenable<SolicitudPedido?>? _solicitud;

  List<Producto> _productos = [];
  List<Cliente> _clientes = [];
  Map<int, List<ConversionUnidad>> _presentaciones = {};
  Map<int, double> _preciosCliente = {};
  int? _clienteId;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final menu = MenuScope.of(context);
    // Recarga existencias y clientes al entrar al módulo.
    if (menu?.indiceActual != _indice) {
      _indice?.removeListener(_alCambiarModulo);
      _indice = menu?.indiceActual?..addListener(_alCambiarModulo);
    }
    // Inicio puede abrir el pedido con un cliente ya elegido.
    if (menu?.solicitudPedido != _solicitud) {
      _solicitud?.removeListener(_alSolicitarPedido);
      _solicitud = menu?.solicitudPedido?..addListener(_alSolicitarPedido);
      _clienteId = _solicitud?.value?.clienteId ?? _clienteId;
    }
  }

  void _alCambiarModulo() {
    if (_indice?.value == Modulo.pedido) _cargarDatos();
  }

  void _alSolicitarPedido() {
    final s = _solicitud?.value;
    if (s != null && mounted) setState(() => _clienteId = s.clienteId);
  }

  @override
  void dispose() {
    _indice?.removeListener(_alCambiarModulo);
    _solicitud?.removeListener(_alSolicitarPedido);
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    final app = context.read<AppProvider>();
    final productos = await app.productoRepository.obtenerProductos();
    final clientes = await app.clienteRepository.obtenerClientes();
    final presentaciones = await app.productoRepository.obtenerTodasConversiones();
    final preciosCliente = await app.precioClienteRepository.mapaPorCliente(_clienteId);
    if (mounted) {
      setState(() {
        _productos = productos.where((p) => p.activo).toList();
        _clientes = clientes;
        _presentaciones = presentaciones;
        _preciosCliente = preciosCliente;
      });
    }
  }

  Future<void> _cargarPreciosCliente() async {
    final precios = await context.read<AppProvider>().precioClienteRepository.mapaPorCliente(_clienteId);
    if (!mounted) return;
    setState(() {
      _preciosCliente = precios;
      // Actualiza precios de líneas que aún usan precio base (sin descuento manual).
      for (final item in _carrito) {
        final especial = _preciosCliente[item.producto.id];
        if (especial != null) {
          item.precioUnitario = especial * item.factor;
        } else {
          // vuelve al precio normal de la presentación
          item.precioUnitario = item.producto.precioActual * item.factor;
        }
      }
    });
  }

  double _precioPara(Producto p) => _preciosCliente[p.id] ?? p.precioActual;

  Cliente? get _cliente {
    for (final c in _clientes) {
      if (c.id == _clienteId) return c;
    }
    return null;
  }

  double get _subtotal =>
      _carrito.fold(0.0, (acc, item) => acc + item.subtotal);

  int get _piezas => _carrito.length;

  // ------------------------------------------------------------ Carrito

  void _sumar(Producto p) {
    setState(() {
      final existente = _carrito
          .where((i) => i.producto.id == p.id && i.factor == 1)
          .firstOrNull;
      if (existente != null) {
        existente.cantidad += 1;
      } else {
        _carrito.add(
          _ItemCarrito(
            producto: p,
            cantidad: 1,
            unidadId: p.unidadId,
            unidadAbreviatura: p.etiquetaUnidad,
            precioUnitario: _precioPara(p),
          ),
        );
      }
    });
  }

  void _restar(Producto p) {
    final item = _carrito
        .where((i) => i.producto.id == p.id && i.factor == 1)
        .lastOrNull;
    if (item == null) return;
    setState(() {
      item.cantidad -= 1;
      if (item.cantidad <= 0) _carrito.remove(item);
    });
  }

  /// Agrega una caja, bulto, paquete... completo.
  void _sumarPresentacion(Producto p, ConversionUnidad c) {
    setState(() {
      final existente = _carrito
          .where((i) => i.producto.id == p.id && i.factor == c.factor)
          .firstOrNull;
      if (existente != null) {
        existente.cantidad += 1;
      } else {
        final base = _precioPara(p);
        final precio = c.precio > 0 ? c.precio : base * c.factor;
        _carrito.add(
          _ItemCarrito(
            producto: p,
            cantidad: 1,
            unidadId: c.unidadId,
            unidadAbreviatura: c.unidadNombre ?? 'Caja',
            precioUnitario: precio,
          )..factor = c.factor,
        );
      }
    });
  }

  double _piezasSueltas(Producto p) => _carrito
      .where((i) => i.producto.id == p.id && i.factor == 1)
      .fold(0.0, (acc, i) => acc + i.cantidad);

  double _presentacionesEnPedido(Producto p, ConversionUnidad c) => _carrito
      .where((i) => i.producto.id == p.id && i.factor == c.factor)
      .fold(0.0, (acc, i) => acc + i.cantidad);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarConMenu(
        title: const Text('Nuevo pedido'),
        actions: [
          if (_carrito.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Descartar pedido',
              onPressed: _descartar,
            ),
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: 'Pedidos anteriores',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VentasScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _encabezadoCliente(),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppTema.duracionTransicion,
              child: _carrito.isEmpty ? _vacio() : _listaCarrito(),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            child: _carrito.isEmpty
                ? const SizedBox(width: double.infinity)
                : _barraInferior(),
          ),
        ],
      ),
    );
  }

  Widget _encabezadoCliente() {
    final colorScheme = Theme.of(context).colorScheme;
    final cliente = _cliente;
    final nombre = _clienteId == null
        ? AppConstantes.sinCliente
        : cliente?.nombre ?? 'Cliente';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Material(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _elegirCliente,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: colorScheme.secondaryContainer,
                  foregroundColor: colorScheme.onSecondaryContainer,
                  child: Icon(
                    _clienteId == null
                        ? Icons.person_outline
                        : Icons.storefront_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cliente',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _elegirCliente,
                  child: const Text('Cambiar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _vacio() {
    return Center(
      key: const ValueKey('vacio'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EmptyState(
            icono: Icons.add_shopping_cart_outlined,
            titulo: 'El pedido está vacío',
            subtitulo: 'Agrega los productos que el cliente te pide.',
          ),
          FilledButton.icon(
            onPressed: _abrirCatalogo,
            icon: const Icon(Icons.add),
            label: const Text('Agregar productos'),
          ),
        ],
      ),
    );
  }

  Widget _listaCarrito() {
    final colorScheme = Theme.of(context).colorScheme;
    final estados = context.estados;
    return ListView(
      key: const ValueKey('lista'),
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final item in _carrito)
          Dismissible(
            key: ObjectKey(item),
            direction: DismissDirection.endToStart,
            background: Container(
              color: estados.peligroFondo,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              child: Icon(Icons.delete_outline, color: estados.peligro),
            ),
            onDismissed: (_) => setState(() => _carrito.remove(item)),
            child: ListTile(
              title: Text(
                item.producto.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _selectorPresentacion(item),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'a ${Formatters.moneda(item.precioUnitario)}'
                          '${item.descuento > 0 ? ', desc. ${Formatters.moneda(item.descuento)}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (item.factor != 1)
                    Text(
                      'Son ${Formatters.numero(item.cantidadBase)} ${item.producto.etiquetaUnidad}',
                    ),
                  if (item.sinExistencia)
                    Text(
                      'Solo hay ${Formatters.numero(item.producto.existencia ?? 0)} ${item.producto.etiquetaUnidad}',
                      style: TextStyle(color: estados.aviso),
                    ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.moneda(item.subtotal),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 4),
                  _Contador(
                    cantidad: item.cantidad,
                    onRestar: () => setState(() {
                      item.cantidad -= 1;
                      if (item.cantidad <= 0) _carrito.remove(item);
                    }),
                    onSumar: () => setState(() => item.cantidad += 1),
                  ),
                ],
              ),
              onTap: () => _editarItem(item),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: OutlinedButton.icon(
            onPressed: _abrirCatalogo,
            icon: const Icon(Icons.add),
            label: const Text('Agregar más productos'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(
            'Toca un producto para cambiar unidad, precio o descuento. '
            'Desliza a la izquierda para quitarlo.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  /// Botón junto al producto para elegir cómo se vende (pieza por defecto).
  Widget _selectorPresentacion(_ItemCarrito item) {
    final p = item.producto;
    final opciones = <({int? id, String nombre, double factor, double precio})>[
      (
        id: p.unidadId,
        nombre: p.unidadNombre ?? 'Pieza',
        factor: 1,
        precio: p.precioActual,
      ),
      for (final c in _presentaciones[p.id] ?? const <ConversionUnidad>[])
        (
          id: c.unidadId,
          nombre: c.unidadNombre ?? '',
          factor: c.factor,
          precio: c.precioCon(p.precioActual),
        ),
    ];
    final actual = opciones.firstWhere(
      (o) => o.factor == item.factor,
      orElse: () => opciones.first,
    );
    final colorScheme = Theme.of(context).colorScheme;
    final etiqueta = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          actual.nombre,
          style: TextStyle(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (opciones.length > 1)
          Icon(Icons.arrow_drop_down, size: 20, color: colorScheme.onSurface),
      ],
    );
    if (opciones.length == 1) return etiqueta;
    return PopupMenuButton<double>(
      tooltip: 'Cómo se vende',
      initialValue: item.factor,
      onSelected: (factor) {
        final o = opciones.firstWhere((o) => o.factor == factor);
        setState(() {
          item
            ..factor = o.factor
            ..unidadId = o.id
            ..unidadAbreviatura = o.factor == 1 ? p.etiquetaUnidad : o.nombre
            ..precioUnitario = o.precio;
        });
      },
      itemBuilder: (_) => [
        for (final o in opciones)
          PopupMenuItem(
            value: o.factor,
            child: Text(
              o.factor == 1
                  ? '${o.nombre} (${Formatters.moneda(p.precioActual)})'
                  : '${o.nombre} de ${Formatters.numero(o.factor)} ${p.etiquetaUnidad} '
                        '(${Formatters.moneda(p.precioActual * o.factor)})',
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.only(left: 8, right: 2, top: 2, bottom: 2),
        decoration: BoxDecoration(
          border: Border.all(color: colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: etiqueta,
      ),
    );
  }

  Widget _barraInferior() {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _piezas == 1 ? '1 producto' : '$_piezas productos',
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: NumeroAnimado(
                        valor: _subtotal,
                        formato: Formatters.moneda,
                        duracion: const Duration(milliseconds: 400),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _guardando ? null : _confirmar,
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Revisar pedido'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- Pasos

  Future<void> _elegirCliente() async {
    final elegido = await showModalBottomSheet<({int? id})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _SelectorCliente(
        clientes: _clientes,
        seleccionado: _clienteId,
        onClienteCreado: (c) {
          // se recarga lista luego
        },
      ),
    );
    if (elegido == null) return;
    setState(() => _clienteId = elegido.id);
    await _cargarPreciosCliente();
  }

  Future<void> _abrirCatalogo() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => _Catalogo(
          productos: _productos,
          onEscanear: EscanerScreen.disponible
              ? () async {
                  final codigo = await EscanerScreen.escanear(
                    context,
                    titulo: 'Escanear producto',
                  );
                  if (codigo == null) return;
                  final p = _productos
                      .where(
                        (p) => p.codigo == codigo || p.codigoBarras == codigo,
                      )
                      .firstOrNull;
                  if (p == null) {
                    if (context.mounted) {
                      mostrarSnack(
                        context,
                        'Ningún producto tiene el código $codigo',
                        error: true,
                      );
                    }
                    return;
                  }
                  _sumar(p);
                  setSheet(() {});
                }
              : null,
          cantidadEn: _piezasSueltas,
          presentacionesDe: (p) =>
              _presentaciones[p.id] ?? const <ConversionUnidad>[],
          enPedido: _presentacionesEnPedido,
          onSumarPresentacion: (p, c) {
            _sumarPresentacion(p, c);
            setSheet(() {});
          },
          productosEnPedido: _piezas,
          onSumar: (p) {
            _sumar(p);
            setSheet(() {});
          },
          onRestar: (p) {
            _restar(p);
            setSheet(() {});
          },
        ),
      ),
    );
  }

  Future<void> _editarItem(_ItemCarrito item) async {
    final p = item.producto;
    final app = context.read<AppProvider>();
    final conversiones = await app.productoRepository.obtenerConversiones(
      p.id!,
    );
    if (!mounted) return;

    final unidades = <({int? id, String nombre, double factor})>[
      (id: p.unidadId, nombre: p.etiquetaUnidad, factor: 1.0),
      for (final c in conversiones)
        (id: c.unidadId, nombre: c.unidadNombre ?? '', factor: c.factor),
    ];
    var seleccion = unidades.indexWhere((u) => u.factor == item.factor);
    if (seleccion < 0) seleccion = 0;
    var cantidad = item.cantidad;
    var precio = item.precioUnitario;
    var descuento = item.descuento;

    final resultado = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(p.nombre),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (unidades.length > 1) ...[
                  DropdownButtonFormField<int>(
                    initialValue: seleccion,
                    decoration: const InputDecoration(labelText: 'Unidad'),
                    items: [
                      for (var i = 0; i < unidades.length; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            i == 0
                                ? unidades[i].nombre
                                : '${unidades[i].nombre} (${Formatters.numero(unidades[i].factor)} ${p.etiquetaUnidad})',
                          ),
                        ),
                    ],
                    onChanged: (v) => setDialog(() {
                      final anterior = unidades[seleccion].factor;
                      seleccion = v ?? 0;
                      // Ajusta el precio sugerido a la nueva unidad.
                      precio = precio / anterior * unidades[seleccion].factor;
                    }),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Cantidad'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  initialValue: Formatters.numero(cantidad),
                  onChanged: (v) => setDialog(
                    () =>
                        cantidad = double.tryParse(v.replaceAll(',', '')) ?? 0,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: ValueKey(seleccion),
                  decoration: InputDecoration(
                    labelText: 'Precio por ${unidades[seleccion].nombre}',
                    prefixText: r'$ ',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  initialValue: precio.toStringAsFixed(2),
                  onChanged: (v) =>
                      setDialog(() => precio = double.tryParse(v) ?? 0),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Descuento',
                    prefixText: r'$ ',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  initialValue: descuento > 0
                      ? descuento.toStringAsFixed(2)
                      : '',
                  onChanged: (v) =>
                      setDialog(() => descuento = double.tryParse(v) ?? 0),
                ),
                const SizedBox(height: 16),
                Text(
                  'Importe ${Formatters.moneda(cantidad * precio - descuento)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'quitar'),
              child: const Text('Quitar del pedido'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'guardar'),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || resultado == null) return;
    setState(() {
      if (resultado == 'quitar' || cantidad <= 0) {
        _carrito.remove(item);
        return;
      }
      final u = unidades[seleccion];
      item
        ..cantidad = cantidad
        ..unidadId = u.id
        ..unidadAbreviatura = u.nombre
        ..factor = u.factor
        ..precioUnitario = precio
        ..descuento = descuento;
    });
  }

  Future<void> _editarPrecioRapido(_ItemCarrito item) async {
    final ctrl = TextEditingController(text: item.precioUnitario.toStringAsFixed(2));
    final precio = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.producto.nombre),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Precio por ',
            prefixText: r'$ ',
            helperText: 'Solo cambia el precio en esta nota.',
          ),
          onSubmitted: (_) => Navigator.pop(context, double.tryParse(ctrl.text)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(context, double.tryParse(ctrl.text)),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    if (precio == null || precio < 0) return;
    setState(() => item.precioUnitario = precio);
  }

  Future<void> _descartar() async {
    final ok = await confirmarDialogo(
      context,
      titulo: 'Descartar pedido',
      mensaje: 'Se quitarán todos los productos de este pedido.',
      textoConfirmar: 'Descartar',
    );
    if (ok) setState(_carrito.clear);
  }

  Future<void> _confirmar() async {
    final impresora = context.read<ImpresoraService>();
    final ajustes = context.read<AjustesService>();
    final datos = await showModalBottomSheet<_DatosConfirmacion>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _Confirmacion(
        cliente: _clienteId == null
            ? AppConstantes.sinCliente
            : _cliente?.nombre ?? 'Cliente',
        tieneCliente: _clienteId != null,
        items: _carrito,
        subtotal: _subtotal,
        puedeImprimir: impresora.disponible,
        imprimirPorDefecto: impresora.preguntarAlVender,
        descuentoHabilitado: ajustes.descuentoHabilitado,
      ),
    );
    if (datos != null) await _guardar(datos);
  }

  Future<void> _guardar(_DatosConfirmacion datos) async {
    for (final item in _carrito) {
      if (item.sinExistencia) {
        mostrarSnack(
          context,
          'No hay suficiente "${item.producto.nombre}": solo quedan '
          '${Formatters.numero(item.producto.existencia ?? 0)} '
          '${item.producto.etiquetaUnidad}.',
          error: true,
        );
        return;
      }
    }

    setState(() => _guardando = true);
    try {
      final app = context.read<AppProvider>();
      final ventaId = await app.ventaRepository.crearVenta(
        clienteId: _clienteId,
        fecha: DateTime.now(),
        lineas: [
          for (final item in _carrito)
            LineaVenta(
              productoId: item.producto.id!,
              cantidad: item.cantidadBase,
              // La cantidad se guarda en unidad base, así que el precio
              // también debe ir por unidad base (p. ej. caja → pieza).
              precioUnitario: item.precioUnitario / item.factor,
              costoUnitario: item.producto.costoActual,
              descuento: item.descuento,
              unidadId: item.producto.unidadId,
              presentacion: item.factor == 1 ? null : item.unidadAbreviatura,
              cantidadPresentacion: item.factor == 1 ? null : item.cantidad,
              precioPresentacion: item.factor == 1 ? null : item.precioUnitario,
            ),
        ],
        descuento: datos.descuento,
        impuestos: 0,
        metodoPago: datos.metodoPago,
        pagoInicial: datos.anticipo > 0 ? datos.anticipo : null,
      );
      if (!mounted) return;
      setState(() {
        _carrito.clear();
        _clienteId = null;
      });
      _cargarDatos();
      if (datos.imprimir) {
        await _imprimir(ventaId);
      } else {
        mostrarSnack(context, 'Pedido guardado');
      }
    } catch (e) {
      if (mounted) {
        mostrarSnack(context, 'No se pudo guardar el pedido: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _imprimir(int ventaId) async {
    final impresora = context.read<ImpresoraService>();
    try {
      await impresora.imprimirVenta(
        context.read<AppProvider>().ventaRepository,
        ventaId,
      );
      if (mounted) mostrarSnack(context, 'Pedido guardado y nota impresa');
    } on ImpresoraException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Pedido guardado. ${e.mensaje}'),
            action: impresora.guardada == null
                ? SnackBarAction(
                    label: 'Configurar',
                    onPressed: () =>
                        MenuScope.of(context)?.irA(Modulo.impresora),
                  )
                : null,
          ),
        );
    }
  }
}

// ------------------------------------------------------------ Widgets

/// Botones − cantidad + compactos.
class _Contador extends StatelessWidget {
  final double cantidad;
  final VoidCallback onRestar;
  final VoidCallback onSumar;

  const _Contador({
    required this.cantidad,
    required this.onRestar,
    required this.onSumar,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              cantidad <= 1 ? Icons.delete_outline : Icons.remove,
              size: 20,
            ),
            tooltip: cantidad <= 1 ? 'Quitar' : 'Uno menos',
            onPressed: onRestar,
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: Text(
              Formatters.numero(cantidad),
              key: ValueKey(cantidad),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add, size: 20),
            tooltip: 'Uno más',
            onPressed: onSumar,
          ),
        ],
      ),
    );
  }
}

class _SelectorCliente extends StatefulWidget {
  final List<Cliente> clientes;
  final int? seleccionado;
  final void Function(Cliente)? onClienteCreado;

  const _SelectorCliente({required this.clientes, required this.seleccionado, this.onClienteCreado});

  @override
  State<_SelectorCliente> createState() => _SelectorClienteState();
}

class _SelectorClienteState extends State<_SelectorCliente> {
  String _q = '';

  Widget _opcion({required int? id, required String titulo, String? subtitulo}) {
    final elegido = id == widget.seleccionado;
    return ListTile(
      selected: elegido,
      leading: Icon(elegido ? Icons.check_circle : Icons.storefront_outlined),
      title: Text(titulo),
      subtitle: subtitulo == null || subtitulo.isEmpty
          ? null
          : Text(subtitulo, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => Navigator.pop(context, (id: id)),
    );
  }

  Future<void> _nuevoClienteRapido() async {
    final nombre = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nuevo cliente'),
        content: TextField(
          controller: nombre,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nombre del cliente'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || nombre.text.trim().isEmpty || !mounted) return;
    final app = context.read<AppProvider>();
    final id = await app.clienteRepository.guardarCliente(Cliente(nombre: nombre.text.trim()));
    if (!mounted) return;
    Navigator.pop(context, (id: id));
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final lista = widget.clientes
        .where((c) =>
            c.nombre != AppConstantes.sinCliente &&
            (q.isEmpty || c.nombre.toLowerCase().contains(q) || (c.direccion ?? '').toLowerCase().contains(q)))
        .toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar cliente',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _q = v),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: _nuevoClienteRapido,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Nuevo'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              children: [
                if (q.isEmpty)
                  _opcion(id: null, titulo: AppConstantes.sinCliente, subtitulo: 'Venta de mostrador, sin cliente'),
                for (final c in lista)
                  _opcion(id: c.id, titulo: c.nombre, subtitulo: c.direccion),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Catalogo extends StatefulWidget {
  final List<Producto> productos;
  final VoidCallback? onEscanear;
  final double Function(Producto) cantidadEn;
  final List<ConversionUnidad> Function(Producto) presentacionesDe;
  final double Function(Producto, ConversionUnidad) enPedido;
  final void Function(Producto, ConversionUnidad) onSumarPresentacion;
  final int productosEnPedido;
  final ValueChanged<Producto> onSumar;
  final ValueChanged<Producto> onRestar;

  const _Catalogo({
    required this.productos,
    this.onEscanear,
    required this.cantidadEn,
    required this.presentacionesDe,
    required this.enPedido,
    required this.onSumarPresentacion,
    required this.productosEnPedido,
    required this.onSumar,
    required this.onRestar,
  });

  @override
  State<_Catalogo> createState() => _CatalogoState();
}

class _CatalogoState extends State<_Catalogo> {
  final _busqueda = TextEditingController();

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  List<Producto> get _filtrados {
    final q = _busqueda.text.trim().toLowerCase();
    if (q.isEmpty) return widget.productos;
    return widget.productos
        .where(
          (p) =>
              p.nombre.toLowerCase().contains(q) ||
              p.codigo.toLowerCase().contains(q) ||
              (p.codigoBarras ?? '').toLowerCase() == q,
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final productos = _filtrados;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _busqueda,
              decoration: InputDecoration(
                hintText: 'Buscar producto o código',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: widget.onEscanear == null
                    ? null
                    : IconButton(
                        tooltip: 'Escanear con la cámara',
                        icon: const Icon(Icons.qr_code_scanner),
                        onPressed: widget.onEscanear,
                      ),
              ),
              onChanged: (_) => setState(() {}),
              // Con lector de códigos: Enter agrega el primer resultado.
              onSubmitted: (_) {
                if (productos.isNotEmpty) widget.onSumar(productos.first);
                _busqueda.clear();
                setState(() {});
              },
            ),
          ),
          Expanded(
            child: productos.isEmpty
                ? const EmptyState(
                    icono: Icons.search_off,
                    titulo: 'Sin resultados',
                    subtitulo: 'Revisa el nombre o el código.',
                  )
                : ListView.builder(
                    controller: scroll,
                    itemCount: productos.length,
                    itemBuilder: (context, i) {
                      final p = productos[i];
                      final enPedido = widget.cantidadEn(p);
                      final existencia = p.existencia ?? 0;
                      return ListTile(
                        title: Text(
                          p.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${Formatters.moneda(p.precioActual)} por ${p.etiquetaUnidad}, '
                              'hay ${Formatters.numero(existencia)}',
                              style: existencia <= 0
                                  ? TextStyle(color: context.estados.aviso)
                                  : null,
                            ),
                            if (widget.presentacionesDe(p).isNotEmpty)
                              Wrap(
                                spacing: 6,
                                children: [
                                  for (final c in widget.presentacionesDe(p))
                                    ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: const Icon(Icons.add, size: 16),
                                      tooltip:
                                          'Agregar ${c.unidadNombre} de ${Formatters.numero(c.factor)} ${p.etiquetaUnidad}',
                                      label: Text(
                                        widget.enPedido(p, c) > 0
                                            ? '${c.unidadNombre} (${Formatters.numero(widget.enPedido(p, c))} en pedido)'
                                            : '${c.unidadNombre} de ${Formatters.numero(c.factor)}, '
                                                  '${Formatters.moneda(c.precioCon(p.precioActual))}',
                                      ),
                                      onPressed: () =>
                                          widget.onSumarPresentacion(p, c),
                                    ),
                                ],
                              ),
                          ],
                        ),
                        trailing: enPedido == 0
                            ? IconButton.filledTonal(
                                tooltip: 'Agregar',
                                icon: const Icon(Icons.add),
                                onPressed: () => widget.onSumar(p),
                              )
                            : _Contador(
                                cantidad: enPedido,
                                onRestar: () => widget.onRestar(p),
                                onSumar: () => widget.onSumar(p),
                              ),
                        onTap: () => widget.onSumar(p),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    widget.productosEnPedido == 0
                        ? 'Cerrar'
                        : 'Listo, ver pedido',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DatosConfirmacion {
  final String metodoPago;
  final double descuento;
  final double anticipo;
  final bool imprimir;

  const _DatosConfirmacion({
    required this.metodoPago,
    required this.descuento,
    required this.anticipo,
    required this.imprimir,
  });
}

/// Confirmación con aspecto de nota impresa: es lo que el cliente recibirá.
class _Confirmacion extends StatefulWidget {
  final String cliente;
  final bool tieneCliente;
  final List<_ItemCarrito> items;
  final double subtotal;
  final bool puedeImprimir;
  final bool imprimirPorDefecto;
  final bool descuentoHabilitado;

  const _Confirmacion({
    required this.cliente,
    required this.tieneCliente,
    required this.items,
    required this.subtotal,
    required this.puedeImprimir,
    required this.imprimirPorDefecto,
    required this.descuentoHabilitado,
  });

  @override
  State<_Confirmacion> createState() => _ConfirmacionState();
}

class _ConfirmacionState extends State<_Confirmacion> {
  String _metodo = 'EFECTIVO';
  double _descuento = 0;
  double _anticipo = 0;
  late bool _imprimir = widget.puedeImprimir && widget.imprimirPorDefecto;

  double get _descuentoAplicado => widget.descuentoHabilitado ? _descuento : 0;
  double get _total => widget.subtotal - _descuentoAplicado;

  static const _etiquetas = {
    'EFECTIVO': ('Efectivo', Icons.payments_outlined),
    'TARJETA': ('Tarjeta', Icons.credit_card),
    'TRANSFERENCIA': ('Transferencia', Icons.account_balance_outlined),
    'CREDITO': ('A crédito', Icons.schedule_outlined),
  };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final papel = oscuro
        ? colorScheme.surfaceContainerHighest
        : const Color(0xFFFCFBF7);
    final creditoSinCliente = _metodo == 'CREDITO' && !widget.tieneCliente;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // La nota de papel.
            PhysicalShape(
              clipper: const _BordeDentado(),
              color: papel,
              elevation: 2,
              shadowColor: Colors.black26,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Nota de pedido',
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.cliente}\n${Formatters.fechaHora(DateTime.now())}',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const _LineaPunteada(),
                    _filaColumnas(
                      'Producto',
                      'Cant.',
                      'P. unit.',
                      'Importe',
                      estilo: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final i in widget.items)
                      _filaColumnas(
                        i.factor == 1
                            ? i.producto.nombre
                            : '${i.producto.nombre} (${i.unidadAbreviatura})',
                        Formatters.numero(i.cantidad),
                        Formatters.moneda(i.precioUnitario),
                        Formatters.moneda(i.subtotal),
                      ),
                    const _LineaPunteada(),
                    _filaImporte(
                      'Subtotal',
                      Formatters.moneda(widget.subtotal),
                    ),
                    if (widget.descuentoHabilitado)
                      Row(
                        children: [
                          const Expanded(child: Text('Descuento')),
                          SizedBox(
                            width: 110,
                            child: TextField(
                              textAlign: TextAlign.right,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: '0.00',
                                prefixText: r'$ ',
                              ),
                              onChanged: (v) => setState(() {
                                final d = double.tryParse(v) ?? 0;
                                _descuento = d.clamp(0, widget.subtotal).toDouble();
                              }),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Total',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        NumeroAnimado(
                          valor: _total,
                          formato: Formatters.moneda,
                          duracion: const Duration(milliseconds: 400),
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('¿Cómo paga?', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in AppConstantes.metodosPago)
                  ChoiceChip(
                    avatar: Icon(_etiquetas[m]!.$2, size: 18),
                    label: Text(_etiquetas[m]!.$1),
                    selected: _metodo == m,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _metodo = m),
                  ),
              ],
            ),
            if (_metodo == 'CREDITO' && widget.tieneCliente)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Anticipo (opcional)',
                    prefixText: r'$ ',
                    helperText: _anticipo > 0
                        ? 'Quedará debiendo ${Formatters.moneda((_total - _anticipo).clamp(0, double.infinity).toDouble())}'
                        : 'Lo que paga hoy; el resto queda a crédito',
                  ),
                  onChanged: (v) => setState(() {
                    final a = double.tryParse(v) ?? 0;
                    _anticipo = a.clamp(0, _total).toDouble();
                  }),
                ),
              ),
            if (creditoSinCliente)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Para dar crédito elige primero un cliente.',
                  style: TextStyle(color: context.estados.aviso),
                ),
              ),
            if (widget.puedeImprimir)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.print_outlined),
                title: const Text('Imprimir nota al guardar'),
                value: _imprimir,
                onChanged: (v) => setState(() => _imprimir = v),
              )
            else
              const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: creditoSinCliente
                  ? null
                  : () => Navigator.pop(
                      context,
                      _DatosConfirmacion(
                        metodoPago: _metodo,
                        descuento: _descuentoAplicado,
                        anticipo: _metodo == 'CREDITO' ? _anticipo : 0,
                        imprimir: _imprimir,
                      ),
                    ),
              icon: Icon(_imprimir ? Icons.print : Icons.check),
              label: Text(_imprimir ? 'Guardar e imprimir' : 'Guardar pedido'),
            ),
          ],
        ),
      ),
    );
  }

  /// Renglón de la nota: producto | cantidad | precio unitario | importe.
  Widget _filaColumnas(
    String producto,
    String cantidad,
    String precio,
    String importe, {
    TextStyle? estilo,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: DefaultTextStyle.merge(
        style: estilo,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: Text(producto)),
            Expanded(
              flex: 2,
              child: Text(cantidad, textAlign: TextAlign.center),
            ),
            Expanded(flex: 3, child: Text(precio, textAlign: TextAlign.right)),
            Expanded(flex: 3, child: Text(importe, textAlign: TextAlign.right)),
          ],
        ),
      ),
    );
  }

  Widget _filaImporte(String etiqueta, String valor) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(etiqueta)),
        Text(valor),
      ],
    ),
  );
}

class _LineaPunteada extends StatelessWidget {
  const _LineaPunteada();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline.withValues(alpha: 0.5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: LayoutBuilder(
        builder: (context, c) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < c.maxWidth ~/ 8; i++)
              Container(width: 4, height: 1, color: color),
          ],
        ),
      ),
    );
  }
}

/// Borde inferior en zigzag, como papel cortado de la impresora.
class _BordeDentado extends CustomClipper<Path> {
  const _BordeDentado();

  @override
  Path getClip(Size size) {
    const diente = 10.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - diente);
    var x = size.width;
    var abajo = true;
    while (x > 0) {
      x -= diente;
      path.lineTo(
        x.clamp(0, size.width),
        abajo ? size.height : size.height - diente,
      );
      abajo = !abajo;
    }
    path
      ..lineTo(0, size.height - diente)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
