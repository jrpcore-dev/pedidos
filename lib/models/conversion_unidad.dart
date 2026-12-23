class ConversionUnidad {
  final int? id;
  final int productoId;
  final int unidadId;
  final double factor;

  /// Precio de venta de la presentación completa. 0 = factor × precio pieza.
  final double precio;

  // JOIN
  final String? unidadNombre;
  final String? unidadAbreviatura;

  const ConversionUnidad({
    this.id,
    required this.productoId,
    required this.unidadId,
    required this.factor,
    this.precio = 0,
    this.unidadNombre,
    this.unidadAbreviatura,
  });

  factory ConversionUnidad.fromMap(Map<String, dynamic> map) =>
      ConversionUnidad(
        id: map['id'] as int?,
        productoId: map['producto_id'] as int,
        unidadId: map['unidad_id'] as int,
        factor: (map['factor'] as num).toDouble(),
        precio: (map['precio'] as num?)?.toDouble() ?? 0,
        unidadNombre: map['unidad_nombre'] as String?,
        unidadAbreviatura: map['unidad_abreviatura'] as String?,
      );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'producto_id': productoId,
    'unidad_id': unidadId,
    'factor': factor,
    'precio': precio,
  };

  /// Precio de la presentación, usando el de pieza si no tiene uno propio.
  double precioCon(double precioPieza) =>
      precio > 0 ? precio : precioPieza * factor;
}
