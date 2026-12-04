# Scripts de datos (ya ejecutados)

Aquí van los scripts que cambian **datos** de un torneo concreto (equipos,
partidos, sedes…), no la estructura de la base de datos. Se guardan como copia
de lo que se hizo. **No hace falta volver a ejecutarlos.**

| Archivo | Qué hizo | Cuándo |
| --- | --- | --- |
| `datos_cartagena_partidos.sql` | Equipos, grupos A/B y partidos de Cartagena | 3 dic 2026 |
| `datos_cartagena_equipos.sql` | Unió los clubes repetidos (Real Murcia C.F. A y B) y puso escudos | 3 dic 2026 |
| `datos_cartagena_sede.sql` | Foto del campo, enlace de Maps y servicios de la sede de Cartagena | 3 dic 2026 |
| `datos_cartagena_consolacion.sql` | Partidos de consolación de Cartagena | 4 dic 2026 |
| `datos_quitar_femenino_1_ver.sql` | Enseña las ligas femeninas (no cambia nada) | 4 dic 2026 |
| `datos_quitar_femenino_2_borrar.sql` | Borró las ligas femeninas del Navideño y de Cartagena | 4 dic 2026 |
| `borrar_torneo_ejemplo.sql` | Borró los torneos de ejemplo (Primavera 2027 y el del ejemplo mínimo) | 4 dic 2026 |

Para el próximo torneo, estos sirven de modelo: se copian, se cambian los
nombres y los partidos, y se ejecutan en el SQL Editor de Supabase.
