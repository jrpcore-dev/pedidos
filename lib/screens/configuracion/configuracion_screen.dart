import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/ajustes_service.dart';
import '../../core/widgets/app_bar_con_menu.dart';

class ConfiguracionScreen extends StatelessWidget {
  const ConfiguracionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ajustes = context.watch<AjustesService>();
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const AppBarConMenu(title: Text('Configuración')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SeccionCard(
            titulo: 'Apariencia',
            subtitulo: 'Elige cómo se ve la aplicación.',
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Sistema'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Oscuro'),
                ),
              ],
              selected: {ajustes.themeMode == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light},
              onSelectionChanged: (s) => ajustes.setThemeMode(s.first),
              showSelectedIcon: false,
            ),
          ),
          const SizedBox(height: 12),
          _SeccionCard(
            titulo: 'Ventas',
            subtitulo: 'Opciones del pedido y la nota.',
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: ajustes.descuentoHabilitado,
              onChanged: ajustes.setDescuentoHabilitado,
              secondary: Icon(Icons.local_offer_outlined, color: colorScheme.primary),
              title: const Text('Permitir descuento'),
              subtitle: const Text('Activa esta opción para mostrar el descuento al confirmar el pedido.'),
            ),
          ),

        ],
      ),
    );
  }
}

class _SeccionCard extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final Widget child;
  const _SeccionCard({required this.titulo, required this.subtitulo, required this.child});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: t.titleMedium),
            const SizedBox(height: 4),
            Text(subtitulo, style: t.bodySmall),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}
