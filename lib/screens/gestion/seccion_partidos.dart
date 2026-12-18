import 'package:flutter/material.dart';

import '../../data/cola.dart';
import '../../data/datos.dart';
import '../../data/modelos.dart';
import '../../data/sesion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/comunes.dart';
import '../../widgets/filtros_partidos.dart';
import '../../widgets/partidos.dart';
import 'utiles.dart';

/// Resultados en directo. La mesa de sede solo ve (y puede cambiar) su sede.
class SeccionPartidos extends StatefulWidget {
  const SeccionPartidos({super.key});

  @override
  State<SeccionPartidos> createState() => _SeccionPartidosState();
}

class _SeccionPartidosState extends State<SeccionPartidos> {
  String? _sede; // null = todas (solo admin)
  int _dia = -1;
  String _ver = 'pendientes'; // pendientes (próximos y en juego) · finalizados · todos
  final _filtro = FiltroPartidos(); // nivel y categoría (la sede va aparte)

  @override
  Widget build(BuildContext context) {
    final mesa = sesion.perfil?.soloSuSede ?? false;
    _filtro.repasar();
    final sedeFija = mesa ? sesion.perfil?.sedeId : null;
    if (mesa && sedeFija == null) {
      return const EstadoVacio('Tu cuenta de mesa no tiene sede asignada. Pide a administración que te la asigne.');
    }
    // Si se cambia de torneo, la sede elegida puede no ser de este: entonces todas
    final sedeId = sedeFija ?? (datos.sedesTorneo.any((s) => s.id == _sede) ? _sede : null);
    // La mesa: los partidos de su sede en cualquier torneo en curso (sin tener
    // que elegir torneo). El resto: los del torneo elegido arriba.
    final enCurso = mesa
        ? {for (final t in datos.torneos) if (t.activo || t.id == datos.torneo?.id) t.id}
        : {if (datos.torneo != null) datos.torneo!.id};
    final ligasEnCurso = {for (final l in datos.ligas) if (enCurso.contains(l.torneoId)) l.id};
    final base = datos.todosPartidos.where((p) => ligasEnCurso.contains(p.ligaId)).toList();
    final variosTorneos = {for (final p in base) datos.liga(p.ligaId)?.torneoId}.length > 1;
    final diasBase = base.map((p) => soloDia(p.hora)).toSet().toList()..sort();
    final dias = diasBase.isNotEmpty ? diasBase : datos.diasTorneo;
    if (_dia == -1) {
      final hoy = dias.indexOf(soloDia(DateTime.now()));
      _dia = hoy >= 0 ? hoy : 0;
    }
    final dia = dias.isEmpty ? null : dias[_dia.clamp(0, dias.length - 1)];
    final delDia = base
        .where((p) =>
            (sedeId == null || p.sedeId == sedeId) && (dia == null || soloDia(p.hora) == dia) && _filtro.cumple(p))
        .toList();
    final retrasados = delDia.where((p) => p.retrasado).toList();
    bool acabado(Partido p) => p.estado == Estado.finalizado;
    final nPendientes = delDia.where((p) => !acabado(p)).length;
    final nFinalizados = delDia.length - nPendientes;
    // Los que están en juego, arriba; luego por hora
    final lista = delDia
        .where((p) => switch (_ver) {
              'pendientes' => !acabado(p),
              'finalizados' => acabado(p),
              _ => true,
            })
        .toList()
      ..sort((a, b) {
        final ja = a.estado == Estado.enJuego ? 0 : 1, jb = b.estado == Estado.enJuego ? 0 : 1;
        return ja != jb ? ja.compareTo(jb) : a.horaReal.compareTo(b.horaReal);
      });

    // «Todas las sedes»: un bloque por sede, cada una con su color
    final sedes = datos.sedesTorneo;
    final porSede = sedeId == null && !mesa;
    Widget editor(Partido p) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _EditorPartido(p, admin: !mesa, conTorneo: variosTorneos),
        );
    final bloques = <Widget>[];
    if (porSede) {
      final ids = [for (final s in sedes) s.id, ...{for (final p in lista) p.sedeId}.where((id) => !sedes.any((s) => s.id == id))];
      for (final id in ids) {
        final suyos = lista.where((p) => p.sedeId == id).toList();
        if (suyos.isEmpty) continue;
        bloques.add(_CabeceraSede(id, total: suyos.length, ver: _ver));
        bloques.addAll(suyos.map(editor));
        bloques.add(const SizedBox(height: 12));
      }
    } else {
      bloques.addAll(lista.map(editor));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Text('Cada cambio se publica al momento en la web y en la app.', style: TextStyle(color: MarbelColors.apagado)),
        if (!mesa)
          OutlinedButton.icon(
            onPressed: () => nuevoPartido(context, dia: dia, sedeId: sedeId),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Nuevo partido'),
          ),
      ]),
      const SizedBox(height: 12),
      if (!mesa)
        FilaChips(children: [
          ChipFiltro(texto: 'Todas las sedes', elegido: sedeId == null, onTap: () => setState(() => _sede = null)),
          for (final s in datos.sedesTorneo)
            ChipFiltro(texto: s.corto, punto: colorSede(s.id), elegido: sedeId == s.id, onTap: () => setState(() => _sede = s.id)),
        ]),
      const SizedBox(height: 10),
      FilaChips(children: [
        for (var i = 0; i < dias.length; i++)
          ChipFiltro(texto: diaCorto(dias[i]), elegido: _dia == i, onTap: () => setState(() => _dia = i)),
      ]),
      const SizedBox(height: 10),
      FiltrosPartidos(filtro: _filtro, conSedes: false, onCambio: () => setState(() {})),
      const SizedBox(height: 10),
      // Como «Solo personal» en Personal y permisos: para encontrar rápido el siguiente partido
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (v, t) in [
          ('pendientes', 'Por jugar · $nPendientes'),
          ('finalizados', 'Finalizados · $nFinalizados'),
          ('todos', 'Todos · ${delDia.length}'),
        ])
          ChoiceChip(label: Text(t), selected: _ver == v, onSelected: (_) => setState(() => _ver = v)),
      ]),
      const SizedBox(height: 16),
      for (final p in retrasados) ...[_AvisoRetraso(p), const SizedBox(height: 12)],
      if (delDia.isEmpty)
        const EstadoVacio('No hay partidos este día con estos filtros. El calendario se genera en «Calendario y sedes».')
      else if (lista.isEmpty)
        EstadoVacio(_ver == 'pendientes'
            ? '¡Ya están todos los partidos de este día finalizados!'
            : 'Todavía no ha terminado ningún partido este día.')
      else
        ...bloques,
    ]);
  }
}

