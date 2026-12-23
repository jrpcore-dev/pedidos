import 'package:sqflite/sqflite.dart';

import '../../models/compra.dart';
import '../../models/detalle_compra.dart';
import '../../models/pago.dart';
import '../database/app_database.dart';

class LineaCompra {
  final int productoId;
  final double cantidad;
  final double costoUnitario;
  final int? unidadId;

  const LineaCompra({
    required this.productoId,
    required this.cantidad,
    required this.costoUnitario,
    this.unidadId,
  });

  double get subtotal => cantidad * costoUnitario;
}

class CompraRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Compra>> obtenerCompras({
    int? proveedorId,
    int limite = 200,
  }) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT c.*, p.nombre AS proveedor_nombre
      FROM compras c
      LEFT JOIN proveedores p ON p.id = c.proveedor_id
      WHERE (? IS NULL OR c.proveedor_id = ?)
      ORDER BY c.fecha DESC, c.id DESC
      LIMIT ?
    ''',
      [proveedorId, proveedorId, limite],
    );
    return rows.map(Compra.fromMap).toList();
  }

  Future<List<Compra>> obtenerComprasPorFecha(
    DateTime inicio,
    DateTime fin,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT c.*, p.nombre AS proveedor_nombre
      FROM compras c
      LEFT JOIN proveedores p ON p.id = c.proveedor_id
      WHERE date(c.fecha) >= date(?) AND date(c.fecha) <= date(?)
      ORDER BY c.fecha DESC, c.id DESC
    ''',
      [inicio.toIso8601String(), fin.toIso8601String()],
    );
    return rows.map(Compra.fromMap).toList();
  }

  Future<Compra?> obtenerCompra(int id) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT c.*, p.nombre AS proveedor_nombre
      FROM compras c
      LEFT JOIN proveedores p ON p.id = c.proveedor_id
      WHERE c.id = ?
    ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return Compra.fromMap(rows.first);
  }

  Future<List<DetalleCompra>> obtenerDetalle(int compraId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT dc.*,
             p.nombre AS producto_nombre,
             p.codigo AS producto_codigo,
             u.nombre AS unidad_nombre,
             u.abreviatura AS unidad_abreviatura
      FROM detalle_compras dc
      JOIN productos p ON p.id = dc.producto_id
      LEFT JOIN unidades u ON u.id = dc.unidad_id
      WHERE dc.compra_id = ?
      ORDER BY dc.id ASC
    ''',
      [compraId],
    );
    return rows.map(DetalleCompra.fromMap).toList();
  }

  /// Crea una compra completa en una transacción:
  /// compra + detalles + aumento de inventario + actualización de costo.
  Future<int> crearCompra({
    required int? proveedorId,
    required DateTime fecha,
    required List<LineaCompra> lineas,
    required double impuestos,
    String? nota,
  }) async {
    final db = await _db;
    return db.transaction((txn) async {
      final subtotal = lineas.fold(0.0, (acc, l) => acc + l.subtotal);
      final total = subtotal + impuestos;
      final folio = await _siguienteFolio(txn, 'compras', 'C');

      final compraId = await txn.insert('compras', {
        'folio': folio,
        'proveedor_id': proveedorId,
        'fecha': fecha.toIso8601String(),
        'subtotal': subtotal,
        'impuestos': impuestos,
        'total': total,
        'estado': 'COMPLETADA',
        'nota': nota,
      });

      for (final linea in lineas) {
        await txn.insert('detalle_compras', {
          'compra_id': compraId,
          'producto_id': linea.productoId,
          'cantidad': linea.cantidad,
          'unidad_id': linea.unidadId,
          'costo_unitario': linea.costoUnitario,
          'subtotal': linea.subtotal,
        });

        // Aumento de inventario.
        await txn.insert('movimientos', {
          'producto_id': linea.productoId,
          'tipo': 'COMPRA',
          'cantidad': linea.cantidad,
          'referencia_tipo': 'COMPRA',
          'referencia_id': compraId,
          'fecha': fecha.toIso8601String(),
          'nota': 'Compra $folio',
        });

        // Actualiza costo e historial.
        await txn.update(
          'productos',
          {'costo_actual': linea.costoUnitario},
          where: 'id = ?',
          whereArgs: [linea.productoId],
        );
        await txn.insert('costos_historial', {
          'producto_id': linea.productoId,
          'costo': linea.costoUnitario,
          'fecha': fecha.toIso8601String(),
          'proveedor_id': proveedorId,
          'nota': 'Compra $folio',
        });
      }

      return compraId;
    });
  }

  Future<List<Pago>> obtenerPagosCompra(int compraId) async {
    final db = await _db;
    final rows = await db.query(
      'pagos_compras',
      where: 'compra_id = ?',
      whereArgs: [compraId],
      orderBy: 'fecha ASC, id ASC',
    );
    return rows
        .map((r) => Pago.fromMap({...r, 'referencia_id': r['compra_id']}))
        .toList();
  }

  /// Registra una devolución a proveedor: descuenta inventario.
  Future<void> registrarDevolucion({
    required int compraId,
    required Map<int, double> cantidades, // productoId -> cantidad devuelta
    String? nota,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final compra = await obtenerCompra(compraId);
      for (final entry in cantidades.entries) {
        await txn.insert('movimientos', {
          'producto_id': entry.key,
          'tipo': 'DEVOLUCION_COMPRA',
          'cantidad': -entry.value,
          'referencia_tipo': 'COMPRA',
          'referencia_id': compraId,
          'fecha': DateTime.now().toIso8601String(),
          'nota':
              nota ??
              (compra != null ? 'Devolución de ${compra.folio}' : 'Devolución'),
        });
      }
    });
  }

  Future<void> eliminarCompra(int id) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(
        'movimientos',
        where: 'referencia_tipo = ? AND referencia_id = ?',
        whereArgs: ['COMPRA', id],
      );
      await txn.delete('compras', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<String> _siguienteFolio(
    DatabaseExecutor txn,
    String tabla,
    String prefijo,
  ) async {
    final rows = await txn.rawQuery('SELECT MAX(id) AS max FROM $tabla');
    final max = rows.first['max'] as int? ?? 0;
    return '$prefijo-${(max + 1).toString().padLeft(5, '0')}';
  }
}
