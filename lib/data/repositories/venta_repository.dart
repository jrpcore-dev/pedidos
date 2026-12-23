import 'package:sqflite/sqflite.dart';

import '../../models/detalle_venta.dart';
import '../../models/pago.dart';
import '../../models/venta.dart';
import '../database/app_database.dart';

/// Detalle de producto para insertar en una venta.
class LineaVenta {
  final int productoId;
  final double cantidad;
  final double precioUnitario;
  final double costoUnitario;
  final double descuento;
  final int? unidadId;

  /// Presentación vendida (caja, bulto…), solo para mostrar en la nota.
  final String? presentacion;
  final double? cantidadPresentacion;
  final double? precioPresentacion;

  const LineaVenta({
    required this.productoId,
    required this.cantidad,
    required this.precioUnitario,
    required this.costoUnitario,
    this.descuento = 0,
    this.unidadId,
    this.presentacion,
    this.cantidadPresentacion,
    this.precioPresentacion,
  });

  double get subtotal => (cantidad * precioUnitario) - descuento;
}

class VentaRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  Future<List<Venta>> obtenerVentas({int? clienteId, int limite = 200}) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT v.*, c.nombre AS cliente_nombre
      FROM ventas v
      LEFT JOIN clientes c ON c.id = v.cliente_id
      WHERE (? IS NULL OR v.cliente_id = ?)
      ORDER BY v.fecha DESC, v.id DESC
      LIMIT ?
    ''',
      [clienteId, clienteId, limite],
    );
    return rows.map(Venta.fromMap).toList();
  }

  Future<List<Venta>> obtenerVentasPorFecha(
    DateTime inicio,
    DateTime fin,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT v.*, c.nombre AS cliente_nombre
      FROM ventas v
      LEFT JOIN clientes c ON c.id = v.cliente_id
      WHERE date(v.fecha) >= date(?) AND date(v.fecha) <= date(?)
      ORDER BY v.fecha DESC, v.id DESC
    ''',
      [inicio.toIso8601String(), fin.toIso8601String()],
    );
    return rows.map(Venta.fromMap).toList();
  }

  Future<Venta?> obtenerVenta(int id) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT v.*, c.nombre AS cliente_nombre
      FROM ventas v
      LEFT JOIN clientes c ON c.id = v.cliente_id
      WHERE v.id = ?
    ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return Venta.fromMap(rows.first);
  }

  Future<List<DetalleVenta>> obtenerDetalle(int ventaId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT dv.*,
             p.nombre AS producto_nombre,
             p.codigo AS producto_codigo,
             u.nombre AS unidad_nombre,
             u.abreviatura AS unidad_abreviatura
      FROM detalle_ventas dv
      JOIN productos p ON p.id = dv.producto_id
      LEFT JOIN unidades u ON u.id = dv.unidad_id
      WHERE dv.venta_id = ?
      ORDER BY dv.id ASC
    ''',
      [ventaId],
    );
    return rows.map(DetalleVenta.fromMap).toList();
  }

  /// Crea una venta completa en una transacción:
  /// venta + detalles + pagos + movimientos de inventario (descuento de stock).
  Future<int> crearVenta({
    required int? clienteId,
    required DateTime fecha,
    required List<LineaVenta> lineas,
    required double descuento,
    required double impuestos,
    required String metodoPago,
    String? nota,
    double? pagoInicial,
  }) async {
    final db = await _db;
    return db.transaction((txn) async {
      final totalLineas = lineas.fold(0.0, (acc, l) => acc + l.subtotal);
      final subtotal = totalLineas - descuento;
      final total = subtotal + impuestos;

      final folio = await _siguienteFolio(txn, 'ventas', 'V');

      final ventaId = await txn.insert('ventas', {
        'folio': folio,
        'cliente_id': clienteId,
        'fecha': fecha.toIso8601String(),
        'subtotal': subtotal,
        'descuento': descuento,
        'impuestos': impuestos,
        'total': total,
        'metodo_pago': metodoPago,
        'estado': metodoPago == 'CREDITO' ? 'CREDITO' : 'COMPLETADA',
        'nota': nota,
      });

      for (final linea in lineas) {
        await txn.insert('detalle_ventas', {
          'venta_id': ventaId,
          'producto_id': linea.productoId,
          'cantidad': linea.cantidad,
          'unidad_id': linea.unidadId,
          'precio_unitario': linea.precioUnitario,
          'costo_unitario': linea.costoUnitario,
          'descuento': linea.descuento,
          'subtotal': linea.subtotal,
          'presentacion': linea.presentacion,
          'cantidad_presentacion': linea.cantidadPresentacion,
          'precio_presentacion': linea.precioPresentacion,
        });

        // Descuento de inventario.
        await txn.insert('movimientos', {
          'producto_id': linea.productoId,
          'tipo': 'VENTA',
          'cantidad': -linea.cantidad,
          'referencia_tipo': 'VENTA',
          'referencia_id': ventaId,
          'fecha': fecha.toIso8601String(),
          'nota': 'Venta $folio',
        });
      }

      // Registro de pago inicial (efectivo, tarjeta, etc.).
      if (pagoInicial != null && pagoInicial > 0) {
        await txn.insert('pagos_ventas', {
          'venta_id': ventaId,
          'monto': pagoInicial,
          'metodo_pago': metodoPago == 'CREDITO' ? 'EFECTIVO' : metodoPago,
          'fecha': fecha.toIso8601String(),
          'nota': 'Pago inicial',
        });
      }

      return ventaId;
    });
  }

  /// Registra un pago adicional (para créditos / cuentas por cobrar).
  Future<void> registrarPago({
    required int ventaId,
    required double monto,
    required String metodoPago,
    String? nota,
  }) async {
    final db = await _db;
    await db.insert('pagos_ventas', {
      'venta_id': ventaId,
      'monto': monto,
      'metodo_pago': metodoPago,
      'fecha': DateTime.now().toIso8601String(),
      'nota': nota,
    });
  }

  Future<List<Pago>> obtenerPagosVenta(int ventaId) async {
    final db = await _db;
    final rows = await db.query(
      'pagos_ventas',
      where: 'venta_id = ?',
      whereArgs: [ventaId],
      orderBy: 'fecha ASC, id ASC',
    );
    return rows
        .map((r) => Pago.fromMap({...r, 'referencia_id': r['venta_id']}))
        .toList();
  }

  /// Saldo pendiente de una venta a crédito.
  Future<double> saldoPendiente(int ventaId) async {
    final venta = await obtenerVenta(ventaId);
    if (venta == null) return 0;
    final pagos = await obtenerPagosVenta(ventaId);
    final pagado = pagos.fold(0.0, (acc, p) => acc + p.monto);
    final saldo = venta.total - pagado;
    return saldo > 0 ? saldo : 0;
  }

  /// Registra una devolución de venta: regresa inventario (movimiento positivo).
  Future<void> registrarDevolucion({
    required int ventaId,
    required Map<int, double> cantidades, // productoId -> cantidad devuelta
    String? nota,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final venta = await obtenerVenta(ventaId);
      for (final entry in cantidades.entries) {
        await txn.insert('movimientos', {
          'producto_id': entry.key,
          'tipo': 'DEVOLUCION_VENTA',
          'cantidad': entry.value,
          'referencia_tipo': 'VENTA',
          'referencia_id': ventaId,
          'fecha': DateTime.now().toIso8601String(),
          'nota':
              nota ??
              (venta != null ? 'Devolución de ${venta.folio}' : 'Devolución'),
        });
      }
    });
  }

  Future<void> eliminarVenta(int id) async {
    final db = await _db;
    // Los movimientos se eliminan por referencia para no dejar saldos huérfanos.
    await db.transaction((txn) async {
      await txn.delete(
        'movimientos',
        where: 'referencia_tipo = ? AND referencia_id = ?',
        whereArgs: ['VENTA', id],
      );
      await txn.delete('ventas', where: 'id = ?', whereArgs: [id]);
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
