import 'package:sqflite/sqflite.dart';

import '../../models/cliente.dart';
import '../database/app_database.dart';

class ClienteRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Cliente>> obtenerClientes({bool soloActivos = true}) async {
    final db = await _db;
    final rows = await db.query(
      'clientes',
      where: soloActivos ? 'activo = 1' : null,
      orderBy: 'nombre COLLATE NOCASE ASC',
    );
    return rows.map(Cliente.fromMap).toList();
  }

  Future<int> guardarCliente(Cliente cliente) async {
    final db = await _db;
    if (cliente.id == null) {
      return db.insert('clientes', cliente.toMap());
    }
    await db.update(
      'clientes',
      cliente.toMap(),
      where: 'id = ?',
      whereArgs: [cliente.id],
    );
    return cliente.id!;
  }

  Future<void> eliminarCliente(int id) async {
    final db = await _db;
    await db.delete('clientes', where: 'id = ?', whereArgs: [id]);
  }

  /// Saldo pendiente (crédito) de un cliente.
  Future<double> saldoPendiente(int clienteId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(v.total - COALESCE(pg.pagado, 0)), 0) AS saldo
      FROM ventas v
      LEFT JOIN (
        SELECT venta_id, SUM(monto) AS pagado
        FROM pagos_ventas GROUP BY venta_id
      ) pg ON pg.venta_id = v.id
      WHERE v.cliente_id = ? AND v.estado = 'CREDITO'
    ''',
      [clienteId],
    );
    if (rows.isEmpty) return 0;
    return (rows.first['saldo'] as num).toDouble();
  }
}
