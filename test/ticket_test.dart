// El ticket en columnas cabe exacto en papel de 58 mm (32) y 80 mm (48).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:app_notas/core/services/ticket_escpos.dart';

/// Renglones de texto imprimible (sin los comandos ESC/POS).
List<String> _renglones(TicketEscPos t) {
  final texto = latin1.decode(t.bytes, allowInvalid: true);
  return texto
      .replaceAll(RegExp(r'\x1B@|\x1B[aEd].|\x1D!.|\x1DVB.'), '')
      .split('\n')
      .where((l) => l.isNotEmpty)
      .toList();
}

TicketEscPos _ticket(int papel) => TicketEscPos(anchoPapel: papel)
  ..encabezadoTabla()
  ..renglonTabla('Bolsa negra 60x90', '25', '4.00', '100.00')
  ..renglonTabla('Jabón líquido (Caja)', '2', '150.00', '300.00')
  ..renglonTabla('Escoba', '1', '40.00', '40.00')
  ..separador()
  ..fila('TOTAL', r'$440.00');

void main() {
  for (final (papel, columnas) in [(58, 32), (80, 48)]) {
    test('tabla de $papel mm', () {
      final lineas = _renglones(_ticket(papel));
      // ignore: avoid_print
      print('--- $papel mm ---\n${lineas.join('\n')}');
      for (final l in lineas) {
        expect(l.length, lessThanOrEqualTo(columnas), reason: l);
      }
      expect(lineas.first, startsWith('Producto'));
      expect(lineas.first, endsWith('Importe'));
      // Las cifras terminan alineadas a la derecha en la misma columna.
      final escoba =
          lineas[lineas.indexWhere((l) => l.startsWith('Escoba')) +
              (columnas < 48 ? 1 : 0)];
      expect(escoba.length, columnas);
      expect(escoba, endsWith('40.00'));
      // Sin acentos: las impresoras económicas no los imprimen bien.
      expect(lineas.join(), isNot(contains('ó')));
    });
  }
}
