import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

class ResumenDia {
  final double ventas;
  final double compras;
  final double utilidad;
  final int productosVendidos;
  final int numeroVentas;
  final double efectivo;
  final double tarjeta;
  final double transferencia;
  final double credito;

  const ResumenDia({
    this.ventas = 0,
    this.compras = 0,
    this.utilidad = 0,
    this.productosVendidos = 0,
    this.numeroVentas = 0,
    this.efectivo = 0,
    this.tarjeta = 0,
    this.transferencia = 0,
    this.credito = 0,
  });
}

/// Cliente con lo que el vendedor necesita ver antes de levantarle pedido.
class ClienteRuta {
  final int id;
  final String nombre;
  final String? direccion;
  final DateTime? ultimoPedido;
  final double saldo;

  const ClienteRuta({
    required this.id,
    required this.nombre,
    this.direccion,
    this.ultimoPedido,
    this.saldo = 0,
  });
}

class DashboardRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  /// Clientes activos, primero los atendidos más recientemente, con su saldo
  /// pendiente de créditos.
  Future<List<ClienteRuta>> clientesParaPedido() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT c.id, c.nombre, c.direccion,
             (SELECT MAX(fecha) FROM ventas WHERE cliente_id = c.id) AS ultimo_pedido,
             (SELECT COALESCE(SUM(MAX(v.total - COALESCE(
                        (SELECT SUM(monto) FROM pagos_ventas p WHERE p.venta_id = v.id),
                        0), 0)), 0)
                FROM ventas v
               WHERE v.cliente_id = c.id AND v.estado = 'CREDITO') AS saldo
      FROM clientes c
      WHERE c.activo = 1
      ORDER BY ultimo_pedido IS NULL, ultimo_pedido DESC, c.nombre COLLATE NOCASE
    ''');
    return [
      for (final r in rows)
        ClienteRuta(
          id: r['id'] as int,
          nombre: r['nombre'] as String,
          direccion: r['direccion'] as String?,
          ultimoPedido: r['ultimo_pedido'] == null
              ? null
              : DateTime.tryParse(r['ultimo_pedido'] as String),
          saldo: (r['saldo'] as num).toDouble(),
        ),
    ];
  }

  /// Total pendiente de cobro de todas las ventas a crédito.
  Future<double> porCobrar() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(MAX(v.total - COALESCE(
               (SELECT SUM(monto) FROM pagos_ventas p WHERE p.venta_id = v.id),
               0), 0)), 0) AS saldo
      FROM ventas v
      WHERE v.estado = 'CREDITO'
    ''');
    return (rows.first['saldo'] as num).toDouble();
  }

  /// Resumen del día de hoy.
  Future<ResumenDia> resumenDelDia() async {
    final db = await _db;
    final hoy = DateTime.now();
    final fecha =
        '${hoy.year.toString().padLeft(4, '0')}-'
        '${hoy.month.toString().padLeft(2, '0')}-'
        '${hoy.day.toString().padLeft(2, '0')}';

    final ventasRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total), 0) AS total,
             COUNT(*) AS num_ventas,
             COALESCE(SUM(subtotal), 0) AS subtotal
      FROM ventas
      WHERE date(fecha) = ?
    ''',
      [fecha],
    );

    final utilidadRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(dv.subtotal - (dv.costo_unitario * dv.cantidad)), 0) AS utilidad,
             COALESCE(SUM(dv.cantidad), 0) AS productos
      FROM detalle_ventas dv
      JOIN ventas v ON v.id = dv.venta_id
      WHERE date(v.fecha) = ?
    ''',
      [fecha],
    );

    final comprasRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(total), 0) AS total
      FROM compras
      WHERE date(fecha) = ?
    ''',
      [fecha],
    );

    final porMetodo = await db.rawQuery(
      '''
      SELECT metodo_pago, COALESCE(SUM(total), 0) AS total
      FROM ventas
      WHERE date(fecha) = ?
      GROUP BY metodo_pago
    ''',
      [fecha],
    );

    double efectivo = 0, tarjeta = 0, transferencia = 0, credito = 0;
    for (final row in porMetodo) {
      final total = (row['total'] as num).toDouble();
      switch (row['metodo_pago'] as String) {
        case 'EFECTIVO':
          efectivo = total;
        case 'TARJETA':
          tarjeta = total;
        case 'TRANSFERENCIA':
          transferencia = total;
        case 'CREDITO':
          credito = total;
      }
    }

    return ResumenDia(
      ventas: (ventasRows.first['total'] as num).toDouble(),
      numeroVentas: ventasRows.first['num_ventas'] as int,
      utilidad: (utilidadRows.first['utilidad'] as num).toDouble(),
      productosVendidos: (utilidadRows.first['productos'] as num).toInt(),
      compras: (comprasRows.first['total'] as num).toDouble(),
      efectivo: efectivo,
      tarjeta: tarjeta,
      transferencia: transferencia,
      credito: credito,
    );
  }

  /// Ventas agrupadas por día para los últimos [dias].
  Future<List<Map<String, dynamic>>> ventasPorDia(int dias) async {
    final db = await _db;
    final desde = DateTime.now().subtract(Duration(days: dias - 1));
    final rows = await db.rawQuery(
      '''
      SELECT date(fecha) AS dia, COALESCE(SUM(total), 0) AS total
      FROM ventas
      WHERE date(fecha) >= date(?)
      GROUP BY date(fecha)
      ORDER BY dia ASC
    ''',
      [desde.toIso8601String()],
    );
    return rows;
  }

  /// Número de alertas activas (stock bajo + costo incrementado + crédito pendiente).
  Future<Map<String, int>> contarAlertas() async {
    final db = await _db;
    final stockBajo = await db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM (
        SELECT p.id
        FROM productos p
        LEFT JOIN movimientos m ON m.producto_id = p.id
        WHERE p.activo = 1
        GROUP BY p.id
        HAVING COALESCE(SUM(m.cantidad), 0) <= p.stock_minimo
      )
    ''');

    final creditosPendientes = await db.rawQuery('''
      SELECT COUNT(*) AS total
      FROM (
        SELECT v.id
        FROM ventas v
        LEFT JOIN (
          SELECT venta_id, SUM(monto) AS pagado
          FROM pagos_ventas GROUP BY venta_id
        ) pg ON pg.venta_id = v.id
        WHERE v.estado = 'CREDITO'
          AND v.total > COALESCE(pg.pagado, 0)
      )
    ''');

    return {
      'stockBajo': stockBajo.first['total'] as int,
      'creditosPendientes': creditosPendientes.first['total'] as int,
    };
  }
}
