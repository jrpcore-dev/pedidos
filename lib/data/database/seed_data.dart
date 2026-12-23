import 'package:sqflite/sqflite.dart';

/// Datos iniciales para que la aplicación arranque con un catálogo útil.
class SeedData {
  static Future<void> crearDatosIniciales(Database db) async {
    await _unidades(db);
    await _categorias(db);
    await _proveedores(db);
    await _clientes(db);
    await _productos(db);
  }

  static Future<void> _unidades(Database db) async {
    final unidades = [
      ['Pieza', 'pz'],
      ['Kilogramo', 'kg'],
      ['Gramo', 'g'],
      ['Metro', 'm'],
      ['Litro', 'L'],
      ['Paquete', 'paq'],
      ['Caja', 'caja'],
      ['Rollo', 'rollo'],
      ['Par', 'par'],
      ['Docena', 'doc'],
    ];
    final batch = db.batch();
    for (final u in unidades) {
      batch.insert('unidades', {'nombre': u[0], 'abreviatura': u[1]});
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _categorias(Database db) async {
    final categorias = [
      ['Bolsas', 'Bolsas de plástico y papel'],
      ['Aseo', 'Productos de limpieza'],
      ['Escobas y cepillos', 'Artículos para barrer y lavar'],
      ['Ferretería', 'Herramientas y materiales'],
      ['Despensa', 'Productos comestibles'],
      ['Plásticos', 'Artículos de plástico en general'],
    ];
    final batch = db.batch();
    for (final c in categorias) {
      batch.insert('categorias', {'nombre': c[0], 'descripcion': c[1]});
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _proveedores(Database db) async {
    final proveedores = [
      [
        'Plásticos del Bajío',
        '555-1234',
        'Av. Industrial 150, Querétaro',
        'PBA890101AA1',
        'ventas@plasticosbajio.com',
        'Descuento 5% en pedidos > 5000',
      ],
      [
        'Distribuidora Aseo Total',
        '555-5678',
        'Calle 12 No. 45, CDMX',
        'DAT020202BB2',
        'pedidos@aseototal.mx',
        'Entrega en 48 hrs',
      ],
    ];
    final batch = db.batch();
    for (final p in proveedores) {
      batch.insert('proveedores', {
        'nombre': p[0],
        'telefono': p[1],
        'direccion': p[2],
        'rfc': p[3],
        'correo': p[4],
        'notas': p[5],
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _clientes(Database db) async {
    final clientes = [
      ['Público general', '', '', '', '', ''],
      [
        'Abarrotes López',
        '555-2222',
        'Calle Hidalgo 33',
        'ALO830303CC3',
        '',
        'Crédito aprobado hasta \$5,000',
      ],
      [
        'Restaurante El Buen Sabor',
        '555-9999',
        'Av. Juárez 210',
        '',
        '',
        'Compra los lunes',
      ],
    ];
    final batch = db.batch();
    for (final c in clientes) {
      batch.insert('clientes', {
        'nombre': c[0],
        'telefono': c[1],
        'direccion': c[2],
        'rfc': c[3],
        'correo': c[4],
        'notas': c[5],
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _productos(Database db) async {
    final productos = [
      [
        'BOL-001',
        '7501111110011',
        'Bolsa negra 60x90',
        1,
        1,
        2.80,
        4.00,
        100,
        850,
      ],
      [
        'BOL-002',
        '7501111110028',
        'Bolsa negra 40x60',
        1,
        1,
        1.50,
        2.50,
        100,
        400,
      ],
      [
        'ESC-001',
        '7501111110035',
        'Escoba cerdas duras',
        3,
        1,
        25.00,
        40.00,
        20,
        15,
      ],
      [
        'JAL-001',
        '7501111110042',
        'Jalador de agua',
        3,
        1,
        30.00,
        48.00,
        15,
        10,
      ],
      [
        'ESP-001',
        '7501111110059',
        'Esponja multiusos',
        2,
        1,
        3.00,
        6.00,
        50,
        120,
      ],
      [
        'ROB-001',
        '7501111110066',
        'Rollo de bolsa negra',
        1,
        8,
        45.00,
        68.00,
        10,
        8,
      ],
      [
        'GUA-001',
        '7501111110073',
        'Guantes de látex',
        2,
        9,
        35.00,
        55.00,
        20,
        30,
      ],
      [
        'SER-001',
        '7501111110080',
        'Servilletas de mesa',
        5,
        6,
        22.00,
        35.00,
        15,
        25,
      ],
      [
        'SOG-001',
        '7501111110097',
        'Soga plástica 1/4',
        4,
        2,
        40.00,
        60.00,
        10,
        8.5,
      ],
    ];

    // p[3] y p[4] son la posición (1..n) de la categoría y la unidad en el
    // orden en que se sembraron; se traducen al id real de la tabla.
    final categorias = await db.query('categorias', orderBy: 'id');
    final unidades = await db.query('unidades', orderBy: 'id');
    int? idPorPosicion(List<Map<String, Object?>> filas, int posicion) =>
        posicion >= 1 && posicion <= filas.length
        ? filas[posicion - 1]['id'] as int
        : null;

    final batch = db.batch();
    for (final p in productos) {
      final id = await db.insert('productos', {
        'codigo': p[0],
        'codigo_barras': p[1],
        'nombre': p[2],
        'categoria_id': idPorPosicion(categorias, p[3] as int),
        'unidad_id': idPorPosicion(unidades, p[4] as int),
        'costo_actual': p[5],
        'precio_actual': p[6],
        'stock_minimo': p[7],
      });

      // Historial de precio inicial.
      batch.insert('precios_historial', {
        'producto_id': id,
        'precio': p[6],
        'fecha': '2026-01-01 09:00:00',
        'nota': 'Precio inicial',
      });

      // Historial de costo inicial.
      batch.insert('costos_historial', {
        'producto_id': id,
        'costo': p[5],
        'fecha': '2026-01-01 09:00:00',
        'proveedor_id': 1,
        'nota': 'Costo inicial',
      });

      // Existencia inicial como movimiento AJUSTE.
      batch.insert('movimientos', {
        'producto_id': id,
        'tipo': 'AJUSTE',
        'cantidad': p[8],
        'referencia_tipo': 'INICIAL',
        'referencia_id': null,
        'fecha': '2026-01-01 09:00:00',
        'nota': 'Existencia inicial',
      });
    }
    await batch.commit(noResult: true);
  }
}
