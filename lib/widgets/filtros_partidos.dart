import 'package:flutter/material.dart';

import '../data/datos.dart';
import '../data/modelos.dart';
import '../theme/app_theme.dart';
import 'comunes.dart';

/// Color de cada sede del torneo (en el orden en que salen), para distinguirlas de un vistazo.
const _coloresSede = [
  Color(0xFF2EE6F0),
  Color(0xFFFF8A3D),
  Color(0xFFFFD23F),
  Color(0xFF7CE36B),
  Color(0xFFFF6FB5),
  Color(0xFFB18CFF),
];

Color colorSede(String? id) {
  final i = datos.sedesTorneo.indexWhere((s) => s.id == id);
  return i < 0 ? MarbelColors.apagado : _coloresSede[i % _coloresSede.length];
}

/// Qué partidos se quieren ver: por sede, nivel y categoría (null = todos).
class FiltroPartidos {
  String? sede;
  String? nivel;
  String? categoria;

  bool get activo => sede != null || nivel != null || categoria != null;

  bool cumple(Partido p) {
    if (sede != null && p.sedeId != sede) return false;
    final l = datos.liga(p.ligaId);
    if (nivel != null && !Nivel.de(l?.nivelId).incluye(nivel!)) return false;
    if (categoria != null && l?.categoriaId != categoria) return false;
    return true;
  }

  /// Quita lo elegido que ya no existe en el torneo (al cambiar de torneo).
  void repasar() {
    if (sede != null && !datos.sedesTorneo.any((s) => s.id == sede)) sede = null;
    if (nivel != null && !datos.nivelesDelTorneo.any((n) => n.id == nivel)) nivel = null;
    if (categoria != null && !categoriasConLiga().any((c) => c.id == categoria)) categoria = null;
  }
}

/// Categorías del torneo elegido que tienen liga, en orden.
List<Categoria> categoriasConLiga() {
  final vistas = <String>{};
  final cats = [
    for (final l in datos.ligasActuales)
      if (datos.categoria(l.categoriaId) != null && vistas.add(l.categoriaId)) datos.categoria(l.categoriaId)!,
  ]..sort((a, b) => a.orden.compareTo(b.orden));
  return cats;
}

/// Filas de botones para elegir sede, nivel y categoría.
class FiltrosPartidos extends StatelessWidget {
  const FiltrosPartidos({super.key, required this.filtro, required this.onCambio, this.conSedes = true});
  final FiltroPartidos filtro;
  final VoidCallback onCambio;

  /// false si la pantalla ya tiene su propia fila de sedes.
  final bool conSedes;

  @override
  Widget build(BuildContext context) {
    filtro.repasar();
    final sedes = datos.sedesTorneo;
    final niveles = datos.sinNiveles ? const <Nivel>[] : datos.nivelesDelTorneo;
    final cats = categoriasConLiga();
    final filas = <Widget>[
      if (conSedes && sedes.length > 1)
        FilaChips(children: [
          ChipFiltro(
              texto: 'Todas las sedes',
              elegido: filtro.sede == null,
              onTap: () {
                filtro.sede = null;
                onCambio();
              }),
          for (final s in sedes)
            ChipFiltro(
                texto: s.corto,
                punto: colorSede(s.id),
                elegido: filtro.sede == s.id,
                onTap: () {
                  filtro.sede = filtro.sede == s.id ? null : s.id;
                  onCambio();
                }),
        ]),
      if (niveles.length > 1)
        FilaChips(children: [
          ChipFiltro(
              texto: 'Todos los niveles',
              elegido: filtro.nivel == null,
              onTap: () {
                filtro.nivel = null;
                onCambio();
              }),
          for (final n in niveles)
            ChipFiltro(
                texto: n.nombre,
                punto: n.color,
                elegido: filtro.nivel == n.id,
                colorElegido: MarbelColors.blanco,
                onTap: () {
                  filtro.nivel = filtro.nivel == n.id ? null : n.id;
                  onCambio();
                }),
        ]),
      if (cats.length > 1)
        FilaChips(children: [
          ChipFiltro(
              texto: 'Todas las categorías',
              elegido: filtro.categoria == null,
              onTap: () {
                filtro.categoria = null;
                onCambio();
              }),
          for (final c in cats)
            ChipFiltro(
                texto: c.corto,
                elegido: filtro.categoria == c.id,
                onTap: () {
                  filtro.categoria = filtro.categoria == c.id ? null : c.id;
                  onCambio();
                }),
        ]),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, f) in filas.indexed) ...[if (i > 0) const SizedBox(height: 8), f],
    ]);
  }
}
