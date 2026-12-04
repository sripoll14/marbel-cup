-- =====================================================================
-- 20 · Fase de consolación
-- Partidos para los que no pasan a semifinales (por ejemplo, en Cartagena:
-- 3º A contra 4º B y 3º B contra 4º A). No cuentan para la clasificación
-- ni para La Porra. Se crean en el panel con «Nuevo partido» → Consolación
-- (Partido 1 / Partido 2) y los equipos se eligen con «Cambiar equipos».
-- Se puede ejecutar más de una vez.
-- =====================================================================

alter type public.fase_partido add value if not exists 'consolacion' after 'semifinal';

select 'sql_20' as paso, true as hecho;
