import 'package:sqflite/sqflite.dart';

class PrecioCliente {
  final int? id;
  final int clienteId;
  final int productoId;
  final double precio;
  final String? productoNombre;
  final String? productoCodigo;

  const PrecioCliente({
    this.id,
    required this.clienteId,
    required this.productoId,
    required this.precio,
    this.productoNombre,
    this.productoCodigo,
  });

  factory PrecioCliente.fromMap(Map<String, dynamic> map) => PrecioCliente(
        id: map['id'] as int?,
        clienteId: map['cliente_id'] as int,
        productoId: map['producto_id'] as int,
        precio: (map['precio'] as num).toDouble(),
        productoNombre: map['producto_nombre'] as String?,
        productoCodigo: map['producto_codigo'] as String?,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'cliente_id': clienteId,
        'producto_id': productoId,
        'precio': precio,
      };
}
