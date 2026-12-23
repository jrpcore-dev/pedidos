import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/escaner_screen.dart';
import '../../models/categoria.dart';
import '../../models/conversion_unidad.dart';
import '../../models/producto.dart';
import '../../models/unidad.dart';

/// Alta y edición de productos.
///
/// La unidad más chica (normalmente la pieza) es la base del inventario. Si el
/// producto llega por caja, bulto, paquete…, se registra cuántas piezas trae:
/// así se vende tanto la pieza suelta como la caja completa, y el inventario
/// siempre se cuenta en piezas.
class ProductoFormScreen extends StatefulWidget {
  final Producto? producto;

  const ProductoFormScreen({super.key, this.producto});

  @override
  State<ProductoFormScreen> createState() => _ProductoFormScreenState();
}

class _ProductoFormScreenState extends State<ProductoFormScreen> {
  static const double _gananciaPorDefecto = 30;

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _codigo;
  late final TextEditingController _nombre;
  late final TextEditingController _descripcion;
  late final TextEditingController _costoPieza;
  late final TextEditingController _ganancia;
  late final TextEditingController _precioPieza;
  final _piezasCaja = TextEditingController();
  final _costoCaja = TextEditingController();
  final _precioCaja = TextEditingController();
  final _existencia = TextEditingController();
  late final TextEditingController _stockMinimo;

  int? _categoriaId;
  int? _unidadId;
  bool _activo = true;
  bool _codigoEscaneado = false;
  bool _precioPiezaManual = false;
  bool _precioCajaManual = false;
  bool _guardando = false;

  /// El producto llega por caja/bulto/paquete (además de venderse por pieza).
  bool _llegaPorCaja = false;
  int? _cajaUnidadId;
  int? _cajaConversionId;

  List<Categoria> _categorias = [];
  List<Unidad> _unidades = [];

  /// Presentaciones adicionales a la caja principal (p. ej. paquete de 6).
  List<ConversionUnidad> _otras = [];
  final List<int> _borradas = [];

  bool get _esEdicion => widget.producto != null;

  @override
  void initState() {
    super.initState();
    final p = widget.producto;
    _codigo = TextEditingController(text: p?.codigo ?? '');
    _nombre = TextEditingController(text: p?.nombre ?? '');
    _descripcion = TextEditingController(text: p?.descripcion ?? '');
    _costoPieza = TextEditingController(
      text: p == null || p.costoActual == 0 ? '' : _num(p.costoActual),
    );
    _precioPieza = TextEditingController(
      text: p == null || p.precioActual == 0 ? '' : _num(p.precioActual),
    );
    final ganancia = p != null && p.costoActual > 0
        ? (p.precioActual / p.costoActual - 1) * 100
        : _gananciaPorDefecto;
    _ganancia = TextEditingController(text: ganancia.toStringAsFixed(0));
    _stockMinimo = TextEditingController(
      text: p == null ? '5' : _num(p.stockMinimo),
    );
    _categoriaId = p?.categoriaId;
    _unidadId = p?.unidadId;
    _activo = p?.activo ?? true;
    _codigoEscaneado = p?.codigoBarras != null && p?.codigoBarras == p?.codigo;
    // Al editar se respetan los precios que ya tiene el producto.
    _precioPiezaManual = p != null;
    _cargarCatalogos();
  }

  Future<void> _cargarCatalogos() async {
    final repo = context.read<AppProvider>().productoRepository;
    final categorias = await repo.obtenerCategorias();
    final unidades = await repo.obtenerUnidades();
    final p = widget.producto;
    final conversiones = p == null
        ? <ConversionUnidad>[]
        : (await repo.obtenerConversiones(p.id!)
            ..sort((a, b) => b.factor.compareTo(a.factor)));
    if (!mounted) return;
    setState(() {
      _categorias = categorias;
      _unidades = unidades;
      // Por defecto todo se registra por pieza.
      _unidadId ??= _buscarUnidad('pieza')?.id ?? unidades.firstOrNull?.id;
      if (conversiones.isNotEmpty) {
        // La presentación más grande es la que "llega": caja, bulto…
        final caja = conversiones.first;
        _llegaPorCaja = true;
        _cajaConversionId = caja.id;
        _cajaUnidadId = caja.unidadId;
        _piezasCaja.text = _num(caja.factor);
        _costoCaja.text = p!.costoActual > 0
            ? _num(p.costoActual * caja.factor)
            : '';
        _precioCaja.text = _num(caja.precioCon(p.precioActual));
        _precioCajaManual = true;
        _otras = conversiones.skip(1).toList();
      } else {
        _cajaUnidadId = _buscarUnidad('caja')?.id;
      }
    });
  }

