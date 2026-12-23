import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/categoria.dart';

class CategoriasScreen extends StatefulWidget {
  const CategoriasScreen({super.key});

  @override
  State<CategoriasScreen> createState() => _CategoriasScreenState();
}

class _CategoriasScreenState extends State<CategoriasScreen> {
  late Future<List<Categoria>> _categorias;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _categorias = context
        .read<AppProvider>()
        .productoRepository
        .obtenerCategorias();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categorías')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _editarCategoria(null),
        icon: const Icon(Icons.add),
        label: const Text('Nueva categoría'),
      ),
      body: FutureBuilder<List<Categoria>>(
        future: _categorias,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final categorias = snapshot.data ?? [];
          if (categorias.isEmpty) {
            return const EmptyState(
              icono: Icons.category_outlined,
              titulo: 'Sin categorías',
              subtitulo: 'Crea tu primera categoría',
            );
          }
          return ListView.separated(
            itemCount: categorias.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final c = categorias[i];
              return ListTile(
                leading: const Icon(Icons.category_outlined),
                title: Text(
                  c.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: c.descripcion != null && c.descripcion!.isNotEmpty
                    ? Text(
                        c.descripcion!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editarCategoria(c),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _editarCategoria(Categoria? categoria) async {
    final nombreController = TextEditingController(
      text: categoria?.nombre ?? '',
    );
    final descripcionController = TextEditingController(
      text: categoria?.descripcion ?? '',
    );
    final guardado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(categoria == null ? 'Nueva categoría' : 'Editar categoría'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreController,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descripcionController,
              decoration: const InputDecoration(labelText: 'Descripción'),
              maxLines: 2,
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
    if (guardado != true || nombreController.text.trim().isEmpty) return;
    if (!mounted) return;

    await context.read<AppProvider>().productoRepository.guardarCategoria(
      Categoria(
        id: categoria?.id,
        nombre: nombreController.text.trim(),
        descripcion: descripcionController.text.trim().isEmpty
            ? null
            : descripcionController.text.trim(),
      ),
    );
    setState(_cargar);
  }
}