/// "Retraso detectado": el partido debía empezar y sigue como Próximo.
class _AvisoRetraso extends StatelessWidget {
  const _AvisoRetraso(this.p);
  final Partido p;

  @override
  Widget build(BuildContext context) {
    final l = datos.nombreEquipo(p.localId), v = datos.nombreEquipo(p.visitanteId);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF3A2A00),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MarbelColors.medio, width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('⏰ RETRASO DETECTADO · +${p.minutosDeRetraso} MIN', style: MarbelText.titular(22, color: MarbelColors.medio).copyWith(fontStyle: FontStyle.normal)),
        const SizedBox(height: 4),
        Text('$l – $v (${p.campo ?? ''}) tenía que empezar a las ${hhmm(p.hora)} y sigue como «Próximo».',
            style: const TextStyle(color: Color(0xFFFFE08A))),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 8, children: [
          BotonCian('Ya ha empezado', onTap: () {
            cola.partido(p.id, {'estado': 'en_juego', 'retraso_min': p.minutosDeRetraso, 'inicio_real': _ahora()});
            avisar(context, 'Marcado en juego');
          }),
          BotonContorno('Avisar a seguidores', onTap: () => ejecutar(context, () async {
                final sede = datos.sede(p.sedeId)?.nombre ?? '';
                await db.from('avisos').insert({
                  'texto': 'El partido $l – $v de las ${hhmm(p.hora)} en $sede${p.campo == null ? '' : ' (${p.campo})'} empieza con retraso.',
                  'ambito': 'sede',
                  'ambito_ref': sede,
                  'automatico': true,
                  'torneo_id': datos.liga(p.ligaId)?.torneoId ?? datos.torneo?.id,
                });
                await cola.partido(p.id, {'retraso_min': p.minutosDeRetraso, 'aviso_retraso': true});
              }, ok: 'Aviso publicado')),
        ]),
      ]),
    );
  }
}

