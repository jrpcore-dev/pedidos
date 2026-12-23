import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

/// Cliente que tiene notas a crédito sin liquidar.
class Deudor {
  final int clienteId;
  final String nombre;
  final String? telefono;
  final String? direccion;
  final double saldo;
  final int notasPendientes;
  final DateTime? ultimoAbono;

  const Deudor({
    required this.clienteId,
    required this.nombre,
    this.telefono,
    this.direccion,
    required this.saldo,
    required this.notasPendientes,
    this.ultimoAbono,
  });
}

/// Nota de venta a crédito con lo pagado y lo que falta.
class NotaCredito {
  final int ventaId;
  final String folio;
  final DateTime fecha;
  final double total;
  final double pagado;

  const NotaCredito({
    required this.ventaId,
    required this.folio,
    required this.fecha,
    required this.total,
    required this.pagado,
  });

  double get saldo => (total - pagado) > 0.005 ? total - pagado : 0;
}

/// Un abono del cliente. Si cubrió varias notas, aquí se agrupa en uno.
class Abono {
  final DateTime fecha;
  final double monto;
  final String metodoPago;
  final List<String> folios;
  final String? nota;

  const Abono({
    required this.fecha,
    required this.monto,
    required this.metodoPago,
    required this.folios,
    this.nota,
  });
}

/// Resultado de registrar un abono.
class ResultadoAbono {
  final double aplicado;
  final double saldoAnterior;
  final double saldoNuevo;
  final List<String> folios;

  const ResultadoAbono({
    required this.aplicado,
    required this.saldoAnterior,
    required this.saldoNuevo,
    required this.folios,
  });
}

/// Cuentas por cobrar: clientes que pagan en abonos.
class CreditoRepository {
  Future<Database> get _db => AppDatabase.instance.database;

  static const _pagado =
      '(SELECT COALESCE(SUM(monto), 0) FROM pagos_ventas p WHERE p.venta_id = v.id)';

  Future<List<Deudor>> obtenerDeudores() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT c.id, c.nombre, c.telefono, c.direccion,
             SUM(v.total - $_pagado) AS saldo,
             COUNT(v.id) AS notas,
             (SELECT MAX(p.fecha) FROM pagos_ventas p
                JOIN ventas v2 ON v2.id = p.venta_id
               WHERE v2.cliente_id = c.id) AS ultimo_abono
      FROM clientes c
      JOIN ventas v ON v.cliente_id = c.id
      WHERE v.estado = 'CREDITO' AND v.total - $_pagado > 0.005
      GROUP BY c.id
      ORDER BY saldo DESC
    ''');
    return [
      for (final r in rows)
        Deudor(
          clienteId: r['id'] as int,
          nombre: r['nombre'] as String,
          telefono: r['telefono'] as String?,
          direccion: r['direccion'] as String?,
          saldo: (r['saldo'] as num).toDouble(),
          notasPendientes: r['notas'] as int,
          ultimoAbono: r['ultimo_abono'] == null
              ? null
              : DateTime.tryParse(r['ultimo_abono'] as String),
        ),
    ];
  }

  /// Todas las notas a crédito del cliente (pendientes primero).
  Future<List<NotaCredito>> obtenerNotas(int clienteId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT v.id, v.folio, v.fecha, v.total, $_pagado AS pagado
      FROM ventas v
      WHERE v.cliente_id = ? AND v.estado = 'CREDITO'
      ORDER BY (v.total - $_pagado) <= 0.005, v.fecha ASC
    ''',
      [clienteId],
    );
    return [
      for (final r in rows)
        NotaCredito(
          ventaId: r['id'] as int,
          folio: r['folio'] as String,
          fecha: DateTime.parse(r['fecha'] as String),
          total: (r['total'] as num).toDouble(),
          pagado: (r['pagado'] as num).toDouble(),
        ),
    ];
  }

  Future<double> saldoCliente(int clienteId) async {
    final notas = await obtenerNotas(clienteId);
    return notas.fold<double>(0, (acc, n) => acc + n.saldo);
  }

  /// Historial de abonos del cliente, del más reciente al más antiguo.
  Future<List<Abono>> historialAbonos(int clienteId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT p.fecha, p.monto, p.metodo_pago, p.nota, v.folio
      FROM pagos_ventas p
      JOIN ventas v ON v.id = p.venta_id
      WHERE v.cliente_id = ? AND v.estado = 'CREDITO'
      ORDER BY p.fecha DESC, v.fecha ASC
    ''',
      [clienteId],
    );

    // Un abono repartido entre varias notas comparte la misma fecha exacta.
    final abonos = <Abono>[];
    String? fechaActual;
    for (final r in rows) {
      final fecha = r['fecha'] as String;
      final monto = (r['monto'] as num).toDouble();
      final folio = r['folio'] as String;
      if (fecha == fechaActual && abonos.isNotEmpty) {
        final a = abonos.removeLast();
        abonos.add(
          Abono(
            fecha: a.fecha,
            monto: a.monto + monto,
            metodoPago: a.metodoPago,
            folios: [...a.folios, folio],
            nota: a.nota,
          ),
        );
      } else {
        abonos.add(
          Abono(
            fecha: DateTime.parse(fecha),
            monto: monto,
            metodoPago: r['metodo_pago'] as String,
            folios: [folio],
            nota: r['nota'] as String?,
          ),
        );
      }
      fechaActual = fecha;
    }
    return abonos;
  }

  /// Registra un abono y lo reparte entre las notas pendientes, de la más
  /// antigua a la más reciente. Nunca aplica más de lo que se debe.
  Future<ResultadoAbono> registrarAbono({
    required int clienteId,
    required double monto,
    required String metodoPago,
    String? nota,
  }) async {
    final notas = (await obtenerNotas(clienteId)).where((n) => n.saldo > 0);
    final saldoAnterior = notas.fold<double>(0, (acc, n) => acc + n.saldo);
    final fecha = DateTime.now().toIso8601String();
    final folios = <String>[];
    var restante = monto > saldoAnterior ? saldoAnterior : monto;
    final aplicado = restante;

    final db = await _db;
    await db.transaction((txn) async {
      for (final n in notas) {
        if (restante <= 0.005) break;
        final pago = restante > n.saldo ? n.saldo : restante;
        await txn.insert('pagos_ventas', {
          'venta_id': n.ventaId,
          'monto': double.parse(pago.toStringAsFixed(2)),
          'metodo_pago': metodoPago,
          'fecha': fecha,
          'nota': nota ?? 'Abono',
        });
        folios.add(n.folio);
        restante -= pago;
      }
    });

    return ResultadoAbono(
      aplicado: aplicado,
      saldoAnterior: saldoAnterior,
      saldoNuevo: saldoAnterior - aplicado,
      folios: folios,
    );
  }
}
