import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// Consultas agregadas para los reportes.
class ReporteRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Map<String, dynamic>>> ventasPorDia(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = await _db;
    return db.rawQuery(
      '''
      SELECT date(v.fecha) AS periodo,
             COUNT(*) AS registros,
             COALESCE(SUM(v.total), 0) AS total
      FROM ventas v
      WHERE date(v.fecha) >= date(?) AND date(v.fecha) <= date(?)
      GROUP BY date(v.fecha)
      ORDER BY periodo ASC
    ''',
      [desde.toIso8601String(), hasta.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> ventasPorCliente(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = await _db;
    return db.rawQuery(
      '''
      SELECT COALESCE(c.nombre, 'Público general') AS nombre,
             COUNT(*) AS registros,
             COALESCE(SUM(v.total), 0) AS total
      FROM ventas v
      LEFT JOIN clientes c ON c.id = v.cliente_id
      WHERE date(v.fecha) >= date(?) AND date(v.fecha) <= date(?)
      GROUP BY COALESCE(c.nombre, 'Público general')
      ORDER BY total DESC
    ''',
      [desde.toIso8601String(), hasta.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> ventasPorProducto(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = await _db;
    return db.rawQuery(
      '''
      SELECT p.nombre,
             SUM(dv.cantidad) AS cantidad,
             COALESCE(SUM(dv.subtotal), 0) AS total,
             COALESCE(SUM(dv.subtotal - (dv.costo_unitario * dv.cantidad)), 0) AS utilidad
      FROM detalle_ventas dv
      JOIN ventas v ON v.id = dv.venta_id
      JOIN productos p ON p.id = dv.producto_id
      WHERE date(v.fecha) >= date(?) AND date(v.fecha) <= date(?)
      GROUP BY p.id
      ORDER BY total DESC
    ''',
      [desde.toIso8601String(), hasta.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> ventasPorMetodo(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = await _db;
    return db.rawQuery(
      '''
      SELECT metodo_pago, COUNT(*) AS registros, COALESCE(SUM(total), 0) AS total
      FROM ventas
      WHERE date(fecha) >= date(?) AND date(fecha) <= date(?)
      GROUP BY metodo_pago
      ORDER BY total DESC
    ''',
      [desde.toIso8601String(), hasta.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> comprasPorDia(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = await _db;
    return db.rawQuery(
      '''
      SELECT date(c.fecha) AS periodo,
             COUNT(*) AS registros,
             COALESCE(SUM(c.total), 0) AS total
      FROM compras c
      WHERE date(c.fecha) >= date(?) AND date(c.fecha) <= date(?)
      GROUP BY date(c.fecha)
      ORDER BY periodo ASC
    ''',
      [desde.toIso8601String(), hasta.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> comprasPorProveedor(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = await _db;
    return db.rawQuery(
      '''
      SELECT COALESCE(pr.nombre, 'Sin proveedor') AS nombre,
             COUNT(*) AS registros,
             COALESCE(SUM(c.total), 0) AS total
      FROM compras c
      LEFT JOIN proveedores pr ON pr.id = c.proveedor_id
      WHERE date(c.fecha) >= date(?) AND date(c.fecha) <= date(?)
      GROUP BY COALESCE(pr.nombre, 'Sin proveedor')
      ORDER BY total DESC
    ''',
      [desde.toIso8601String(), hasta.toIso8601String()],
    );
  }

  Future<List<Map<String, dynamic>>> utilidadPorProducto(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = await _db;
    return db.rawQuery(
      '''
      SELECT p.nombre,
             COALESCE(SUM(dv.subtotal), 0) AS ventas,
             COALESCE(SUM(dv.costo_unitario * dv.cantidad), 0) AS costo,
             COALESCE(SUM(dv.subtotal - (dv.costo_unitario * dv.cantidad)), 0) AS utilidad
      FROM detalle_ventas dv
      JOIN ventas v ON v.id = dv.venta_id
      JOIN productos p ON p.id = dv.producto_id
      WHERE date(v.fecha) >= date(?) AND date(v.fecha) <= date(?)
      GROUP BY p.id
      ORDER BY utilidad DESC
    ''',
      [desde.toIso8601String(), hasta.toIso8601String()],
    );
  }
}