class _EditorPartido extends StatelessWidget {
  const _EditorPartido(this.p, {required this.admin, this.conTorneo = false});
  final Partido p;
  final bool admin;

  /// Enseñar de qué torneo es (cuando hay varios en curso).
  final bool conTorneo;

  /// Se ve al momento y se envía en cuanto haya conexión (sin cobertura, queda pendiente).
  Future<void> _cambiar(BuildContext context, Map<String, dynamic> cambios) => cola.partido(p.id, cambios);

  @override
  Widget build(BuildContext context) {
    final (est, fondo, color) = estadoPartido(p);
    final empate = p.tieneMarcador && p.golesLocal == p.golesVisitante;
    final penaltis = p.fase != Fase.liga && empate;
    final golesPartido = datos.todosGoles.where((g) => g.partidoId == p.id).toList();
    final conDescanso = datos.conDescanso(p.ligaId);

    Widget marcador(String? equipoId, int? goles, String campo) {
      final e = datos.equipo(equipoId);
      return Row(children: [
        Escudo(e, tamano: 34),
        const SizedBox(width: 10),
        Expanded(child: Text(e?.nombre ?? 'Por decidir', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        // − quita el último gol apuntado de ese equipo (y su ⚽)
        _BotonRedondo(Icons.remove_rounded, () async {
          final g = (goles ?? 0) - 1;
          if (g < 0) return;
          final suyos = golesPartido.where((x) => x.equipoId == equipoId).toList()
            ..sort((a, b) => (b.minuto ?? -1).compareTo(a.minuto ?? -1));
          if (suyos.isNotEmpty) await cola.borrarGol(suyos.first.id);
          if (context.mounted) _cambiar(context, {campo: g});
        }),
        SizedBox(
          width: 52,
          child: Text('${goles ?? 0}', textAlign: TextAlign.center, style: MarbelText.titular(36).copyWith(fontStyle: FontStyle.normal)),
        ),
        // + suma el gol y lo apunta (⚽) con el minuto en el que va el partido
        _BotonRedondo(Icons.add_rounded, () async {
          final empieza = p.estado == Estado.programado;
          final cambios = <String, dynamic>{campo: (goles ?? 0) + 1};
          // Si nadie lo ha marcado aún, el primer gol pone el partido "en juego".
          if (empieza) {
            cambios['estado'] = 'en_juego';
            cambios['inicio_real'] = _ahora();
          }
          if (!p.tieneMarcador) cambios[campo == 'goles_local' ? 'goles_visitante' : 'goles_local'] = 0;
          if (equipoId != null) {
            await cola.nuevoGol({
              'id': nuevoId(),
              'partido_id': p.id,
              'equipo_id': equipoId,
              'minuto': empieza ? 1 : datos.minutoParaGol(p), // terminado: sin minuto
            });
          }
          if (context.mounted) _cambiar(context, cambios);
        }, color: MarbelColors.cian),
      ]);
    }

    return Tarjeta(
      padding: const EdgeInsets.all(16),
      borde: p.estado == Estado.enJuego ? MarbelColors.enJuego : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(hhmm(p.horaReal), style: MarbelText.titular(24).copyWith(fontStyle: FontStyle.normal)),
          if (conTorneo)
            Text(datos.torneos.where((t) => t.id == datos.liga(p.ligaId)?.torneoId).firstOrNull?.nombre ?? '',
                style: const TextStyle(color: MarbelColors.cian, fontWeight: FontWeight.w700)),
          Pastilla.nivel(datos.nivelDeLiga(p.ligaId), texto: datos.nombreLigaPartido(p)),
          Text(switch (p.fase) {
            Fase.liga => 'Liga · J${p.jornada ?? ''}',
            Fase.semifinal => 'Semifinal ${p.jornada ?? ''}',
            Fase.consolacion => 'Consolación ${p.jornada ?? ''}',
            Fase.tercerPuesto => '3er y 4º puesto',
            Fase.final_ => 'Final',
          }, style: const TextStyle(color: MarbelColors.apagado, fontWeight: FontWeight.w700)),
          if (datos.sede(p.sedeId) != null)
            Text('· ${datos.sede(p.sedeId)!.nombre}${p.campo == null ? '' : ' · ${p.campo}'}',
                style: TextStyle(color: colorSede(p.sedeId), fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 12),
        marcador(p.localId, p.golesLocal, 'goles_local'),
        const SizedBox(height: 8),
        marcador(p.visitanteId, p.golesVisitante, 'goles_visitante'),
        if (penaltis) ...[
          const SizedBox(height: 10),
          Text('EMPATE EN ELIMINATORIA · PENALTIS', style: MarbelText.etiqueta(color: MarbelColors.medio, size: 13)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: _Penaltis(valor: p.penaltisLocal, onCambio: (v) => _cambiar(context, {'penaltis_local': v}))),
            const Text('  –  '),
            Expanded(child: _Penaltis(valor: p.penaltisVisitante, onCambio: (v) => _cambiar(context, {'penaltis_visitante': v}))),
          ]),
        ],
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, children: [
          // Estado
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('Estado', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFFC8D0F5))),
            const SizedBox(height: 4),
            SegmentedButton<String>(
              segments: [
                const ButtonSegment(value: 'programado', label: Text('Próximo')),
                const ButtonSegment(value: 'en_juego', label: Text('En juego')),
                // Solo en las categorías con dos partes (Infantil)
                if (conDescanso) const ButtonSegment(value: 'descanso', label: Text('Descanso')),
                const ButtonSegment(value: 'finalizado', label: Text('Final')),
              ],
              selected: {
                conDescanso && p.enDescanso ? 'descanso' : estadoSql(p.estado == Estado.aplazado ? Estado.programado : p.estado)
              },
              onSelectionChanged: (s) {
                final v = s.first;
                final cambios = <String, dynamic>{'estado': v == 'descanso' ? 'en_juego' : v};
                if (v == 'descanso') {
                  // Empieza el descanso: el minuto se para y sale «Descanso»
                  if (p.estado != Estado.enJuego) cambios['inicio_real'] = _ahora();
                  cambios['descanso_inicio'] = _ahora();
                  cambios['segunda_inicio'] = null;
                } else if (v == 'en_juego') {
                  if (conDescanso && p.enDescanso) {
                    // Vuelve del descanso: empieza la 2ª parte (21', 22'…)
                    cambios['segunda_inicio'] = _ahora();
                  } else if (p.estado != Estado.enJuego) {
                    // Al pasar a «En juego» se guarda la hora de verdad (para el minuto en directo)
                    cambios['inicio_real'] = _ahora();
                    if (conDescanso) {
                      cambios['descanso_inicio'] = null;
                      cambios['segunda_inicio'] = null;
                    }
                  }
                } else if (v == 'programado') {
                  cambios['inicio_real'] = null;
                  if (conDescanso) {
                    cambios['descanso_inicio'] = null;
                    cambios['segunda_inicio'] = null;
                  }
                }
                if (v != 'programado' && !p.tieneMarcador) {
                  cambios['goles_local'] = 0;
                  cambios['goles_visitante'] = 0;
                }
                _cambiar(context, cambios);
              },
            ),
          ]),
          // Campo
          SizedBox(
            width: 150,
            child: Desplegable<String>(
              etiqueta: 'Campo',
              valor: p.campo,
              opciones: [for (final c in datos.camposDeSede(p.sedeId, actual: p.campo)) (c, c)],
              onCambio: (v) => _cambiar(context, {'campo': v}),
            ),
          ),
          // Retraso
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Retraso: ${p.retrasoMin} min', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFFC8D0F5))),
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              OutlinedButton(onPressed: () => _cambiar(context, {'retraso_min': p.retrasoMin + 5}), child: const Text('+5 min')),
              const SizedBox(width: 6),
              if (p.retrasoMin > 0)
                TextButton(onPressed: () => _cambiar(context, {'retraso_min': 0}), child: const Text('Quitar')),
            ]),
          ]),
          Pastilla(est, fondo: fondo, color: color, tamano: 12),
          if (admin)
            TextButton.icon(
              onPressed: () => _editarHora(context),
              icon: const Icon(Icons.edit_calendar_rounded, size: 18),
              label: const Text('Hora y sede'),
            ),
          if (admin)
            TextButton.icon(
              onPressed: () => _cambiarEquipos(context),
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('Cambiar equipos'),
            ),
          if (admin)
            TextButton.icon(
              onPressed: () => _borrar(context),
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFFF7A85)),
              label: const Text('Borrar partido', style: TextStyle(color: Color(0xFFFF7A85))),
            ),
        ]),
        const SizedBox(height: 14),
        // Goles apuntados con + (equipo y minuto; nunca el nombre del jugador). La ✕ lo quita y resta 1.
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final g in golesPartido)
            InputChip(
              label: Text('⚽ ${datos.equipo(g.equipoId)?.iniciales ?? ''}${g.minuto == null ? '' : ' ${datos.minutoGol(g)}'}'),
              onDeleted: () async {
                final campo = g.equipoId == p.localId ? 'goles_local' : 'goles_visitante';
                final actual = g.equipoId == p.localId ? (p.golesLocal ?? 0) : (p.golesVisitante ?? 0);
                await cola.borrarGol(g.id);
                if (actual > 0) await cola.partido(p.id, {campo: actual - 1});
              },
            ),
        ]),
      ]),
    );
  }

  Future<void> _borrar(BuildContext context) async {
    final texto = '${datos.nombreEquipo(p.localId)} – ${datos.nombreEquipo(p.visitanteId)} · ${diaCorto(p.hora)} ${hhmm(p.hora)}';
    if (!await confirmar(context, '¿Borrar este partido?', '$texto\n\nSe borran también sus goles. No se puede deshacer.',
        boton: 'Borrar')) {
      return;
    }
    if (!context.mounted) return;
    await ejecutar(context, () async {
      await db.from('partidos').delete().eq('id', p.id);
      await datos.recargar();
    }, ok: 'Partido borrado');
  }

  /// Elegir (o cambiar) a mano los dos equipos del partido.
  Future<void> _cambiarEquipos(BuildContext context) async {
    final ids = <String>{
      ...equiposPara(p.ligaId, p.fase),
      if (p.localId != null) p.localId!,
      if (p.visitanteId != null) p.visitanteId!,
    }.toList();
    String local = p.localId ?? '';
    String visitante = p.visitanteId ?? '';
    final opciones = [('', 'Por decidir'), for (final id in ids) (id, datos.nombreEquipo(id))];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: MarbelColors.tarjeta,
          title: Text(switch (p.fase) {
            Fase.semifinal => 'Semifinal ${p.jornada ?? ''}',
            Fase.consolacion => 'Consolación ${p.jornada ?? ''}',
            Fase.tercerPuesto => '3er y 4º puesto',
            Fase.final_ => 'Final',
            Fase.liga => 'Liguilla · Jornada ${p.jornada ?? ''}',
          }),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Desplegable<String>(etiqueta: 'Local', valor: local, opciones: opciones, onCambio: (v) => set(() => local = v ?? '')),
              const SizedBox(height: 12),
              Desplegable<String>(etiqueta: 'Visitante', valor: visitante, opciones: opciones, onCambio: (v) => set(() => visitante = v ?? '')),
              const SizedBox(height: 10),
              if (local.isNotEmpty && local == visitante)
                const Text('Elige dos equipos distintos.', style: TextStyle(color: Color(0xFFFF7A85), fontSize: 13)),
              if (p.tieneMarcador)
                const Text('Este partido ya tiene marcador: se mantiene. Corrígelo si hace falta.',
                    style: TextStyle(color: MarbelColors.medio, fontSize: 12.5)),
              if (p.fase == Fase.semifinal)
                const Text('El ganador pasa solo a la final y el perdedor al 3er puesto cuando la semifinal acabe.',
                    style: TextStyle(color: MarbelColors.apagado, fontSize: 12.5)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: local.isNotEmpty && local == visitante ? null : () => Navigator.pop(c, true),
              child: const Text('GUARDAR'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _cambiar(context, {
        'local_id': local.isEmpty ? null : local,
        'visitante_id': visitante.isEmpty ? null : visitante,
      });
    }
  }

  Future<void> _editarHora(BuildContext context) async {
    final h = await elegirFechaHora(context, p.hora);
    if (h == null || !context.mounted) return;
    String? sede = p.sedeId;
    String? campo = p.campo;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: MarbelColors.tarjeta,
          title: Text('${diaCorto(h)} · ${hhmm(h)}'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Desplegable<String>(
                etiqueta: 'Sede',
                valor: sede,
                opciones: [for (final s in datos.sedesDePartido(p)) (s.id, s.nombre)],
                // Otra sede: su primer campo (cada sede tiene los suyos)
                onCambio: (v) => set(() {
                  sede = v;
                  final cs = datos.camposDeSede(v);
                  if (!cs.contains(campo)) campo = cs.firstOrNull;
                }),
              ),
              const SizedBox(height: 12),
              Desplegable<String>(
                etiqueta: 'Campo',
                valor: campo,
                opciones: [for (final x in datos.camposDeSede(sede, actual: sede == p.sedeId ? campo : null)) (x, x)],
                onCambio: (v) => set(() => campo = v),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('GUARDAR')),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await _cambiar(context, {'hora': h.toUtc().toIso8601String(), 'sede_id': sede, 'campo': campo});
    }
  }
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo(this.icono, this.onTap, {this.color = const Color(0xFF131B6B)});
  final IconData icono;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icono, color: color == MarbelColors.cian ? MarbelColors.fondo : MarbelColors.blanco),
        ),
      ),
    );
  }
}