  Unidad? _buscarUnidad(String nombre) =>
      _unidades.where((u) => u.nombre.toLowerCase() == nombre).firstOrNull;

  @override
  void dispose() {
    for (final c in [
      _codigo,
      _nombre,
      _descripcion,
      _costoPieza,
      _ganancia,
      _precioPieza,
      _piezasCaja,
      _costoCaja,
      _precioCaja,
      _existencia,
      _stockMinimo,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ----------------------------------------------------------------- Cálculos

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  static double _leer(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  /// Redondea hacia arriba a 50 centavos: precios fáciles de cobrar.
  static double _redondear(double v) => (v * 2).ceilToDouble() / 2;

  Unidad? get _unidad => _unidades.where((u) => u.id == _unidadId).firstOrNull;
  Unidad? get _unidadCaja =>
      _unidades.where((u) => u.id == _cajaUnidadId).firstOrNull;

  String get _pieza => (_unidad?.nombre ?? 'Pieza').toLowerCase();
  String get _piezas => _plural(_pieza);
  String get _caja => (_unidadCaja?.nombre ?? 'Caja').toLowerCase();

  static String _plural(String s) => s.endsWith('s')
      ? s
      : (RegExp(r'[aeiou]$').hasMatch(s) ? '${s}s' : '${s}es');

  double get _cuantasTrae => _leer(_piezasCaja);

  double get _costoUnitario {
    if (!_llegaPorCaja) return _leer(_costoPieza);
    final n = _cuantasTrae;
    return n > 0 ? _leer(_costoCaja) / n : 0;
  }

  double get _sugeridoPieza {
    final costo = _costoUnitario;
    if (costo <= 0) return 0;
    return _redondear(costo * (1 + _leer(_ganancia) / 100));
  }

  double get _sugeridoCaja => _leer(_precioPieza) * _cuantasTrae;

  void _recalcular() {
    setState(() {
      if (!_precioPiezaManual) {
        final s = _sugeridoPieza;
        _precioPieza.text = s > 0 ? _num(s) : '';
      }
      if (_llegaPorCaja && !_precioCajaManual) {
        final s = _sugeridoCaja;
        _precioCaja.text = s > 0 ? _num(s) : '';
      }
    });
  }

  // ------------------------------------------------------------------ Guardar

  Future<String> _codigoFinal() async {
    final escrito = _codigo.text.trim();
    if (escrito.isNotEmpty) return escrito;
    final categoria = _categorias
        .where((c) => c.id == _categoriaId)
        .firstOrNull
        ?.nombre;
    return context.read<AppProvider>().productoRepository.siguienteCodigo(
      _prefijo(categoria ?? _nombre.text),
    );
  }

  static String _prefijo(String texto) {
    const acentos = {
      'Á': 'A',
      'É': 'E',
      'Í': 'I',
      'Ó': 'O',
      'Ú': 'U',
      'Ñ': 'N',
      'Ü': 'U',
    };
    final letras = texto
        .toUpperCase()
        .split('')
        .map((c) => acentos[c] ?? c)
        .where((c) => RegExp('[A-Z]').hasMatch(c))
        .join();
    return letras.length >= 3 ? letras.substring(0, 3) : 'PRD';
  }

  /// Un código numérico largo se trata también como código de barras.
  bool _pareceBarras(String codigo) =>
      _codigoEscaneado || RegExp(r'^\d{8,14}$').hasMatch(codigo);

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) {
      mostrarSnack(context, 'Revisa los campos marcados', error: true);
      return;
    }
    setState(() => _guardando = true);
    final app = context.read<AppProvider>();
    final repo = app.productoRepository;
    try {
      final codigo = await _codigoFinal();
      final enUso = await repo.codigoEnUso(
        codigo,
        exceptoId: widget.producto?.id,
      );
      if (enUso != null) {
        if (mounted) {
          mostrarSnack(
            context,
            'El código $codigo ya lo usa "$enUso"',
            error: true,
          );
        }
        return;
      }

      final id = await repo.guardarProducto(
        Producto(
          id: widget.producto?.id,
          codigo: codigo,
          codigoBarras: _pareceBarras(codigo) ? codigo : null,
          nombre: _nombre.text.trim(),
          descripcion: _descripcion.text.trim().isEmpty
              ? null
              : _descripcion.text.trim(),
          categoriaId: _categoriaId,
          unidadId: _unidadId,
          costoActual: double.parse(_costoUnitario.toStringAsFixed(4)),
          precioActual: _leer(_precioPieza),
          stockMinimo: _leer(_stockMinimo),
          activo: _activo,
        ),
      );

      // Presentaciones: la caja principal (si llega así) y las adicionales.
      if (!_llegaPorCaja && _cajaConversionId != null) {
        _borradas.add(_cajaConversionId!);
      }
      for (final borrada in _borradas) {
        await repo.eliminarConversion(borrada);
      }
      if (_llegaPorCaja) {
        await repo.guardarConversion(
          ConversionUnidad(
            id: _cajaConversionId,
            productoId: id,
            unidadId: _cajaUnidadId!,
            factor: _cuantasTrae,
            precio: _leer(_precioCaja),
          ),
        );
      }
      for (final c in _otras) {
        await repo.guardarConversion(
          ConversionUnidad(
            id: c.id,
            productoId: id,
            unidadId: c.unidadId,
            factor: c.factor,
            precio: c.precio,
          ),
        );
      }

      final existencia = _leer(_existencia);
      if (!_esEdicion && existencia > 0) {
        await app.inventarioRepository.registrarAjuste(
          productoId: id,
          cantidad: existencia,
          tipo: 'AJUSTE',
          nota: 'Existencia inicial',
        );
      }

      if (mounted) {
        mostrarSnack(
          context,
          _esEdicion ? 'Producto actualizado' : 'Producto $codigo guardado',
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) mostrarSnack(context, 'No se pudo guardar: $e', error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  // ----------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final precio = _leer(_precioPieza);
    return Scaffold(
      appBar: AppBar(
        title: Text(_esEdicion ? 'Editar producto' : 'Nuevo producto'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _seccion(
              titulo: 'Producto',
              resumen: _nombre.text.isEmpty
                  ? 'Nombre, categoría y código'
                  : _nombre.text,
              icono: Icons.sell_outlined,
              abierta: true,
              hijos: _camposProducto(),
            ),
            _seccion(
              titulo: 'Cómo te llega y a cuánto lo vendes',
              resumen: precio <= 0
                  ? 'Costo y precio de venta'
                  : _llegaPorCaja
                  ? '${Formatters.moneda(precio)} la $_pieza, '
                        '${Formatters.moneda(_leer(_precioCaja))} la $_caja'
                  : '${Formatters.moneda(precio)} la $_pieza',
              icono: Icons.payments_outlined,
              abierta: true,
              hijos: _camposCostoPrecio(),
            ),
            _seccion(
              titulo: 'Inventario',
              resumen: _esEdicion
                  ? 'Avisar cuando queden ${_stockMinimo.text} $_piezas'
                  : 'Existencia inicial y aviso de stock bajo',
              icono: Icons.warehouse_outlined,
              hijos: _camposInventario(),
            ),
            _seccion(
              titulo: 'Más opciones',
              resumen: _otras.isEmpty
                  ? 'Otras presentaciones, unidad y descripción'
                  : '${_otras.length} presentación${_otras.length == 1 ? '' : 'es'} más',
              icono: Icons.tune,
              hijos: _camposMas(),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: _guardando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text('Guardar producto'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _seccion({
    required String titulo,
    required String resumen,
    required IconData icono,
    required List<Widget> hijos,
    bool abierta = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: abierta,
        // Las secciones cerradas conservan sus campos para validar al guardar.
        maintainState: true,
        leading: Icon(icono),
        title: Text(titulo),
        subtitle: Text(resumen, maxLines: 1, overflow: TextOverflow.ellipsis),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        expandedAlignment: Alignment.centerLeft,
        children: [
          for (var i = 0; i < hijos.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            hijos[i],
          ],
        ],
      ),
    );
  }

  List<Widget> _camposProducto() => [
    TextFormField(
      controller: _nombre,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(labelText: 'Nombre del producto'),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? 'Escribe el nombre' : null,
      onChanged: (_) => setState(() {}),
    ),
    DropdownButtonFormField<int?>(
      key: ValueKey('cat${_categorias.length}'),
      initialValue: _categoriaId,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Categoría'),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('Sin categoría')),
        for (final c in _categorias)
          DropdownMenuItem<int?>(
            value: c.id,
            child: Text(c.nombre, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => _categoriaId = v),
    ),
    TextFormField(
      controller: _codigo,
      decoration: InputDecoration(
        labelText: 'Código o código de barras',
        helperText: 'Escanéalo, escríbelo o déjalo vacío y se asigna uno',
        helperMaxLines: 2,
        suffixIcon: EscanerScreen.disponible
            ? IconButton(
                tooltip: 'Escanear con la cámara',
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: _escanear,
              )
            : null,
      ),
      onChanged: (_) => _codigoEscaneado = false,
    ),
  ];

  Future<void> _escanear() async {
    final codigo = await EscanerScreen.escanear(
      context,
      titulo: 'Código del producto',
    );
    if (codigo == null || !mounted) return;
    setState(() {
      _codigo.text = codigo;
      _codigoEscaneado = true;
    });
  }

  List<Widget> _camposCostoPrecio() {
    const teclado = TextInputType.numberWithOptions(decimal: true);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final costo = _costoUnitario;
    final precio = _leer(_precioPieza);
    final n = _cuantasTrae;
    final cajas = _unidades.where((u) => u.id != _unidadId).toList();

    return [
      Text('¿Cómo te llega?', style: textTheme.titleSmall),
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: false, label: Text('Por $_pieza')),
          const ButtonSegment(value: true, label: Text('Por caja, bulto…')),
        ],
        selected: {_llegaPorCaja},
        showSelectedIcon: false,
        onSelectionChanged: (s) {
          _llegaPorCaja = s.first;
          _recalcular();
        },
      ),
      if (_llegaPorCaja) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DropdownButtonFormField<int?>(
                key: ValueKey('caja${cajas.length}'),
                initialValue: _cajaUnidadId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Te llega por'),
                items: [
                  for (final u in cajas)
                    DropdownMenuItem<int?>(value: u.id, child: Text(u.nombre)),
                ],
                validator: (v) => v == null ? 'Elige una' : null,
                onChanged: (v) => setState(() => _cajaUnidadId = v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _piezasCaja,
                keyboardType: teclado,
                decoration: InputDecoration(
                  labelText: '¿Cuántas $_piezas trae?',
                ),
                validator: (_) =>
                    _llegaPorCaja && _cuantasTrae <= 1 ? 'Más de 1' : null,
                onChanged: (_) => _recalcular(),
              ),
            ),
          ],
        ),
        TextFormField(
          controller: _costoCaja,
          keyboardType: teclado,
          decoration: InputDecoration(
            labelText: '¿Cuánto te cuesta la $_caja?',
            prefixText: r'$ ',
            helperText: costo > 0 && n > 0
                ? 'Cada $_pieza te sale en ${Formatters.moneda(costo)}'
                : null,
          ),
          onChanged: (_) => _recalcular(),
        ),
      ] else
        TextFormField(
          controller: _costoPieza,
          keyboardType: teclado,
          decoration: InputDecoration(
            labelText: '¿Cuánto te cuesta la $_pieza?',
            prefixText: r'$ ',
          ),
          onChanged: (_) => _recalcular(),
        ),
      const Divider(height: 8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: TextFormField(
              controller: _ganancia,
              keyboardType: teclado,
              decoration: const InputDecoration(
                labelText: 'Ganancia',
                suffixText: '%',
              ),
              onChanged: (_) => _recalcular(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              controller: _precioPieza,
              keyboardType: teclado,
              decoration: InputDecoration(
                labelText: 'Vendes la $_pieza a',
                prefixText: r'$ ',
                helperText: _precioPiezaManual
                    ? null
                    : 'Sugerido, puedes cambiarlo',
              ),
              validator: (_) =>
                  _leer(_precioPieza) <= 0 ? 'Escribe el precio' : null,
              onChanged: (_) {
                _precioPiezaManual = true;
                _recalcular();
              },
            ),
          ),
        ],
      ),
      if (_precioPiezaManual &&
          _sugeridoPieza > 0 &&
          (_sugeridoPieza - precio).abs() > 0.009)
        Align(
          alignment: Alignment.centerLeft,
          child: ActionChip(
            avatar: const Icon(Icons.auto_fix_high, size: 18),
            label: Text('Usar sugerido ${Formatters.moneda(_sugeridoPieza)}'),
            onPressed: () {
              _precioPiezaManual = false;
              _recalcular();
            },
          ),
        ),
      if (_llegaPorCaja)
        TextFormField(
          controller: _precioCaja,
          keyboardType: teclado,
          decoration: InputDecoration(
            labelText: 'Vendes la $_caja completa a',
            prefixText: r'$ ',
            helperText: _precioCajaManual
                ? (n > 0 && _leer(_precioCaja) > 0
                      ? 'Sale a ${Formatters.moneda(_leer(_precioCaja) / n)} la $_pieza'
                      : null)
                : '${_num(n)} × ${Formatters.moneda(precio)}; puedes darle precio de mayoreo',
            helperMaxLines: 2,
          ),
          onChanged: (_) => setState(() => _precioCajaManual = true),
        ),
      if (costo > 0 && precio > 0)
        Text(
          precio > costo
              ? 'Ganas ${Formatters.moneda(precio - costo)} por $_pieza'
              : 'Ojo: el precio no cubre el costo',
          style: TextStyle(
            color: precio > costo
                ? colorScheme.onSurfaceVariant
                : colorScheme.error,
          ),
        ),
    ];
  }

  List<Widget> _camposInventario() {
    const teclado = TextInputType.numberWithOptions(decimal: true);
    final n = _cuantasTrae;
    final existencia = _leer(_existencia);
    return [
      if (!_esEdicion)
        TextFormField(
          controller: _existencia,
          keyboardType: teclado,
          decoration: InputDecoration(
            labelText: '¿Cuántas $_piezas tienes ahora?',
            suffixText: _piezas,
            helperText: _llegaPorCaja && n > 0 && existencia > 0
                ? 'Equivale a ${Formatters.numero(existencia / n)} $_caja(s)'
                : 'Se registra como existencia inicial',
          ),
          onChanged: (_) => setState(() {}),
        ),
      TextFormField(
        controller: _stockMinimo,
        keyboardType: teclado,
        decoration: InputDecoration(
          labelText: 'Avisarme cuando queden',
          suffixText: _piezas,
        ),
        onChanged: (_) => setState(() {}),
      ),
    ];
  }

  List<Widget> _camposMas() {
    final precio = _leer(_precioPieza);
    return [
      Text(
        'Otras presentaciones: por ejemplo, si además de la caja de 24 '
        'vendes el paquete de 6.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      for (final c in _otras)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.inventory_2_outlined),
          title: Text(
            '${c.unidadNombre ?? 'Presentación'} de '
            '${Formatters.numero(c.factor)} $_piezas',
          ),
          subtitle: Text(Formatters.moneda(c.precioCon(precio))),
          trailing: IconButton(
            tooltip: 'Quitar',
            icon: const Icon(Icons.close),
            onPressed: () => setState(() {
              if (c.id != null) _borradas.add(c.id!);
              _otras.remove(c);
            }),
          ),
        ),
      OutlinedButton.icon(
        onPressed: _agregarPresentacion,
        icon: const Icon(Icons.add),
        label: const Text('Agregar presentación'),
      ),
      DropdownButtonFormField<int?>(
        key: ValueKey('uni${_unidades.length}'),
        initialValue: _unidadId,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Unidad más chica que vendes',
          helperText: 'Casi siempre es la pieza',
        ),
        items: [
          for (final u in _unidades)
            DropdownMenuItem<int?>(value: u.id, child: Text(u.nombre)),
        ],
        onChanged: (v) => setState(() => _unidadId = v),
      ),
      TextFormField(
        controller: _descripcion,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'Descripción'),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Disponible para vender'),
        subtitle: const Text('Si lo apagas no aparece en los pedidos'),
        value: _activo,
        onChanged: (v) => setState(() => _activo = v),
      ),
    ];
  }

  Future<void> _agregarPresentacion() async {
    final disponibles = _unidades
        .where(
          (u) =>
              u.id != _unidadId &&
              !(_llegaPorCaja && u.id == _cajaUnidadId) &&
              !_otras.any((c) => c.unidadId == u.id),
        )
        .toList();
    if (disponibles.isEmpty) {
      mostrarSnack(context, 'Ya agregaste todas las unidades disponibles');
      return;
    }
    final elegido = await showDialog<(Unidad, double, double)>(
      context: context,
      builder: (_) => _DialogoPresentacion(
        disponibles: disponibles,
        piezas: _piezas,
        precioPieza: _leer(_precioPieza),
      ),
    );
    if (elegido == null) return;
    final (unidad, cantidad, precio) = elegido;
    setState(
      () => _otras.add(
        ConversionUnidad(
          productoId: widget.producto?.id ?? 0,
          unidadId: unidad.id!,
          factor: cantidad,
          precio: precio,
          unidadNombre: unidad.nombre,
          unidadAbreviatura: unidad.abreviatura,
        ),
      ),
    );
  }
}

/// Pide la presentación, cuántas piezas trae y su precio.
class _DialogoPresentacion extends StatefulWidget {
  final List<Unidad> disponibles;
  final String piezas;
  final double precioPieza;

  const _DialogoPresentacion({
    required this.disponibles,
    required this.piezas,
    required this.precioPieza,
  });

  @override
  State<_DialogoPresentacion> createState() => _DialogoPresentacionState();
}

class _DialogoPresentacionState extends State<_DialogoPresentacion> {
  final _factor = TextEditingController();
  final _precio = TextEditingController();
  late Unidad _unidad =
      widget.disponibles
          .where((u) => u.nombre.toLowerCase() == 'paquete')
          .firstOrNull ??
      widget.disponibles.first;

  @override
  void dispose() {
    _factor.dispose();
    _precio.dispose();
    super.dispose();
  }

  static double _leer(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  @override
  Widget build(BuildContext context) {
    final cantidad = _leer(_factor);
    final sugerido = cantidad * widget.precioPieza;
    return AlertDialog(
      title: const Text('Nueva presentación'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<Unidad>(
              initialValue: _unidad,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Presentación'),
              items: [
                for (final u in widget.disponibles)
                  DropdownMenuItem(value: u, child: Text(u.nombre)),
              ],
              onChanged: (u) => setState(() => _unidad = u ?? _unidad),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _factor,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: '¿Cuántas ${widget.piezas} trae?',
                hintText: 'Ej. 6',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _precio,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Precio (opcional)',
                prefixText: r'$ ',
                hintText: sugerido > 0 ? sugerido.toStringAsFixed(2) : null,
                helperText: 'Vacío = piezas × precio de la pieza',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: cantidad <= 1
              ? null
              : () =>
                    Navigator.pop(context, (_unidad, cantidad, _leer(_precio))),
          child: const Text('Agregar'),
        ),
      ],
    );
  }
}
