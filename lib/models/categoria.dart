class Categoria {
  final int? id;
  final String nombre;
  final String? descripcion;

  const Categoria({this.id, required this.nombre, this.descripcion});

  factory Categoria.fromMap(Map<String, dynamic> map) => Categoria(
    id: map['id'] as int?,
    nombre: map['nombre'] as String,
    descripcion: map['descripcion'] as String?,
  );

  Map<String, dynamic> toMap() => {
    'nombre': nombre,
    'descripcion': descripcion,
  };
}
