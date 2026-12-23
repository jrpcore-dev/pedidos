import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show sqfliteFfiInit, databaseFactoryFfi;

import 'seed_data.dart';

/// Base de datos central de la aplicación (SQLite).
///
/// La tabla `movimientos` es la FUENTE DE VERDAD del inventario.
/// Nunca se modifica la existencia directamente: cada cambio entra
/// como un movimiento (COMPRA, VENTA, DEVOLUCION, AJUSTE, MERMA).
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const _dbName = 'sistema_ventas.db';
  static const _dbVersion = 3;

  Database? _db;
  Future<Database>? _dbFuture;

  /// Abre la base de datos una sola vez.
  ///
  /// Varias pantallas piden la base al mismo tiempo al iniciar la app;
  /// sin esta protección cada llamada abriría una conexión propia sobre el
  /// mismo archivo y la creación concurrente de tablas lanza errores como
  /// "table already exists" (apartados que no cargan).
  Future<Database> get database => _dbFuture ??= _abrir();

  Future<Database> _abrir() async {
    try {
      _initFactoryForDesktop();

      Directory docs = await getApplicationDocumentsDirectory();
      String path = p.join(docs.path, _dbName);

      final db = await openDatabase(
        path,
        version: _dbVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
      _db = db;
      return db;
    } catch (e) {
      // Permite reintentar en la siguiente petición si falló la apertura.
      _dbFuture = null;
      rethrow;
    }
  }

  /// Abre una base en memoria con el mismo esquema y datos iniciales, para
  /// probar los repositorios sin depender del almacenamiento del dispositivo.
  @visibleForTesting
  Future<Database> abrirEnMemoria(
    DatabaseFactory factory, {
    String ruta = inMemoryDatabasePath,
    int version = _dbVersion,
  }) {
    return _dbFuture = factory.openDatabase(
      ruta,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        singleInstance: false,
      ),
    );
  }

  void _initFactoryForDesktop() {
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('PRAGMA foreign_keys = ON');
    await _crearTablas(db);
    await SeedData.crearDatosIniciales(db);
    if (version >= 2) await _migrarV2(db);
    if (version >= 3) await _migrarV3(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) await _migrarV2(db);
    if (oldVersion < 3) await _migrarV3(db);
  }

  /// v2: precio propio por presentación (caja, bulto…), presentación vendida
  /// en cada renglón de la nota, unidad "Bulto" e índices.
  ///
  /// Cada sentencia va en su propio `execute`: en Android SQLite solo ejecuta
  /// la primera sentencia de un texto con varias.
  Future<void> _migrarV2(DatabaseExecutor db) async {
    Future<void> columna(String tabla, String definicion) async {
      final nombre = definicion.split(' ').first;
      final columnas = await db.rawQuery('PRAGMA table_info($tabla)');
      if (columnas.any((c) => c['name'] == nombre)) return;
      await db.execute('ALTER TABLE $tabla ADD COLUMN $definicion');
    }

    await columna('conversiones_unidad', 'precio REAL NOT NULL DEFAULT 0');
    await columna('detalle_ventas', 'presentacion TEXT');
    await columna('detalle_ventas', 'cantidad_presentacion REAL');
    await columna('detalle_ventas', 'precio_presentacion REAL');

    for (final indice in const [
      'idx_productos_categoria ON productos(categoria_id)',
      'idx_productos_barras ON productos(codigo_barras)',
      'idx_productos_codigo ON productos(codigo)',
      'idx_movimientos_producto ON movimientos(producto_id, fecha)',
      'idx_ventas_fecha ON ventas(fecha)',
      'idx_ventas_cliente ON ventas(cliente_id, estado)',
      'idx_detalle_venta ON detalle_ventas(venta_id)',
      'idx_pagos_venta ON pagos_ventas(venta_id)',
      'idx_compras_fecha ON compras(fecha)',
      'idx_precios_producto ON precios_historial(producto_id, fecha)',
      'idx_costos_producto ON costos_historial(producto_id, fecha)',
      'idx_conversiones_producto ON conversiones_unidad(producto_id)',
    ]) {
      await db.execute('CREATE INDEX IF NOT EXISTS $indice');
    }

    final bulto = await db.query(
      'unidades',
      where: 'LOWER(nombre) = ?',
      whereArgs: ['bulto'],
      limit: 1,
    );
    if (bulto.isEmpty) {
      await db.insert('unidades', {'nombre': 'Bulto', 'abreviatura': 'bulto'});
    }
  }

  /// v3: precios especiales por cliente.
  Future<void> _migrarV3(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS precios_cliente (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cliente_id INTEGER NOT NULL,
        producto_id INTEGER NOT NULL,
        precio REAL NOT NULL,
        UNIQUE(cliente_id, producto_id),
        FOREIGN KEY (cliente_id) REFERENCES clientes(id) ON DELETE CASCADE,
        FOREIGN KEY (producto_id) REFERENCES productos(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_precios_cliente_cliente ON precios_cliente(cliente_id)',
    );
  }

  Future<void> _crearTablas(Database db) async {
    await db.execute('''
      CREATE TABLE unidades (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        abreviatura TEXT NOT NULL,
        activo INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE categorias (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL UNIQUE,
        descripcion TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE productos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        codigo TEXT NOT NULL UNIQUE,
        codigo_barras TEXT,
        nombre TEXT NOT NULL,
        descripcion TEXT,
        categoria_id INTEGER,
        unidad_id INTEGER,
        costo_actual REAL NOT NULL DEFAULT 0,
        precio_actual REAL NOT NULL DEFAULT 0,
        stock_minimo REAL NOT NULL DEFAULT 0,
        activo INTEGER NOT NULL DEFAULT 1,
        creado_en TEXT NOT NULL DEFAULT (datetime('now')),
        FOREIGN KEY (categoria_id) REFERENCES categorias(id) ON DELETE SET NULL,
        FOREIGN KEY (unidad_id) REFERENCES unidades(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE conversiones_unidad (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        producto_id INTEGER NOT NULL,
        unidad_id INTEGER NOT NULL,
        factor REAL NOT NULL DEFAULT 1,
        FOREIGN KEY (producto_id) REFERENCES productos(id) ON DELETE CASCADE,
        FOREIGN KEY (unidad_id) REFERENCES unidades(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE precios_historial (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        producto_id INTEGER NOT NULL,
        precio REAL NOT NULL,
        fecha TEXT NOT NULL,
        nota TEXT,
        FOREIGN KEY (producto_id) REFERENCES productos(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE costos_historial (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        producto_id INTEGER NOT NULL,
        costo REAL NOT NULL,
        fecha TEXT NOT NULL,
        proveedor_id INTEGER,
        nota TEXT,
        FOREIGN KEY (producto_id) REFERENCES productos(id) ON DELETE CASCADE,
        FOREIGN KEY (proveedor_id) REFERENCES proveedores(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE clientes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        telefono TEXT,
        direccion TEXT,
        rfc TEXT,
        correo TEXT,
        notas TEXT,
        activo INTEGER NOT NULL DEFAULT 1,
        creado_en TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute('''
      CREATE TABLE proveedores (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre TEXT NOT NULL,
        telefono TEXT,
        direccion TEXT,
        rfc TEXT,
        correo TEXT,
        notas TEXT,
        activo INTEGER NOT NULL DEFAULT 1,
        creado_en TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    await db.execute('''
      CREATE TABLE ventas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        folio TEXT NOT NULL UNIQUE,
        cliente_id INTEGER,
        fecha TEXT NOT NULL,
        subtotal REAL NOT NULL DEFAULT 0,
        descuento REAL NOT NULL DEFAULT 0,
        impuestos REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,
        metodo_pago TEXT NOT NULL DEFAULT 'EFECTIVO',
        estado TEXT NOT NULL DEFAULT 'COMPLETADA',
        nota TEXT,
        creado_en TEXT NOT NULL DEFAULT (datetime('now')),
        FOREIGN KEY (cliente_id) REFERENCES clientes(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE detalle_ventas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        venta_id INTEGER NOT NULL,
        producto_id INTEGER NOT NULL,
        cantidad REAL NOT NULL,
        unidad_id INTEGER,
        precio_unitario REAL NOT NULL,
        costo_unitario REAL NOT NULL DEFAULT 0,
        descuento REAL NOT NULL DEFAULT 0,
        subtotal REAL NOT NULL,
        FOREIGN KEY (venta_id) REFERENCES ventas(id) ON DELETE CASCADE,
        FOREIGN KEY (producto_id) REFERENCES productos(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE pagos_ventas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        venta_id INTEGER NOT NULL,
        monto REAL NOT NULL,
        metodo_pago TEXT NOT NULL,
        fecha TEXT NOT NULL,
        nota TEXT,
        FOREIGN KEY (venta_id) REFERENCES ventas(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE compras (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        folio TEXT NOT NULL UNIQUE,
        proveedor_id INTEGER,
        fecha TEXT NOT NULL,
        subtotal REAL NOT NULL DEFAULT 0,
        impuestos REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,
        estado TEXT NOT NULL DEFAULT 'COMPLETADA',
        nota TEXT,
        creado_en TEXT NOT NULL DEFAULT (datetime('now')),
        FOREIGN KEY (proveedor_id) REFERENCES proveedores(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE detalle_compras (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        compra_id INTEGER NOT NULL,
        producto_id INTEGER NOT NULL,
        cantidad REAL NOT NULL,
        unidad_id INTEGER,
        costo_unitario REAL NOT NULL,
        subtotal REAL NOT NULL,
        FOREIGN KEY (compra_id) REFERENCES compras(id) ON DELETE CASCADE,
        FOREIGN KEY (producto_id) REFERENCES productos(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE pagos_compras (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        compra_id INTEGER NOT NULL,
        monto REAL NOT NULL,
        metodo_pago TEXT NOT NULL,
        fecha TEXT NOT NULL,
        nota TEXT,
        FOREIGN KEY (compra_id) REFERENCES compras(id) ON DELETE CASCADE
      )
    ''');

    // Kardex / movimientos de inventario.
    // tipo: COMPRA, VENTA, DEVOLUCION_VENTA, DEVOLUCION_COMPRA, AJUSTE, MERMA
    // cantidad: positiva = entrada, negativa = salida
    await db.execute('''
      CREATE TABLE movimientos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        producto_id INTEGER NOT NULL,
        tipo TEXT NOT NULL,
        cantidad REAL NOT NULL,
        referencia_tipo TEXT,
        referencia_id INTEGER,
        fecha TEXT NOT NULL,
        nota TEXT,
        FOREIGN KEY (producto_id) REFERENCES productos(id) ON DELETE CASCADE
      )
    ''');

    // Los índices se crean en _migrarV2, una sentencia por llamada.
  }

  Future<void> close() async {
    final db = _db;
    _db = null;
    _dbFuture = null;
    if (db == null) return;
    try {
      await db.close();
    } catch (_) {
      // Ya estaba cerrada; se ignora.
    }
  }
}
