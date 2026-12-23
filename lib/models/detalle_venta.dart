class DetalleVenta {
  final int? id;
  final int ventaId;
  final int productoId;
  final double cantidad;
  final int? unidadId;
  final double precioUnitario;
  final double costoUnitario;
  final double descuento;
  final double subtotal;

  /// Presentación con la que se vendió (caja, bulto…); null = unidad base.
  final String? presentacion;
  final double? cantidadPresentacion;
  final double? precioPresentacion;

  // JOIN
  final String? productoNombre;
  final String? productoCodigo;
  final String? unidadNombre;
  final String? unidadAbreviatura;

  const DetalleVenta({
    this.id,
    required this.ventaId,
    required this.productoId,
    required this.cantidad,
    this.unidadId,
    required this.precioUnitario,
    this.costoUnitario = 0,
    this.descuento = 0,
    required this.subtotal,
    this.presentacion,
    this.cantidadPresentacion,
    this.precioPresentacion,
    this.productoNombre,
    this.productoCodigo,
    this.unidadNombre,
    this.unidadAbreviatura,
  });

  factory DetalleVenta.fromMap(Map<String, dynamic> map) => DetalleVenta(
    id: map['id'] as int?,
    ventaId: map['venta_id'] as int,
    productoId: map['producto_id'] as int,
    cantidad: (map['cantidad'] as num).toDouble(),
    unidadId: map['unidad_id'] as int?,
    precioUnitario: (map['precio_unitario'] as num).toDouble(),
    costoUnitario: (map['costo_unitario'] as num?)?.toDouble() ?? 0,
    descuento: (map['descuento'] as num?)?.toDouble() ?? 0,
    subtotal: (map['subtotal'] as num).toDouble(),
    presentacion: map['presentacion'] as String?,
    cantidadPresentacion: (map['cantidad_presentacion'] as num?)?.toDouble(),
    precioPresentacion: (map['precio_presentacion'] as num?)?.toDouble(),
    productoNombre: map['producto_nombre'] as String?,
    productoCodigo: map['producto_codigo'] as String?,
    unidadNombre: map['unidad_nombre'] as String?,
    unidadAbreviatura: map['unidad_abreviatura'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'venta_id': ventaId,
    'producto_id': productoId,
    'cantidad': cantidad,
    'unidad_id': unidadId,
    'precio_unitario': precioUnitario,
    'costo_unitario': costoUnitario,
    'descuento': descuento,
    'subtotal': subtotal,
  };

  double get utilidad => subtotal - (costoUnitario * cantidad);

  /// Lo que se muestra en la nota: como se vendió (2 cajas a $150), no en
  /// piezas.
  double get cantidadVendida => cantidadPresentacion ?? cantidad;
  double get precioVendido => precioPresentacion ?? precioUnitario;
  String get unidadVendida => presentacion ?? unidadAbreviatura ?? 'pz';
}