class _Penaltis extends StatelessWidget {
  const _Penaltis({required this.valor, required this.onCambio});
  final int? valor;
  final ValueChanged<int> onCambio;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton(onPressed: () => onCambio(((valor ?? 0) - 1).clamp(0, 99)), icon: const Icon(Icons.remove_rounded)),
      Text('${valor ?? 0}', style: MarbelText.titular(26).copyWith(fontStyle: FontStyle.normal)),
      IconButton(onPressed: () => onCambio((valor ?? 0) + 1), icon: const Icon(Icons.add_rounded)),
    ]);
  }
}


/// Equipos que pueden jugar un partido de esa liga: los de la liga (en la
/// liguilla) o los de todos sus grupos (en la fase final).
List<String> equiposPara(String ligaId, Fase fase) {
  final l = datos.liga(ligaId);
  if (l == null) return const [];
  final ligas = fase == Fase.liga ? [l] : datos.gruposDe(l);
  final ids = <String>{for (final x in ligas) ...?datos.equiposDeLiga[x.id]}.toList()
    ..sort((a, b) => datos.nombreEquipo(a).compareTo(datos.nombreEquipo(b)));
  return ids;
}

/// Crear un partido a mano (liguilla o fase final). Solo administración.
Future<void> nuevoPartido(BuildContext context, {DateTime? dia, String? sedeId}) async {
  final ligas = datos.ligasActuales;
  if (ligas.isEmpty) {
    avisar(context, 'Primero inscribe equipos en una liga («Equipos e inscripciones»).', error: true);
    return;
  }
  String? liga = ligas.first.id;
  var fase = Fase.liga;
  final jornada = TextEditingController(text: '1');
  String local = '';
  String visitante = '';
  final base = dia ?? soloDia(DateTime.now());
  DateTime? hora = DateTime(base.year, base.month, base.day, 10);
  final sedesT = datos.sedesTorneo;
  String? sede = sedesT.any((s) => s.id == sedeId) ? sedeId : sedesT.firstOrNull?.id;
  String? campo = datos.camposDeSede(sede).firstOrNull;
  String? error;

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final equipos = liga == null ? const <String>[] : equiposPara(liga!, fase);
        final opciones = [('', 'Por decidir'), for (final id in equipos) (id, datos.nombreEquipo(id))];
        if (local.isNotEmpty && !equipos.contains(local)) local = '';
        if (visitante.isNotEmpty && !equipos.contains(visitante)) visitante = '';
        return AlertDialog(
          backgroundColor: MarbelColors.tarjeta,
          title: const Text('Nuevo partido'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Desplegable<String>(
                  etiqueta: 'Liga',
                  valor: liga,
                  opciones: [for (final l in ligas) (l.id, datos.nombreLiga(l.id))],
                  onCambio: (v) => set(() => liga = v),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: Desplegable<Fase>(
                      etiqueta: 'Fase',
                      valor: fase,
                      opciones: const [
                        (Fase.liga, 'Liguilla'),
                        (Fase.semifinal, 'Semifinal'),
                        (Fase.consolacion, 'Consolación'),
                        (Fase.tercerPuesto, '3er y 4º puesto'),
                        (Fase.final_, 'Final'),
                      ],
                      onCambio: (v) => set(() {
                        fase = v ?? Fase.liga;
                        jornada.text = '1';
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (fase == Fase.liga || fase == Fase.semifinal || fase == Fase.consolacion)
                    SizedBox(
                      width: 120,
                      child: fase == Fase.semifinal || fase == Fase.consolacion
                          ? Desplegable<String>(
                              etiqueta: fase == Fase.semifinal ? 'Semifinal' : 'Consolación',
                              valor: jornada.text,
                              opciones: fase == Fase.semifinal
                                  ? const [('1', 'Semi 1'), ('2', 'Semi 2')]
                                  : const [('1', 'Partido 1'), ('2', 'Partido 2')],
                              onCambio: (v) => set(() => jornada.text = v ?? '1'),
                            )
                          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('Jornada', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFFC8D0F5))),
                              const SizedBox(height: 4),
                              TextField(
                                controller: jornada,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                              ),
                            ]),
                    ),
                ]),
                const SizedBox(height: 12),
                Desplegable<String>(etiqueta: 'Local', valor: local, opciones: opciones, onCambio: (v) => set(() => local = v ?? '')),
                const SizedBox(height: 12),
                Desplegable<String>(
                    etiqueta: 'Visitante', valor: visitante, opciones: opciones, onCambio: (v) => set(() => visitante = v ?? '')),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final h = await elegirFechaHora(c, hora ?? DateTime.now());
                    if (h != null) set(() => hora = h);
                  },
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(hora == null ? 'Elegir día y hora' : '${diaCorto(hora!)} · ${hhmm(hora!)}'),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: Desplegable<String>(
                      etiqueta: 'Sede',
                      valor: sede,
                      opciones: [for (final s in sedesT) (s.id, s.nombre)],
                      onCambio: (v) => set(() {
                        sede = v;
                        final cs = datos.camposDeSede(v);
                        if (!cs.contains(campo)) campo = cs.firstOrNull;
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 140,
                    child: Desplegable<String>(
                      etiqueta: 'Campo',
                      valor: campo,
                      opciones: [for (final c in datos.camposDeSede(sede, actual: campo)) (c, c)],
                      onCambio: (v) => set(() => campo = v),
                    ),
                  ),
                ]),
                if (fase != Fase.liga && liga != null && datos.liga(liga!)?.finalEn != null) ...[
                  const SizedBox(height: 10),
                  const Text('Esta categoría tiene fase final conjunta: el partido se añade a ella.',
                      style: TextStyle(color: MarbelColors.cian, fontSize: 12.5)),
                ],
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: const TextStyle(color: Color(0xFFFF7A85), fontWeight: FontWeight.w600)),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final j = int.tryParse(jornada.text.trim());
                final String? problema = switch (true) {
                  _ when liga == null => 'Elige la liga',
                  _ when hora == null => 'Elige el día y la hora',
                  _ when sede == null => 'Elige la sede',
                  _ when fase == Fase.liga && (local.isEmpty || visitante.isEmpty) => 'En la liguilla hay que elegir los dos equipos',
                  _ when local.isNotEmpty && local == visitante => 'Elige dos equipos distintos',
                  _ when fase == Fase.liga && (j == null || j < 1) => 'La jornada tiene que ser un número (1, 2, 3...)',
                  _ => null,
                };
                if (problema != null) {
                  set(() => error = problema);
                  return;
                }
                Navigator.pop(c, true);
              },
              child: const Text('CREAR'),
            ),
          ],
        );
      },
    ),
  );
  final j = int.tryParse(jornada.text.trim()) ?? 1;
  jornada.dispose();
  if (ok != true || !context.mounted) return;
  final destino = fase == Fase.liga ? liga! : datos.ligaFaseFinal(liga!);
  await ejecutar(context, () async {
    await db.from('partidos').insert({
      'liga_id': destino,
      'fase': faseSql(fase),
      'jornada': fase == Fase.tercerPuesto || fase == Fase.final_ ? 1 : j,
      'local_id': local.isEmpty ? null : local,
      'visitante_id': visitante.isEmpty ? null : visitante,
      'hora': hora!.toUtc().toIso8601String(),
      'sede_id': sede,
      'campo': campo,
    });
    await datos.recargar();
  }, ok: 'Partido creado');
}

/// Ahora, en el formato que guarda la base de datos. Se manda desde el móvil de
/// la mesa para que el minuto sea el bueno aunque el cambio se envíe más tarde (sin cobertura).
String _ahora() => DateTime.now().toUtc().toIso8601String();

/// Franja con el nombre de la sede encima de sus partidos.
class _CabeceraSede extends StatelessWidget {
  const _CabeceraSede(this.sedeId, {required this.total, required this.ver});
  final String? sedeId;
  final int total;
  final String ver;

  @override
  Widget build(BuildContext context) {
    final color = colorSede(sedeId);
    final cuantos = switch (ver) {
      'pendientes' => '$total por jugar',
      'finalizados' => '$total finalizados',
      _ => '$total partidos',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 6)),
      ),
      child: Row(children: [
        Icon(Icons.location_on_rounded, color: color, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text((datos.sede(sedeId)?.nombre ?? 'Sin sede').toUpperCase(),
              style: MarbelText.titular(24, color: color).copyWith(fontStyle: FontStyle.normal)),
        ),
        Text(cuantos, style: const TextStyle(fontWeight: FontWeight.w700, color: MarbelColors.texto2)),
      ]),
    );
  }
}
