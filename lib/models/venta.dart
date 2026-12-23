class Venta {
  final int? id;
  final String folio;
  final int? clienteId;
  final DateTime fecha;
  final double subtotal;
  final double descuento;
  final double impuestos;
  final double total;
  final String metodoPago;
  final String estado;
  final String? nota;
  final DateTime? creadoEn;

  // JOIN
  final String? clienteNombre;

  const Venta({
    this.id,
    required this.folio,
    this.clienteId,
    required this.fecha,
    this.subtotal = 0,
    this.descuento = 0,
    this.impuestos = 0,
    this.total = 0,
    this.metodoPago = 'EFECTIVO',
    this.estado = 'COMPLETADA',
    this.nota,
    this.creadoEn,
    this.clienteNombre,
  });

  factory Venta.fromMap(Map<String, dynamic> map) => Venta(
    id: map['id'] as int?,
    folio: map['folio'] as String,
    clienteId: map['cliente_id'] as int?,
    fecha: DateTime.tryParse(map['fecha'] as String) ?? DateTime.now(),
    subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
    descuento: (map['descuento'] as num?)?.toDouble() ?? 0,
    impuestos: (map['impuestos'] as num?)?.toDouble() ?? 0,
    total: (map['total'] as num?)?.toDouble() ?? 0,
    metodoPago: map['metodo_pago'] as String? ?? 'EFECTIVO',
    estado: map['estado'] as String? ?? 'COMPLETADA',
    nota: map['nota'] as String?,
    creadoEn: map['creado_en'] != null
        ? DateTime.tryParse(map['creado_en'] as String)
        : null,
    clienteNombre: map['cliente_nombre'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'folio': folio,
    'cliente_id': clienteId,
    'fecha': fecha.toIso8601String(),
    'subtotal': subtotal,
    'descuento': descuento,
    'impuestos': impuestos,
    'total': total,
    'metodo_pago': metodoPago,
    'estado': estado,
    'nota': nota,
  };
}
