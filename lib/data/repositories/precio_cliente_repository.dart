import '../../models/precio_cliente.dart';
import '../database/app_database.dart';
import 'package:sqflite/sqflite.dart';

class PrecioClienteRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<PrecioCliente>> obtenerPorCliente(int clienteId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT pc.*, p.nombre AS producto_nombre, p.codigo AS producto_codigo
      FROM precios_cliente pc
      JOIN productos p ON p.id = pc.producto_id
      WHERE pc.cliente_id = ?
      ORDER BY p.nombre COLLATE NOCASE ASC
    ''', [clienteId]);
    return rows.map(PrecioCliente.fromMap).toList();
  }

  /// Mapa productoId -> precio especial para un cliente.
  Future<Map<int, double>> mapaPorCliente(int? clienteId) async {
    if (clienteId == null) return {};
    final db = await _db;
    final rows = await db.query(
      'precios_cliente',
      columns: ['producto_id', 'precio'],
      where: 'cliente_id = ?',
      whereArgs: [clienteId],
    );
    return {
      for (final r in rows) r['producto_id'] as int: (r['precio'] as num).toDouble(),
    };
  }

  Future<void> guardar({
    required int clienteId,
    required int productoId,
    required double precio,
  }) async {
    final db = await _db;
    await db.insert(
      'precios_cliente',
      {'cliente_id': clienteId, 'producto_id': productoId, 'precio': precio},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> eliminar(int id) async {
    final db = await _db;
    await db.delete('precios_cliente', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> eliminarPorProducto({
    required int clienteId,
    required int productoId,
  }) async {
    final db = await _db;
    await db.delete(
      'precios_cliente',
      where: 'cliente_id = ? AND producto_id = ?',
      whereArgs: [clienteId, productoId],
    );
  }
}
