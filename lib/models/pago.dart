class Pago {
  final int? id;
  final int referenciaId; // venta_id o compra_id
  final double monto;
  final String metodoPago;
  final DateTime fecha;
  final String? nota;

  const Pago({
    this.id,
    required this.referenciaId,
    required this.monto,
    required this.metodoPago,
    required this.fecha,
    this.nota,
  });

  factory Pago.fromMap(Map<String, dynamic> map) => Pago(
    id: map['id'] as int?,
    referenciaId: map['referencia_id'] as int,
    monto: (map['monto'] as num).toDouble(),
    metodoPago: map['metodo_pago'] as String? ?? 'EFECTIVO',
    fecha: DateTime.tryParse(map['fecha'] as String) ?? DateTime.now(),
    nota: map['nota'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'referencia_id': referenciaId,
    'monto': monto,
    'metodo_pago': metodoPago,
    'fecha': fecha.toIso8601String(),
    'nota': nota,
  };
}
