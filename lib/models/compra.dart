class Compra {
  final int? id;
  final String folio;
  final int? proveedorId;
  final DateTime fecha;
  final double subtotal;
  final double impuestos;
  final double total;
  final String estado;
  final String? nota;
  final DateTime? creadoEn;

  // JOIN
  final String? proveedorNombre;

  const Compra({
    this.id,
    required this.folio,
    this.proveedorId,
    required this.fecha,
    this.subtotal = 0,
    this.impuestos = 0,
    this.total = 0,
    this.estado = 'COMPLETADA',
    this.nota,
    this.creadoEn,
    this.proveedorNombre,
  });

  factory Compra.fromMap(Map<String, dynamic> map) => Compra(
    id: map['id'] as int?,
    folio: map['folio'] as String,
    proveedorId: map['proveedor_id'] as int?,
    fecha: DateTime.tryParse(map['fecha'] as String) ?? DateTime.now(),
    subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
    impuestos: (map['impuestos'] as num?)?.toDouble() ?? 0,
    total: (map['total'] as num?)?.toDouble() ?? 0,
    estado: map['estado'] as String? ?? 'COMPLETADA',
    nota: map['nota'] as String?,
    creadoEn: map['creado_en'] != null
        ? DateTime.tryParse(map['creado_en'] as String)
        : null,
    proveedorNombre: map['proveedor_nombre'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'folio': folio,
    'proveedor_id': proveedorId,
    'fecha': fecha.toIso8601String(),
    'subtotal': subtotal,
    'impuestos': impuestos,
    'total': total,
    'estado': estado,
    'nota': nota,
  };
}
