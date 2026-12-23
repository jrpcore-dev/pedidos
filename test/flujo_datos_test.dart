// Prueba de flujo completo contra SQLite real (en memoria): crea la base con
// sus datos iniciales y recorre lo que hace un vendedor en el día.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:app_notas/data/database/app_database.dart';
import 'package:app_notas/data/repositories/cliente_repository.dart';
import 'package:app_notas/data/repositories/compra_repository.dart';
import 'package:app_notas/data/repositories/credito_repository.dart';
import 'package:app_notas/data/repositories/dashboard_repository.dart';
import 'package:app_notas/data/repositories/inventario_repository.dart';
import 'package:app_notas/data/repositories/producto_repository.dart';
import 'package:app_notas/data/repositories/reporte_repository.dart';
import 'package:app_notas/data/repositories/venta_repository.dart';
import 'package:app_notas/models/cliente.dart';
import 'package:app_notas/models/producto.dart';

void main() {
  setUp(() async {
    sqfliteFfiInit();
    await AppDatabase.instance.close();
    await AppDatabase.instance.abrirEnMemoria(databaseFactoryFfi);
  });

  tearDown(() => AppDatabase.instance.close());

  test('la base se crea con los datos de ejemplo', () async {
    final productos = await ProductoRepository().obtenerProductos();
    expect(productos, hasLength(9));
    final bolsa = productos.firstWhere((p) => p.codigo == 'BOL-001');
    expect(bolsa.categoriaNombre, 'Bolsas');
    expect(bolsa.unidadNombre, 'Pieza');
    expect(bolsa.existencia, 850);
    expect(await ClienteRepository().obtenerClientes(), isNotEmpty);
  });

  test('el resumen de Inicio carga sin errores de tipo', () async {
    final repo = DashboardRepository();
    final r = await repo.resumenDelDia();
    expect(r.ventas, 0);
    final alertas = await repo.contarAlertas();
    expect(alertas.keys, containsAll(['stockBajo', 'creditosPendientes']));
  });

  test('levantar un pedido guarda la venta y descuenta inventario', () async {
    final productos = ProductoRepository();
    final ventas = VentaRepository();
    final bolsa = (await productos.obtenerProductos()).firstWhere(
      (p) => p.codigo == 'BOL-001',
    );

    final id = await ventas.crearVenta(
      clienteId: null,
      fecha: DateTime.now(),
      lineas: [
        LineaVenta(
          productoId: bolsa.id!,
          cantidad: 10,
          precioUnitario: 4,
          costoUnitario: 2.8,
        ),
      ],
      descuento: 0,
      impuestos: 0,
      metodoPago: 'EFECTIVO',
    );

    final venta = await ventas.obtenerVenta(id);
    expect(venta!.total, 40);
    expect(await ventas.obtenerDetalle(id), hasLength(1));
    final despues = await productos.obtenerProducto(bolsa.id!);
    expect(despues!.existencia, 840);

    final r = await DashboardRepository().resumenDelDia();
    expect(r.ventas, 40);
    expect(r.numeroVentas, 1);
    expect(r.efectivo, 40);
    expect(
      await ReporteRepository().ventasPorProducto(
        DateTime(2020),
        DateTime(2100),
      ),
      hasLength(1),
    );
  });

  test('pedido a crédito y abono', () async {
    final ventas = VentaRepository();
    final cliente = (await ClienteRepository().obtenerClientes()).firstWhere(
      (c) => c.nombre == 'Abarrotes López',
    );
    final escoba = (await ProductoRepository().obtenerProductos()).firstWhere(
      (p) => p.codigo == 'ESC-001',
    );
    final id = await ventas.crearVenta(
      clienteId: cliente.id,
      fecha: DateTime.now(),
      lineas: [
        LineaVenta(
          productoId: escoba.id!,
          cantidad: 2,
          precioUnitario: 40,
          costoUnitario: 25,
        ),
      ],
      descuento: 0,
      impuestos: 0,
      metodoPago: 'CREDITO',
    );
    expect(await ventas.saldoPendiente(id), 80);
    await ventas.registrarPago(ventaId: id, monto: 30, metodoPago: 'EFECTIVO');
    expect(await ventas.saldoPendiente(id), 50);
    final alertas = await DashboardRepository().contarAlertas();
    expect(alertas['creditosPendientes'], 1);

    final ruta = await DashboardRepository().clientesParaPedido();
    expect(ruta.first.nombre, 'Abarrotes López');
    expect(ruta.first.saldo, 50);
    expect(ruta.first.ultimoPedido, isNotNull);
    expect(await DashboardRepository().porCobrar(), 50);
  });

  test('alta de cliente, producto, compra y ajuste', () async {
    final clientes = ClienteRepository();
    await clientes.guardarCliente(const Cliente(nombre: 'Tienda Nueva'));
    expect(
      (await clientes.obtenerClientes()).map((c) => c.nombre),
      contains('Tienda Nueva'),
    );

    final productos = ProductoRepository();
    final id = await productos.guardarProducto(
      const Producto(
        codigo: 'TST-001',
        nombre: 'Producto de prueba',
        costoActual: 10,
        precioActual: 15,
      ),
    );
    expect((await productos.obtenerProducto(id))!.nombre, 'Producto de prueba');

    await CompraRepository().crearCompra(
      proveedorId: null,
      fecha: DateTime.now(),
      lineas: [LineaCompra(productoId: id, cantidad: 20, costoUnitario: 10)],
      impuestos: 0,
    );
    await InventarioRepository().registrarAjuste(
      productoId: id,
      cantidad: -2,
      tipo: 'MERMA',
    );
    expect((await productos.obtenerProducto(id))!.existencia, 18);
  });

  test('abonos se reparten entre notas y quedan en el historial', () async {
    final ventas = VentaRepository();
    final creditos = CreditoRepository();
    final cliente = (await ClienteRepository().obtenerClientes()).firstWhere(
      (c) => c.nombre == 'Restaurante El Buen Sabor',
    );
    final esponja = (await ProductoRepository().obtenerProductos()).firstWhere(
      (p) => p.codigo == 'ESP-001',
    );
    Future<int> nota(double piezas, {double? anticipo}) => ventas.crearVenta(
      clienteId: cliente.id,
      fecha: DateTime.now(),
      lineas: [
        LineaVenta(
          productoId: esponja.id!,
          cantidad: piezas,
          precioUnitario: 6,
          costoUnitario: 3,
        ),
      ],
      descuento: 0,
      impuestos: 0,
      metodoPago: 'CREDITO',
      pagoInicial: anticipo,
    );

    await nota(10, anticipo: 20); // debe 40
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await nota(5); // debe 30

    var deudores = await creditos.obtenerDeudores();
    expect(deudores.single.saldo, 70);
    expect(deudores.single.notasPendientes, 2);

    final r = await creditos.registrarAbono(
      clienteId: cliente.id!,
      monto: 50,
      metodoPago: 'EFECTIVO',
    );
    expect(r.aplicado, 50);
    expect(r.saldoNuevo, 20);
    expect(r.folios, hasLength(2)); // liquidó la primera y abonó a la segunda

    final notas = await creditos.obtenerNotas(cliente.id!);
    expect(notas.map((n) => n.saldo), [20, 0]);

    // No se cobra de más.
    final r2 = await creditos.registrarAbono(
      clienteId: cliente.id!,
      monto: 100,
      metodoPago: 'TRANSFERENCIA',
    );
    expect(r2.aplicado, 20);
    expect(await creditos.saldoCliente(cliente.id!), 0);
    deudores = await creditos.obtenerDeudores();
    expect(deudores, isEmpty);

    final historial = await creditos.historialAbonos(cliente.id!);
    expect(historial.map((a) => a.monto), [20, 50, 20]);
    expect(historial[1].folios, hasLength(2));
  });

  test('códigos automáticos y presentaciones', () async {
    final productos = ProductoRepository();
    expect(await productos.siguienteCodigo('BOL'), 'BOL-003');
    expect(await productos.siguienteCodigo('NUE'), 'NUE-001');
    expect(await productos.codigoEnUso('7501111110011'), 'Bolsa negra 60x90');
    expect(await productos.codigoEnUso('NO-EXISTE'), isNull);
    expect(await productos.obtenerTodasConversiones(), isEmpty);
  });

  test('una base v1 con datos se actualiza a v2 sin perder nada', () async {
    final dir = await Directory.systemTemp.createTemp('pgprint');
    final ruta = '${dir.path}/v1.db';
    await AppDatabase.instance.close();

    // Base como la tienen hoy los teléfonos: versión 1 con una venta.
    await AppDatabase.instance.abrirEnMemoria(
      databaseFactoryFfi,
      ruta: ruta,
      version: 1,
    );
    final bolsa = (await ProductoRepository().obtenerProductos()).first;
    final db1 = await AppDatabase.instance.database;
    final ventaId = await db1.insert('ventas', {
      'folio': 'V-00001',
      'fecha': DateTime.now().toIso8601String(),
      'total': 8,
    });
    await db1.insert('detalle_ventas', {
      'venta_id': ventaId,
      'producto_id': bolsa.id,
      'cantidad': 2,
      'precio_unitario': 4,
      'subtotal': 8,
    });
    await AppDatabase.instance.close();

    // Al abrir con la versión nueva se migra.
    await AppDatabase.instance.abrirEnMemoria(databaseFactoryFfi, ruta: ruta);
    final detalle = await VentaRepository().obtenerDetalle(ventaId);
    expect(detalle.single.cantidadVendida, 2);
    expect(detalle.single.presentacion, isNull);
    final unidades = await ProductoRepository().obtenerUnidades();
    expect(unidades.map((u) => u.nombre), contains('Bulto'));
    final db2 = await AppDatabase.instance.database;
    final indices = await db2.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
    );
    expect(indices.length, greaterThanOrEqualTo(12));
    await AppDatabase.instance.close();
    // Windows puede tardar en soltar el archivo; la limpieza es opcional.
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Se queda en la carpeta temporal del sistema.
    }
  });
}
