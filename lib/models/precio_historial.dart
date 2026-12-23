class PrecioHistorial {
  final int? id;
  final int productoId;
  final double precio;
  final DateTime fecha;
  final String? nota;

  const PrecioHistorial({
    this.id,
    required this.productoId,
    required this.precio,
    required this.fecha,
    this.nota,
  });

  factory PrecioHistorial.fromMap(Map<String, dynamic> map) => PrecioHistorial(
    id: map['id'] as int?,
    productoId: map['producto_id'] as int,
    precio: (map['precio'] as num).toDouble(),
    fecha: DateTime.tryParse(map['fecha'] as String) ?? DateTime.now(),
    nota: map['nota'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'producto_id': productoId,
    'precio': precio,
    'fecha': fecha.toIso8601String(),
    'nota': nota,
  };
}
