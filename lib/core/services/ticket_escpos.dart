import 'dart:typed_data';

enum Alineacion { izquierda, centro, derecha }

/// Generador mínimo de comandos ESC/POS para impresoras térmicas de
/// 58 mm (32 columnas) y 80 mm (48 columnas).
///
/// El texto se convierte a ASCII (sin acentos) porque la mayoría de
/// impresoras económicas no comparten la misma página de códigos.
class TicketEscPos {
  final int columnas;
  final BytesBuilder _bytes = BytesBuilder();

  TicketEscPos({required int anchoPapel})
    : columnas = anchoPapel >= 80 ? 48 : 32 {
    _bytes.add([0x1B, 0x40]); // ESC @ : reinicia la impresora
  }

  Uint8List get bytes => _bytes.toBytes();

  void alinear(Alineacion a) {
    _bytes.add([0x1B, 0x61, a.index]); // ESC a n
  }

  void negrita(bool activa) {
    _bytes.add([0x1B, 0x45, activa ? 1 : 0]); // ESC E n
  }

  /// Doble alto y/o doble ancho (GS ! n).
  void tamano({bool dobleAlto = false, bool dobleAncho = false}) {
    _bytes.add([0x1D, 0x21, (dobleAncho ? 0x10 : 0) | (dobleAlto ? 0x01 : 0)]);
  }

  void texto(String s) {
    _bytes.add(_ascii(s).codeUnits);
    _bytes.addByte(0x0A);
  }

  /// Texto largo partido en renglones del ancho del papel.
  void parrafo(String s, {int sangria = 0}) {
    final ancho = columnas - sangria;
    var resto = _ascii(s).trim();
    while (resto.isNotEmpty) {
      var corte = resto.length <= ancho
          ? resto.length
          : resto.lastIndexOf(' ', ancho);
      if (corte <= 0) corte = resto.length < ancho ? resto.length : ancho;
      texto('${' ' * sangria}${resto.substring(0, corte).trimRight()}');
      resto = resto.substring(corte).trimLeft();
    }
  }

  void separador([String caracter = '-']) => texto(caracter * columnas);

  /// Etiqueta a la izquierda y valor alineado a la derecha.
  void fila(String izquierda, String derecha) {
    final der = _ascii(derecha);
    var izq = _ascii(izquierda);
    final espacio = columnas - der.length - 1;
    if (izq.length > espacio) izq = izq.substring(0, espacio < 0 ? 0 : espacio);
    texto('$izq${' ' * (columnas - izq.length - der.length)}$der');
  }

  /// Anchos de Producto | Cant. | P. unit. | Importe (con un espacio entre
  /// columnas suman exactamente el ancho del papel).
  List<int> get _anchosTabla =>
      columnas >= 48 ? const [20, 6, 9, 10] : const [10, 4, 7, 8];

  void encabezadoTabla() {
    texto(_celdas('Producto', ['Cant', 'P.Unit', 'Importe']));
    separador();
  }

  /// Renglón de la tabla. El nombre largo continúa en las líneas siguientes.
  void renglonTabla(
    String producto,
    String cantidad,
    String precio,
    String importe,
  ) {
    final a = _anchosTabla;
    final lineas = _partir(_ascii(producto), a[0]);
    final numeros = [cantidad, precio, importe];
    final caben = [
      for (var i = 0; i < numeros.length; i++) numeros[i].length <= a[i + 1],
    ].every((c) => c);
    if (columnas < 48 && caben) {
      // Papel de 58 mm: el nombre completo arriba y las cifras debajo, en
      // sus columnas; así un nombre largo no se parte en varios renglones.
      final nombre = _partir(_ascii(producto), columnas);
      for (final l in nombre) {
        texto(l);
      }
      texto(_celdas('', numeros));
      return;
    }
    if (!caben) {
      // Cifras muy grandes: el nombre arriba y las cifras en su propia línea.
      for (final l in lineas) {
        texto(l);
      }
      fila('  $cantidad x $precio', importe);
      return;
    }
    texto(_celdas(lineas.first, numeros));
    for (final l in lineas.skip(1)) {
      texto(l);
    }
  }

  String _celdas(String nombre, List<String> numeros) {
    final a = _anchosTabla;
    final sb = StringBuffer(nombre.padRight(a[0]).substring(0, a[0]));
    for (var i = 0; i < numeros.length; i++) {
      sb
        ..write(' ')
        ..write(numeros[i].padLeft(a[i + 1]));
    }
    return sb.toString();
  }

  static List<String> _partir(String texto, int ancho) {
    final lineas = <String>[];
    var actual = '';
    for (final palabra in texto.split(RegExp(r'\s+'))) {
      var p = palabra;
      while (p.length > ancho) {
        if (actual.isNotEmpty) {
          lineas.add(actual);
          actual = '';
        }
        lineas.add(p.substring(0, ancho));
        p = p.substring(ancho);
      }
      if (p.isEmpty) continue;
      if (actual.isEmpty) {
        actual = p;
      } else if (actual.length + 1 + p.length <= ancho) {
        actual = '$actual $p';
      } else {
        lineas.add(actual);
        actual = p;
      }
    }
    if (actual.isNotEmpty || lineas.isEmpty) lineas.add(actual);
    return lineas;
  }

  void avanzar([int lineas = 1]) {
    _bytes.add([0x1B, 0x64, lineas]); // ESC d n
  }

  /// Corte parcial con avance; las impresoras sin cortador lo ignoran.
  void cortar() {
    _bytes.add([0x1D, 0x56, 0x42, 0x00]);
  }

  static const Map<String, String> _reemplazos = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
    'Á': 'A',
    'É': 'E',
    'Í': 'I',
    'Ó': 'O',
    'Ú': 'U',
    'Ü': 'U',
    'Ñ': 'N',
    '¡': '!',
    '¿': '?',
    '×': 'x',
    '–': '-',
    '—': '-',
    '·': '-',
  };

  static String _ascii(String s) {
    final sb = StringBuffer();
    for (final ch in s.split('')) {
      final r = _reemplazos[ch];
      if (r != null) {
        sb.write(r);
      } else if (ch.codeUnitAt(0) < 0x80) {
        sb.write(ch);
      } else {
        sb.write('?');
      }
    }
    return sb.toString();
  }
}
