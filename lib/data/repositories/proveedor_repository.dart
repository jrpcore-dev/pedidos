import 'package:sqflite/sqflite.dart';

import '../../models/proveedor.dart';
import '../database/app_database.dart';

class ProveedorRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Proveedor>> obtenerProveedores({bool soloActivos = true}) async {
    final db = await _db;
    final rows = await db.query(
      'proveedores',
      where: soloActivos ? 'activo = 1' : null,
      orderBy: 'nombre COLLATE NOCASE ASC',
    );
    return rows.map(Proveedor.fromMap).toList();
  }

  Future<int> guardarProveedor(Proveedor proveedor) async {
    final db = await _db;
    if (proveedor.id == null) {
      return db.insert('proveedores', proveedor.toMap());
    }
    await db.update(
      'proveedores',
      proveedor.toMap(),
      where: 'id = ?',
      whereArgs: [proveedor.id],
    );
    return proveedor.id!;
  }

  Future<void> eliminarProveedor(int id) async {
    final db = await _db;
    await db.delete('proveedores', where: 'id = ?', whereArgs: [id]);
  }
}
