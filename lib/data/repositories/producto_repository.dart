import 'package:sqflite/sqflite.dart';

import '../../models/categoria.dart';
import '../../models/conversion_unidad.dart';
import '../../models/costo_historial.dart';
import '../../models/precio_historial.dart';
import '../../models/producto.dart';
import '../../models/unidad.dart';
import '../database/app_database.dart';

class ProductoRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  // ───────────────────────────── PRODUCTOS ─────────────────────────────

  Future<List<Producto>> obtenerProductos({bool soloActivos = true}) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT p.*,
             c.nombre AS categoria_nombre,
             u.nombre AS unidad_nombre,
             u.abreviatura AS unidad_abreviatura,
             COALESCE(SUM(m.cantidad), 0) AS existencia
      FROM productos p
      LEFT JOIN categorias c ON c.id = p.categoria_id
      LEFT JOIN unidades u ON u.id = p.unidad_id
      LEFT JOIN movimientos m ON m.producto_id = p.id
      WHERE (? = 0 OR p.activo = 1)
      GROUP BY p.id
      ORDER BY p.nombre COLLATE NOCASE ASC
    ''',
      [soloActivos ? 1 : 0],
    );
    return rows.map(Producto.fromMap).toList();
  }

  Future<Producto?> obtenerProducto(int id) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT p.*,
             c.nombre AS categoria_nombre,
             u.nombre AS unidad_nombre,
             u.abreviatura AS unidad_abreviatura,
             COALESCE(SUM(m.cantidad), 0) AS existencia
      FROM productos p
      LEFT JOIN categorias c ON c.id = p.categoria_id
      LEFT JOIN unidades u ON u.id = p.unidad_id
      LEFT JOIN movimientos m ON m.producto_id = p.id
      WHERE p.id = ?
      GROUP BY p.id
    ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return Producto.fromMap(rows.first);
  }

  Future<Producto?> obtenerPorCodigoBarras(String codigoBarras) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT p.*,
             c.nombre AS categoria_nombre,
             u.nombre AS unidad_nombre,
             u.abreviatura AS unidad_abreviatura,
             COALESCE(SUM(m.cantidad), 0) AS existencia
      FROM productos p
      LEFT JOIN categorias c ON c.id = p.categoria_id
      LEFT JOIN unidades u ON u.id = p.unidad_id
      LEFT JOIN movimientos m ON m.producto_id = p.id
      WHERE p.codigo_barras = ?
      GROUP BY p.id
      LIMIT 1
    ''',
      [codigoBarras],
    );
    if (rows.isEmpty) return null;
    return Producto.fromMap(rows.first);
  }

  /// Guarda un producto. Si cambia el precio o el costo registra el historial.
  Future<int> guardarProducto(Producto producto) async {
    final db = await _db;
    final transaccion = await db.transaction((txn) async {
      int id;
      if (producto.id == null) {
        id = await txn.insert('productos', producto.toMap());
      } else {
        await txn.update(
          'productos',
          producto.toMap(),
          where: 'id = ?',
          whereArgs: [producto.id],
        );
        id = producto.id!;
      }

      // Historial de costo.
      if (producto.id == null || producto.costoActual > 0) {
        final ultimoCosto = await _ultimoCosto(txn, id);
        if (ultimoCosto == null ||
            (ultimoCosto - producto.costoActual).abs() > 0.001) {
          await txn.insert('costos_historial', {
            'producto_id': id,
            'costo': producto.costoActual,
            'fecha': DateTime.now().toIso8601String(),
            'nota': 'Actualización manual',
          });
        }
      }

      // Historial de precio.
      if (producto.id == null || producto.precioActual > 0) {
        final ultimoPrecio = await _ultimoPrecio(txn, id);
        if (ultimoPrecio == null ||
            (ultimoPrecio - producto.precioActual).abs() > 0.001) {
          await txn.insert('precios_historial', {
            'producto_id': id,
            'precio': producto.precioActual,
            'fecha': DateTime.now().toIso8601String(),
            'nota': 'Actualización manual',
          });
        }
      }
      return id;
    });
    return transaccion;
  }

  /// Siguiente código libre con el prefijo dado, p. ej. "BOL-010".
  Future<String> siguienteCodigo(String prefijo) async {
    final db = await _db;
    final rows = await db.query(
      'productos',
      columns: ['codigo'],
      where: 'codigo LIKE ?',
      whereArgs: ['$prefijo-%'],
    );
    var mayor = 0;
    for (final r in rows) {
      final n = int.tryParse(
        (r['codigo'] as String).substring(prefijo.length + 1),
      );
      if (n != null && n > mayor) mayor = n;
    }
    return '$prefijo-${(mayor + 1).toString().padLeft(3, '0')}';
  }

  /// Producto (otro distinto de [exceptoId]) que ya usa ese código.
  Future<String?> codigoEnUso(String codigo, {int? exceptoId}) async {
    final db = await _db;
    final rows = await db.query(
      'productos',
      columns: ['nombre'],
      where: '(codigo = ? OR codigo_barras = ?) AND id != ?',
      whereArgs: [codigo, codigo, exceptoId ?? -1],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['nombre'] as String;
  }

  Future<void> eliminarProducto(int id) async {
    final db = await _db;
    await db.delete('productos', where: 'id = ?', whereArgs: [id]);
  }

  Future<double?> _ultimoCosto(DatabaseExecutor txn, int productoId) async {
    final rows = await txn.query(
      'costos_historial',
      columns: ['costo'],
      where: 'producto_id = ?',
      whereArgs: [productoId],
      orderBy: 'fecha DESC, id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (rows.first['costo'] as num).toDouble();
  }

  Future<double?> _ultimoPrecio(DatabaseExecutor txn, int productoId) async {
    final rows = await txn.query(
      'precios_historial',
      columns: ['precio'],
      where: 'producto_id = ?',
      whereArgs: [productoId],
      orderBy: 'fecha DESC, id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (rows.first['precio'] as num).toDouble();
  }

  // ───────────────────────────── HISTORIAL ─────────────────────────────

  Future<List<PrecioHistorial>> obtenerHistorialPrecios(int productoId) async {
    final db = await _db;
    final rows = await db.query(
      'precios_historial',
      where: 'producto_id = ?',
      whereArgs: [productoId],
      orderBy: 'fecha ASC, id ASC',
    );
    return rows.map(PrecioHistorial.fromMap).toList();
  }

  Future<List<CostoHistorial>> obtenerHistorialCostos(int productoId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT ch.*, pr.nombre AS proveedor_nombre
      FROM costos_historial ch
      LEFT JOIN proveedores pr ON pr.id = ch.proveedor_id
      WHERE ch.producto_id = ?
      ORDER BY ch.fecha ASC, ch.id ASC
    ''',
      [productoId],
    );
    return rows.map(CostoHistorial.fromMap).toList();
  }

  // ───────────────────────────── CATEGORÍAS ─────────────────────────────

  Future<List<Categoria>> obtenerCategorias() async {
    final db = await _db;
    final rows = await db.query(
      'categorias',
      orderBy: 'nombre COLLATE NOCASE ASC',
    );
    return rows.map(Categoria.fromMap).toList();
  }

  Future<int> guardarCategoria(Categoria categoria) async {
    final db = await _db;
    if (categoria.id == null) {
      return db.insert('categorias', categoria.toMap());
    }
    await db.update(
      'categorias',
      categoria.toMap(),
      where: 'id = ?',
      whereArgs: [categoria.id],
    );
    return categoria.id!;
  }

  Future<void> eliminarCategoria(int id) async {
    final db = await _db;
    await db.delete('categorias', where: 'id = ?', whereArgs: [id]);
  }

  // ───────────────────────────── UNIDADES ─────────────────────────────

  Future<List<Unidad>> obtenerUnidades() async {
    final db = await _db;
    final rows = await db.query(
      'unidades',
      where: 'activo = 1',
      orderBy: 'nombre COLLATE NOCASE ASC',
    );
    return rows.map(Unidad.fromMap).toList();
  }

  Future<int> guardarUnidad(Unidad unidad) async {
    final db = await _db;
    if (unidad.id == null) {
      return db.insert('unidades', unidad.toMap());
    }
    await db.update(
      'unidades',
      unidad.toMap(),
      where: 'id = ?',
      whereArgs: [unidad.id],
    );
    return unidad.id!;
  }

  // ─────────────────────── CONVERSIONES DE UNIDAD ───────────────────────

  Future<List<ConversionUnidad>> obtenerConversiones(int productoId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT cu.*, u.nombre AS unidad_nombre, u.abreviatura AS unidad_abreviatura
      FROM conversiones_unidad cu
      JOIN unidades u ON u.id = cu.unidad_id
      WHERE cu.producto_id = ?
      ORDER BY u.nombre COLLATE NOCASE ASC
    ''',
      [productoId],
    );
    return rows.map(ConversionUnidad.fromMap).toList();
  }

  /// Presentaciones de todos los productos, agrupadas por producto.
  Future<Map<int, List<ConversionUnidad>>> obtenerTodasConversiones() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT cu.*, u.nombre AS unidad_nombre, u.abreviatura AS unidad_abreviatura
      FROM conversiones_unidad cu
      JOIN unidades u ON u.id = cu.unidad_id
      ORDER BY cu.factor ASC
    ''');
    final mapa = <int, List<ConversionUnidad>>{};
    for (final c in rows.map(ConversionUnidad.fromMap)) {
      mapa.putIfAbsent(c.productoId, () => []).add(c);
    }
    return mapa;
  }

  Future<int> guardarConversion(ConversionUnidad conversion) async {
    final db = await _db;
    if (conversion.id == null) {
      return db.insert('conversiones_unidad', conversion.toMap());
    }
    await db.update(
      'conversiones_unidad',
      conversion.toMap(),
      where: 'id = ?',
      whereArgs: [conversion.id],
    );
    return conversion.id!;
  }

  Future<void> eliminarConversion(int id) async {
    final db = await _db;
    await db.delete('conversiones_unidad', where: 'id = ?', whereArgs: [id]);
  }

  /// Convierte una cantidad en otra unidad a la unidad base del producto.
  Future<double> convertirACantidadBase(
    int productoId,
    int unidadId,
    double cantidad,
  ) async {
    final db = await _db;
    final producto = await obtenerProducto(productoId);
    if (producto == null) return cantidad;
    if (producto.unidadId == unidadId) return cantidad;

    final rows = await db.query(
      'conversiones_unidad',
      where: 'producto_id = ? AND unidad_id = ?',
      whereArgs: [productoId, unidadId],
      limit: 1,
    );
    if (rows.isEmpty) return cantidad;
    final factor = (rows.first['factor'] as num).toDouble();
    return cantidad * factor;
  }
}
