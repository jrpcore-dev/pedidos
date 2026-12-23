class Producto {
  final int? id;
  final String codigo;
  final String? codigoBarras;
  final String nombre;
  final String? descripcion;
  final int? categoriaId;
  final int? unidadId;
  final double costoActual;
  final double precioActual;
  final double stockMinimo;
  final bool activo;
  final DateTime? creadoEn;

  // Campos unidos (JOIN)
  final String? categoriaNombre;
  final String? unidadNombre;
  final String? unidadAbreviatura;
  final double? existencia;

  const Producto({
    this.id,
    required this.codigo,
    this.codigoBarras,
    required this.nombre,
    this.descripcion,
    this.categoriaId,
    this.unidadId,
    this.costoActual = 0,
    this.precioActual = 0,
    this.stockMinimo = 0,
    this.activo = true,
    this.creadoEn,
    this.categoriaNombre,
    this.unidadNombre,
    this.unidadAbreviatura,
    this.existencia,
  });

  factory Producto.fromMap(Map<String, dynamic> map) => Producto(
    id: map['id'] as int?,
    codigo: map['codigo'] as String,
    codigoBarras: map['codigo_barras'] as String?,
    nombre: map['nombre'] as String,
    descripcion: map['descripcion'] as String?,
    categoriaId: map['categoria_id'] as int?,
    unidadId: map['unidad_id'] as int?,
    costoActual: (map['costo_actual'] as num?)?.toDouble() ?? 0,
    precioActual: (map['precio_actual'] as num?)?.toDouble() ?? 0,
    stockMinimo: (map['stock_minimo'] as num?)?.toDouble() ?? 0,
    activo: (map['activo'] as int? ?? 1) == 1,
    creadoEn: map['creado_en'] != null
        ? DateTime.tryParse(map['creado_en'] as String)
        : null,
    categoriaNombre: map['categoria_nombre'] as String?,
    unidadNombre: map['unidad_nombre'] as String?,
    unidadAbreviatura: map['unidad_abreviatura'] as String?,
    existencia: (map['existencia'] as num?)?.toDouble(),
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'codigo': codigo,
    'codigo_barras': codigoBarras,
    'nombre': nombre,
    'descripcion': descripcion,
    'categoria_id': categoriaId,
    'unidad_id': unidadId,
    'costo_actual': costoActual,
    'precio_actual': precioActual,
    'stock_minimo': stockMinimo,
    'activo': activo ? 1 : 0,
  };

  double get margen => precioActual > 0
      ? ((precioActual - costoActual) / precioActual) * 100
      : 0;

  bool get stockBajo => (existencia ?? 0) <= stockMinimo;

  String get etiquetaUnidad => unidadAbreviatura ?? 'pz';
}
