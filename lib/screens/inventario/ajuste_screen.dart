import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/app_provider.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dialogs.dart';
import '../../models/producto.dart';

class AjusteScreen extends StatefulWidget {
  const AjusteScreen({super.key});

  @override
  State<AjusteScreen> createState() => _AjusteScreenState();
}

class _AjusteScreenState extends State<AjusteScreen> {
  late Future<List<Producto>> _productos;
  final _busqueda = TextEditingController();

  @override
  void initState() {
    super.initState();
    _productos = context
        .read<AppProvider>()
        .productoRepository
        .obtenerProductos();
  }

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajuste de inventario')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _busqueda,
              decoration: const InputDecoration(
                hintText: 'Buscar producto…',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Producto>>(
              future: _productos,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final q = _busqueda.text.toLowerCase();
                final productos = (snapshot.data ?? [])
                    .where(
                      (p) =>
                          q.isEmpty ||
                          p.nombre.toLowerCase().contains(q) ||
                          p.codigo.toLowerCase().contains(q),
                    )
                    .toList();
                return ListView.separated(
                  itemCount: productos.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) => ListTile(
                    title: Text(
                      productos[i].nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      'Existencia ${Formatters.numero(productos[i].existencia ?? 0)} '
                      '${productos[i].etiquetaUnidad}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _ajustar(productos[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _ajustar(Producto p) async {
    final repo = context.read<AppProvider>();
    String tipo = 'AJUSTE';
    var cantidad = 1.0;
    var nota = '';

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(p.nombre),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButton<String>(
                isExpanded: true,
                value: tipo,
                items: const [
                  DropdownMenuItem(
                    value: 'AJUSTE',
                    child: Text('Ajuste manual'),
                  ),
                  DropdownMenuItem(
                    value: 'MERMA',
                    child: Text('Merma / pérdida'),
                  ),
                ],
                onChanged: (v) => setState(() => tipo = v!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Cantidad (positiva o negativa)',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                initialValue: '1',
                onChanged: (v) => cantidad = double.tryParse(v) ?? 0,
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Motivo (opcional)',
                ),
                onChanged: (v) => nota = v,
              ),
              const SizedBox(height: 8),
              Text(
                'Existencia resultante: '
                '${Formatters.numero((p.existencia ?? 0) + cantidad)} '
                '${p.etiquetaUnidad}',
                style: const TextStyle(fontWeight: FontWeight.bold),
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
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || cantidad == 0) return;

    await repo.inventarioRepository.registrarAjuste(
      productoId: p.id!,
      cantidad: cantidad,
      tipo: tipo,
      nota: nota.isEmpty ? null : nota,
    );
    if (!mounted) return;
    mostrarSnack(context, 'Ajuste registrado');
    Navigator.pop(context);
  }
}
