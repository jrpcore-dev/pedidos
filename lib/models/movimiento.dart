/// Movimiento de inventario (Kardex).
///
/// Es la única forma de cambiar la existencia de un producto.
/// `cantidad` es positiva para entradas y negativa para salidas.
class Movimiento {
  final int? id;
  final int productoId;
  final String tipo;
  final double cantidad;
  final String? referenciaTipo;
  final int? referenciaId;
  final DateTime fecha;
  final String? nota;

  // JOIN
  final String? productoNombre;
  final String? productoCodigo;
  final String? unidadAbreviatura;

  const Movimiento({
    this.id,
    required this.productoId,
    required this.tipo,
    required this.cantidad,
    this.referenciaTipo,
    this.referenciaId,
    required this.fecha,
    this.nota,
    this.productoNombre,
    this.productoCodigo,
    this.unidadAbreviatura,
  });

  factory Movimiento.fromMap(Map<String, dynamic> map) => Movimiento(
    id: map['id'] as int?,
    productoId: map['producto_id'] as int,
    tipo: map['tipo'] as String,
    cantidad: (map['cantidad'] as num).toDouble(),
    referenciaTipo: map['referencia_tipo'] as String?,
    referenciaId: map['referencia_id'] as int?,
    fecha: DateTime.tryParse(map['fecha'] as String) ?? DateTime.now(),
    nota: map['nota'] as String?,
    productoNombre: map['producto_nombre'] as String?,
    productoCodigo: map['producto_codigo'] as String?,
    unidadAbreviatura: map['unidad_abreviatura'] as String?,
  );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'producto_id': productoId,
    'tipo': tipo,
    'cantidad': cantidad,
    'referencia_tipo': referenciaTipo,
    'referencia_id': referenciaId,
    'fecha': fecha.toIso8601String(),
    'nota': nota,
  };

  bool get esEntrada => cantidad >= 0;

  String get tipoEtiqueta {
    switch (tipo) {
      case 'COMPRA':
        return 'Compra';
      case 'VENTA':
        return 'Venta';
      case 'DEVOLUCION_VENTA':
        return 'Devolución de venta';
      case 'DEVOLUCION_COMPRA':
        return 'Devolución a proveedor';
      case 'AJUSTE':
        return 'Ajuste';
      case 'MERMA':
        return 'Merma';
      default:
        return tipo;
    }
  }
}
