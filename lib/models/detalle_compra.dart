class DetalleCompra {
  final int? id;
  final int compraId;
  final int productoId;
  final double cantidad;
  final int? unidadId;
  final double costoUnitario;
  final double subtotal;

  // JOIN
  final String? productoNombre;
  final String? productoCodigo;
  final String? unidadNombre;
  final String? unidadAbreviatura;

  const DetalleCompra({
    this.id,
    required this.compraId,
    required this.productoId,
    required this.cantidad,
    this.unidadId,
    required this.costoUnitario,
    required this.subtotal,
    this.productoNombre,
    this.productoCodigo,
    this.unidadNombre,
    this.unidadAbreviatura,
  });

  factory DetalleCompra.fromMap(Map<String, dynamic> map) => DetalleCompra(
    id: map['id'] as int?,
    compraId: map['compra_id'] as int,
    productoId: map['producto_id'] as int,
    cantidad: (map['cantidad'] as num).toDouble(),
    unidadId: map['unidad_id'] as int?,
    costoUnitario: (map['costo_unitario'] as num).toDouble(),
    subtotal: (map['subtotal'] as num).toDouble(),
    productoNombre: map['producto_nombre'] as String?,
    productoCodigo: map['producto_codigo'] as String?,
    unidadNombre: map['unidad_nombre'] as String?,
    unidadAbreviatura: map['unidad_abreviatura'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'compra_id': compraId,
    'producto_id': productoId,
    'cantidad': cantidad,
    'unidad_id': unidadId,
    'costo_unitario': costoUnitario,
    'subtotal': subtotal,
  };
}
