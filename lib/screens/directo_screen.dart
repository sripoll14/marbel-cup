import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/datos.dart';
import '../data/modelos.dart';
import '../theme/app_theme.dart';
import '../widgets/comunes.dart';
import '../widgets/competicion.dart';
import '../widgets/filtros_partidos.dart';
import '../widgets/partidos.dart';
import '../widgets/torneos.dart';

/// ¿Hoy se juega en el torneo elegido? (hay partidos hoy o alguno en juego).
/// Entonces su página se abre en «En directo».
bool hayDirecto() {
  final hoy = soloDia(DateTime.now());
  return datos.partidos.any((p) => p.estado == Estado.enJuego || soloDia(p.hora) == hoy);
}

/// «En directo»: lo primero que se ve del torneo los días de partido.
/// Partidos en juego, los siguientes de hoy, los resultados de hoy y la clasificación.
class EnDirectoScreen extends StatefulWidget {
  const EnDirectoScreen({super.key});

  @override
  State<EnDirectoScreen> createState() => _EnDirectoScreenState();
}

class _EnDirectoScreenState extends State<EnDirectoScreen> {
  String? _liga;
  bool _todosSiguientes = false;
  bool _todosResultados = false;
  final _filtro = FiltroPartidos();

  static const _max = 6;

  @override
  Widget build(BuildContext context) {
    return ConDatos(builder: (context) {
      final ancho = esAncho(context);
      final hoy = soloDia(DateTime.now());
      _filtro.repasar();
      final todos = datos.partidos.where(_filtro.cumple).toList()..sort((a, b) => a.horaReal.compareTo(b.horaReal));

      final enJuego = todos.where((p) => p.estado == Estado.enJuego).toList();
      final siguientes = todos
          .where((p) => soloDia(p.hora) == hoy && (p.estado == Estado.programado || p.estado == Estado.aplazado))
          .toList();
      final resultados = todos
          .where((p) => soloDia(p.hora) == hoy && p.estado == Estado.finalizado)
          .toList()
          .reversed // el último que ha acabado, arriba
          .toList();

      Widget rejilla(List<Partido> lista) => LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth > 900 ? 3 : (c.maxWidth > 560 ? 2 : 1);
            final w = (c.maxWidth - 14 * (cols - 1)) / cols;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [for (final p in lista) SizedBox(width: w, child: TarjetaPartido(p))],
            );
          });

      Widget bloque({
        required String etiqueta,
        required String titulo,
        required List<Partido> lista,
        required String vacio,
        bool? completo,
        VoidCallback? verTodos,
      }) {
        final corta = completo == false && lista.length > _max;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TituloSeccion(etiqueta: etiqueta, titulo: titulo, tamano: ancho ? 44 : 32),
          const SizedBox(height: 12),
          if (lista.isEmpty)
            Text(vacio, style: const TextStyle(color: MarbelColors.apagado))
          else
            rejilla(corta ? lista.take(_max).toList() : lista),
          if (corta)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: verTodos, child: Text('Ver los ${lista.length} →')),
            ),
        ]);
      }

      final ligas = datos.ligasActuales;
      _liga = datos.ligaDelTorneo(_liga ?? ligaInicial());
      // Con una categoría o nivel elegidos, la clasificación es de esa categoría o nivel
      final actual = _liga == null ? null : datos.liga(_liga!);
      if (actual != null &&
          ((_filtro.categoria != null && actual.categoriaId != _filtro.categoria) ||
              (_filtro.nivel != null && !Nivel.de(actual.nivelId).incluye(_filtro.nivel!)))) {
        final otra = ligas.where((l) =>
            (_filtro.categoria == null || l.categoriaId == _filtro.categoria) &&
            (_filtro.nivel == null || Nivel.de(l.nivelId).incluye(_filtro.nivel!))).firstOrNull;
        if (otra != null) _liga = otra.id;
      }
      final hueco = SizedBox(height: ancho ? 44 : 30);

      final contenido = <Widget>[
        FiltrosPartidos(filtro: _filtro, onCambio: () => setState(() {})),
        SizedBox(height: ancho ? 32 : 22),
        bloque(
          etiqueta: '● Ahora mismo',
          titulo: 'En juego',
          lista: enJuego,
          vacio: 'Ahora mismo no hay ningún partido en juego${_filtro.activo ? ' con estos filtros' : ''}.',
        ),
        hueco,
        bloque(
          etiqueta: 'Hoy',
          titulo: 'Siguientes partidos',
          lista: siguientes,
          vacio: 'Ya no quedan partidos por jugar hoy.',
          completo: _todosSiguientes,
          verTodos: () => setState(() => _todosSiguientes = true),
        ),
        hueco,
        bloque(
          etiqueta: 'Hoy',
          titulo: 'Resultados',
          lista: resultados,
          vacio: 'Todavía no ha terminado ningún partido hoy.',
          completo: _todosResultados,
          verTodos: () => setState(() => _todosResultados = true),
        ),
        hueco,
        TituloSeccion(
          etiqueta: 'Liga',
          titulo: 'Clasificación',
          tamano: ancho ? 44 : 32,
          derecha: ancho
              ? TextButton(
                  onPressed: () => context.go(rutaTorneo('calendario')),
                  child: const Text('Calendario completo →'))
              : null,
        ),
        const SizedBox(height: 12),
        if (ligas.isEmpty || _liga == null)
          const EstadoVacio('Las ligas aún no están publicadas.')
        else ...[
          SelectorLiga(ligaId: _liga, onCambio: (l) => setState(() => _liga = l)),
          const SizedBox(height: 12),
          Tarjeta(padding: const EdgeInsets.all(12), child: TablaClasificacion(ligaId: _liga!)),
        ],
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          BotonContorno('Calendario completo', onTap: () => context.go(rutaTorneo('calendario'))),
          BotonContorno('Información del torneo', onTap: () => context.go(rutaTorneo('info'))),
        ]),
      ];

      if (!ancho) {
        return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: contenido);
      }
      return PaginaPublica(children: [
        const SizedBox(height: 32),
        AnchoMax(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: contenido)),
      ]);
    });
  }
}
