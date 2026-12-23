import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/unidad.dart';

class UnidadesScreen extends StatefulWidget {
  const UnidadesScreen({super.key});

  @override
  State<UnidadesScreen> createState() => _UnidadesScreenState();
}

class _UnidadesScreenState extends State<UnidadesScreen> {
  late Future<List<Unidad>> _unidades;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _unidades = context
        .read<AppProvider>()
        .productoRepository
        .obtenerUnidades();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Unidades')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _agregarUnidad(),
        icon: const Icon(Icons.add),
        label: const Text('Nueva unidad'),
      ),
      body: FutureBuilder<List<Unidad>>(
        future: _unidades,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final unidades = snapshot.data ?? [];
          if (unidades.isEmpty) {
            return const EmptyState(
              icono: Icons.straighten,
              titulo: 'Sin unidades',
            );
          }
          return ListView.separated(
            itemCount: unidades.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final u = unidades[i];
              return ListTile(
                leading: const Icon(Icons.straighten),
                title: Text(
                  u.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  'Abreviatura: ${u.abreviatura}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => _editarUnidad(u),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _agregarUnidad() async {
    await _editarUnidad(null);
  }

  Future<void> _editarUnidad(Unidad? unidad) async {
    final nombre = TextEditingController(text: unidad?.nombre ?? '');
    final abreviatura = TextEditingController(text: unidad?.abreviatura ?? '');
    final guardado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(unidad == null ? 'Nueva unidad' : 'Editar unidad'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombre,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: abreviatura,
              decoration: const InputDecoration(labelText: 'Abreviatura'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (guardado != true || nombre.text.trim().isEmpty) return;
    if (!mounted) return;

    await context.read<AppProvider>().productoRepository.guardarUnidad(
      Unidad(
        id: unidad?.id,
        nombre: nombre.text.trim(),
        abreviatura: abreviatura.text.trim().isEmpty
            ? nombre.text.trim()
            : abreviatura.text.trim(),
      ),
    );
    setState(_cargar);
  }
}
