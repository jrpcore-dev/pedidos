import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Ajustes simples de la app guardados en un archivo JSON local.
class AjustesService extends ChangeNotifier {
  bool _descuentoHabilitado = false;
  ThemeMode _themeMode = ThemeMode.light;

  bool get descuentoHabilitado => _descuentoHabilitado;
  ThemeMode get themeMode => _themeMode;

  Future<File> _archivo() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'ajustes.json'));
  }

  Future<void> cargar() async {
    try {
      final f = await _archivo();
      if (!await f.exists()) return;
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      _descuentoHabilitado = (m['descuentoHabilitado'] as bool?) ?? false;
      final modo = m['themeMode'] as String?;
      // 'dark' => oscuro; cualquier otro ('light'/'system') => modo Sistema (claro de marca).
      _themeMode = modo == 'dark' ? ThemeMode.dark : ThemeMode.light;
      notifyListeners();
    } catch (_) {
      // Si falla, se usan valores por defecto.
    }
  }

  Future<void> _guardar() async {
    final f = await _archivo();
    await f.writeAsString(
      jsonEncode({
        'descuentoHabilitado': _descuentoHabilitado,
        'themeMode': _themeMode == ThemeMode.dark ? 'dark' : 'light',
      }),
    );
  }

  Future<void> setDescuentoHabilitado(bool valor) async {
    _descuentoHabilitado = valor;
    notifyListeners();
    await _guardar();
  }

  Future<void> setThemeMode(ThemeMode modo) async {
    // Solo se permiten modo sistema y oscuro.
    // "Sistema" usa el tema claro de marca (rojo/naranja/blanco perla/verde).
    _themeMode = modo == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    await _guardar();
  }
}
