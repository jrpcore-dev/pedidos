class CostoHistorial {
  final int? id;
  final int productoId;
  final double costo;
  final DateTime fecha;
  final int? proveedorId;
  final String? nota;

  // JOIN
  final String? proveedorNombre;

  const CostoHistorial({
    this.id,
    required this.productoId,
    required this.costo,
    required this.fecha,
    this.proveedorId,
    this.nota,
    this.proveedorNombre,
  });

  factory CostoHistorial.fromMap(Map<String, dynamic> map) => CostoHistorial(
    id: map['id'] as int?,
    productoId: map['producto_id'] as int,
    costo: (map['costo'] as num).toDouble(),
    fecha: DateTime.tryParse(map['fecha'] as String) ?? DateTime.now(),
    proveedorId: map['proveedor_id'] as int?,
    nota: map['nota'] as String?,
    proveedorNombre: map['proveedor_nombre'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'producto_id': productoId,
    'costo': costo,
    'fecha': fecha.toIso8601String(),
    'proveedor_id': proveedorId,
    'nota': nota,
  };
}
