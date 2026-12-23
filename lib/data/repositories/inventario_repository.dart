import 'package:sqflite/sqflite.dart';

import '../../models/movimiento.dart';
import '../../models/producto.dart';
import '../database/app_database.dart';

class InventarioRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  /// Kardex de un producto: todos sus movimientos ordenados por fecha.
  Future<List<Movimiento>> obtenerKardex(int productoId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT m.*, p.nombre AS producto_nombre, p.codigo AS producto_codigo,
             u.abreviatura AS unidad_abreviatura
      FROM movimientos m
      JOIN productos p ON p.id = m.producto_id
      LEFT JOIN unidades u ON u.id = p.unidad_id
      WHERE m.producto_id = ?
      ORDER BY m.fecha ASC, m.id ASC
    ''',
      [productoId],
    );
    return rows.map(Movimiento.fromMap).toList();
  }

  /// Todos los movimientos (opcionalmente filtrados).
  Future<List<Movimiento>> obtenerMovimientos({
    DateTime? desde,
    DateTime? hasta,
    String? tipo,
    int limite = 500,
  }) async {
    final db = await _db;
    final where = <String>[];
    final args = <Object?>[];
    if (desde != null) {
      where.add('date(m.fecha) >= date(?)');
      args.add(desde.toIso8601String());
    }
    if (hasta != null) {
      where.add('date(m.fecha) <= date(?)');
      args.add(hasta.toIso8601String());
    }
    if (tipo != null && tipo.isNotEmpty) {
      where.add('m.tipo = ?');
      args.add(tipo);
    }
    final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    final rows = await db.rawQuery(
      '''
      SELECT m.*, p.nombre AS producto_nombre, p.codigo AS producto_codigo,
             u.abreviatura AS unidad_abreviatura
      FROM movimientos m
      JOIN productos p ON p.id = m.producto_id
      LEFT JOIN unidades u ON u.id = p.unidad_id
      $whereSql
      ORDER BY m.fecha DESC, m.id DESC
      LIMIT ?
    ''',
      [...args, limite],
    );
    return rows.map(Movimiento.fromMap).toList();
  }

  /// Registra un ajuste manual de inventario (positivo o negativo).
  Future<void> registrarAjuste({
    required int productoId,
    required double cantidad,
    required String tipo,
    String? nota,
  }) async {
    final db = await _db;
    await db.insert('movimientos', {
      'producto_id': productoId,
      'tipo': tipo, // AJUSTE o MERMA
      'cantidad': cantidad,
      'referencia_tipo': 'AJUSTE',
      'fecha': DateTime.now().toIso8601String(),
      'nota': nota,
    });
  }

  /// Productos con existencia menor o igual a su stock mínimo.
  Future<List<Producto>> obtenerStockBajo() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.*,
             c.nombre AS categoria_nombre,
             u.nombre AS unidad_nombre,
             u.abreviatura AS unidad_abreviatura,
             COALESCE(SUM(m.cantidad), 0) AS existencia
      FROM productos p
      LEFT JOIN categorias c ON c.id = p.categoria_id
      LEFT JOIN unidades u ON u.id = p.unidad_id
      LEFT JOIN movimientos m ON m.producto_id = p.id
      WHERE p.activo = 1
      GROUP BY p.id
      HAVING COALESCE(SUM(m.cantidad), 0) <= p.stock_minimo
      ORDER BY COALESCE(SUM(m.cantidad), 0) ASC
    ''');
    return rows.map(Producto.fromMap).toList();
  }
}
