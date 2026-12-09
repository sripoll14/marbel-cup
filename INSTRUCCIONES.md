# Marbel Cup · versión completa: cómo ponerla en marcha

Pasos para dejarlo todo funcionando: web pública, app instalable en Android e iPhone, La Porra y panel de gestión. Ya tienes hecho el Paso 1 (Supabase con 01, 02 y 03, GitHub y la web publicada), así que esto es lo que falta.

Tiempo aproximado: 30 minutos.

---

## 1. Copiar los archivos nuevos

1. Clic derecho en `marbel-cup-completo.zip` → **Extraer todo...**
2. Como destino pon `C:\proyectos\marbel_torneo\marbel-cup` → **Extraer**.
3. Cuando Windows pregunte, elige **Reemplazar los archivos en el destino**.

Tu `env.json` y la carpeta oculta `.git` no se tocan, porque no van en el zip. Puedes borrar `PASO_1.md`, que ya no sirve.

## 2. Base de datos: ejecutar el último SQL

1. Abre Supabase → tu proyecto → **SQL Editor** → **New query**.
2. Abre `supabase/04_completo.sql` con el Bloc de notas, copia **todo**, pégalo y pulsa **Run**.
3. Debe acabar en *Success. No rows returned*. Si lo ejecutas dos veces no pasa nada.
4. Haz lo mismo con `supabase/05_varios_roles.sql` (permite dar varios roles a una persona, por ejemplo Mesa de sede + Comunicación).
5. Y con `supabase/07_calendario_varias_sedes.sql` (permite que una liga juegue en varias sedes a la vez y en varios días). El `06` es el de las notificaciones: va en `NOTIFICACIONES.md`.
6. Y con `supabase/08_comentarios.sql` (alias públicos, y comentarios con respuestas y reacciones en la página del torneo y en cada partido, con moderación).
7. Y con `supabase/09_avisos_imagenes.sql` (permite poner hasta 4 imágenes en cada aviso).
8. Y con `supabase/10_opiniones_y_grupos.sql` («Déjanos tu opinión» privado y grupos A, B… dentro de una categoría y nivel).
9. Y con `supabase/11_fase_final_conjunta.sql` (botón para hacer una sola fase final entre los grupos de una categoría, si se decide a última hora).
10. Y con `supabase/12_fase_final_a_mano.sql` (fase final con los equipos elegidos a mano).
11. Y con `supabase/13_desempates_a_mano.sql` (empates a puntos y equipos de la fase final, a mano según el reglamento).
12. Y con `supabase/14_varios_torneos.sql` (varios torneos a la vez, cada uno con su proyecto · actualización 1).
13. Y con `supabase/15_sin_nombres.sql` (fuera los nombres de jugadores).
14. Y con `supabase/16_equipos_por_torneo.sql` (cada torneo con sus equipos).
15. Y con `supabase/17_equipos_del_club.sql` (varios equipos de un club: B, C…).
16. Y con `supabase/18_equipos_nombre_libre.sql` (equipos de un club con cualquier texto: B, Azul…).
17. Y con `supabase/19_porra_por_grupos.sql` (La Porra con grupos A y B).
18. Y con `supabase/20_fase_consolacion.sql` (fase de consolación). Este, **solo**, en una ejecución aparte.
19. Y con `supabase/21_minuto_en_directo.sql` (minuto en directo de los partidos).

Los números van en orden: cada uno se ejecuta una vez, después del anterior. Los de
`supabase/datos/` no son de la estructura, sino arreglos de datos de un torneo
concreto que ya se ejecutaron (ver `supabase/datos/LEEME.md`).

Esto añade:

- Clasificaciones y equipos más goleadores.
- La generación automática del calendario, de las semifinales, del partido por el 3er y 4º puesto y de la final.
- El ranking de La Porra.
- La galería y los escudos.
- Las carpetas para subir fotos.
- Los permisos de cada rol.

## 3. Supabase: direcciones para los emails

Sin esto, los enlaces de "confirma tu email" y "recuperar contraseña" no vuelven a la web.

1. Ve a Supabase → **Authentication** → **URL Configuration**.
2. En **Site URL** pon `https://sripoll14.github.io/marbel-cup/`.
3. En **Redirect URLs** pulsa **Add URL** y añade estas dos:
   - `https://sripoll14.github.io/marbel-cup/**`
   - `http://localhost:5000/**`
4. Pulsa **Save**.

Opcional: en **Authentication → Emails** puedes traducir al español los textos de los correos ("Confirm signup", "Reset password").

**Email de recuperar contraseña (obligatorio):** en **Authentication → Emails → Templates → Reset password** el enlace tiene que ser este, para que funcione aunque se abra en otro navegador (app instalada en iPhone → Safari):

```html
<h2>Recupera tu contraseña</h2>
<p>Hemos recibido una petición para cambiar la contraseña de tu cuenta de Marbel Football Cup.</p>
<p><a href="{{ .RedirectTo }}?token_hash={{ .TokenHash }}&type=recovery">Elegir una contraseña nueva</a></p>
<p>El enlace caduca en 1 hora. Si no lo has pedido tú, ignora este correo.</p>
```

**Emails a cualquier persona:** sin SMTP propio, Supabase solo envía a los miembros del equipo. En **Authentication → Emails → SMTP Settings** está activado con el Gmail de Marbel (smtp.gmail.com, 465, contraseña de aplicación).

## 4. Probar en tu ordenador

En la terminal, dentro de `C:\proyectos\marbel_torneo\marbel-cup`:

```
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port 5000 --dart-define-from-file=env.json
```

Si `flutter analyze` saca algún **error** (los `info` y `warning` dan igual), cópiamelo tal cual y lo arreglo. El código no se ha podido compilar en mi entorno, así que es normal que salga alguno.

## 5. Hacerte administradora

1. Con la web abierta, ve a **Entrar → Crear cuenta** y regístrate con tu email.
2. Confirma el email con el enlace que te llega.
3. En Supabase → **SQL Editor** ejecuta esto, poniendo tu email:

```sql
update perfiles set rol = 'admin' where email = 'TU_EMAIL_AQUI';
```

4. Recarga la web. En el menú de tu cuenta (o en **Más**, en el móvil) aparece **Panel de gestión**. También puedes entrar directamente en `…/#/gestion`.

Desde **Panel → Personal y permisos** das acceso al resto: cada persona se crea su cuenta y tú le marcas uno o varios roles (Mesa de sede, Comunicación, Administración). A la mesa de sede, además, le asignas su sede.

## 6. Preparar el torneo desde el panel

Hazlo en este orden:

1. **Torneos**: comprueba que el IV Torneo Navideño está como *Actual* y *Publicado*.
2. **Equipos e inscripciones**: en cada equipo, **Inscribir en una liga** (categoría y nivel). Si falta algún equipo, **Nuevo equipo**. Los escudos ya vienen puestos y se pueden cambiar con **Subir escudo**.
3. **Calendario y sedes**: en cada liga, **Generar liguilla**. Salen ya los días y las sedes del cuadro del torneo; revisa las horas, los campos de cada sede y los minutos por partido. Cuando acabe la liguilla, **Generar fase final**: crea las semifinales (1º–4º y 2º–3º), el partido por el 3er y 4º puesto y la final. Estos dos últimos se rellenan solos con los resultados.
4. **Partidos y resultados**: durante el torneo, el marcador se lleva con + y −, el estado con *Próximo / En juego / Final*, y también se cambian el campo y el retraso. Con **Gol con minuto** se apunta un gol con su equipo y el minuto (nunca el nombre del jugador).

## 7. Subirlo a GitHub (y se publica solo)

En la terminal:

```
git add .
git commit -m "Versión completa"
git push
```

En GitHub → pestaña **Actions** verás "Publicar web" en marcha. Cuando salga el ✓ verde (unos 3–4 minutos), la web nueva estará en https://sripoll14.github.io/marbel-cup/

Las variables `SUPABASE_URL` y `SUPABASE_ANON_KEY` ya las pusiste en el Paso 1, así que no hay que tocarlas.

## 8. Probar en el móvil (como app)

**Android (Chrome)**

1. Abre https://sripoll14.github.io/marbel-cup/
2. A los pocos segundos sale **"Instala Marbel Cup"** → **Instalar**.
3. Si no sale, usa el menú ⋮ → **Instalar aplicación** (o **Añadir a pantalla de inicio**).

**iPhone (Safari)**

1. Abre el mismo enlace en **Safari**. En Chrome para iPhone no se puede instalar.
2. Sale una ventana con los 3 pasos: **Compartir** → **Añadir a pantalla de inicio** → **Añadir**.
3. Ábrela siempre desde el icono.

Cada aviso de instalación sale una sola vez. Para volver a verlo, borra los datos del sitio en el navegador.

## 9. Qué comprobar

- [ ] Inicio: cuenta atrás, avisos, carrusel de fotos y mapa de sedes.
- [ ] Partidos: filtros por día y sede; un partido "En juego" aparece en Inicio al momento.
- [ ] Equipos: seguir un equipo (☆), y su ficha con partidos y racha.
- [ ] Estadísticas: solo equipos (ningún nombre de jugador).
- [ ] La Porra: crear cuenta (con alias), predecir, ver el ranking (solo salen alias). **Autorrelleno de contraseñas:** al crear cuenta, el móvil debe ofrecer una contraseña segura y guardarla; al entrar, debe rellenarla sola; al cambiarla en "¿Has olvidado tu contraseña?", debe actualizar la guardada.
- [ ] "Mantener sesión iniciada": si lo desmarcas, al cerrar y volver a abrir te pide entrar otra vez.
- [ ] Recuperar contraseña: llega el email y el enlace abre "Elige una contraseña nueva".
- [ ] Panel: cambiar un resultado en el ordenador y verlo cambiar en el móvil sin recargar.
- [ ] Comentarios: escribir, responder, reaccionar (👏 ⚽ ❤️ 😂) y verlo en otro móvil sin recargar.
- [ ] Alias: vetar uno desde Panel → Comentarios → Alias; en público sale «Alias en revisión» y esa persona ve el aviso con el plazo.
- [ ] Pie: los enlaces de Privacidad, Aviso legal y Cookies abren sus páginas.

## Lo que queda para más adelante

- **Notificaciones push con la app cerrada:** se activan aparte. Los pasos están en `NOTIFICACIONES.md`.
- **Textos legales.** Están publicados con los huecos [entre corchetes] marcados. Rellénalos en `web/legal/*.html` (titular, NIF, domicilio, email de privacidad, plazos) y que los revise una persona experta antes del torneo.

## Sin conexión y plan B

- **Público:** la app guarda en el móvil una copia de lo último que vio y la propia app, así que abre aunque no haya internet. Arriba sale «Sin conexión · datos de las HH:MM» y se actualiza sola cuando vuelve la señal.
- **Mesa de sede (Partidos y resultados):** sin cobertura se puede seguir apuntando el marcador, los goles, el estado, el campo y el retraso. Se ve al momento y arriba sale «N cambios sin enviar». Se envían solos, en orden, en cuanto vuelve la conexión (no cierres la app hasta que desaparezca el aviso si puedes; si la cierras, se envían al volver a abrirla). El resto del panel (equipos, calendario, avisos…) sí necesita conexión.
- **Antes de cada torneo:** Supabase pausa los proyectos gratuitos tras una semana sin uso. Entra en supabase.com un par de días antes y la misma mañana, y comprueba que el proyecto está activo (si pone *Paused*, pulsa *Restore*).
- **Plan B:** acta en papel en cada mesa y al menos dos personas con acceso por sede.

## Alias, opiniones y grupos

- **En público solo se ve el alias**, en el ranking de La Porra. Nombre, apellidos, email y equipo solo los ve el personal.
- **Alias:** se elige al crear la cuenta (3 a 20 letras o números, único, sin palabras del filtro) y se cambia en **Más → Alias**. Las cuentas antiguas sin alias lo eligen antes de guardar la porra.
- **Vetar un alias:** Panel → **Alias de La Porra**. En público sale «Alias en revisión» y la persona tiene **24 horas** para cambiarlo; si no, no puede jugar a La Porra hasta que elija otro. Avísale con **Enviar email** o **Copiar mensaje**.
- **Déjanos tu opinión** (al final de la página del torneo): hace falta cuenta y **solo lo lee administración** en Panel → **Opiniones** (Nuevas / Archivadas / Bloqueados). No se publica nada.
- **Grupos:** si una categoría y nivel tiene demasiados equipos, en **Calendario y sedes → ⋮ → Dividir en grupos** la liga pasa a ser el grupo A y se crea el B. Después, en **Equipos e inscripciones**, quita de la liga los equipos que van al B y vuelve a inscribirlos eligiendo «Grupo B» (o inscríbelos directamente eligiendo el grupo). Cada grupo tiene su calendario, clasificación, fase final y porra. Un grupo vacío se quita desde el mismo menú ⋮.
- **Fase final conjunta (opcional, a mano):** por defecto cada grupo tiene su fase final. Si se decide hacer una sola entre grupos, en **Calendario y sedes** el primer grupo de esa categoría y nivel tiene **Fase final conjunta a mano** (solo aparece si hay más de un grupo y ninguno tiene aún fase final). Crea las semifinales, el 3er puesto y la final sin equipos; se eligen en **Partidos y resultados → Cambiar equipos**. Se deshace con «Borrar fase final conjunta». La Porra cuenta finalistas, campeón y 3er puesto de esa fase conjunta.
- **Fase final a mano:** en cualquier partido de semifinal, 3er puesto o final, administración tiene **Cambiar equipos** en **Partidos y resultados** (por si un equipo abandona o hay cualquier cambio). Y en **Calendario y sedes** está **Fase final a mano**, que crea los cuatro partidos sin equipos para elegirlos uno a uno. La final y el 3er puesto se siguen rellenando solos al acabar las semifinales, y también se pueden cambiar a mano después.
- **Clasificación y desempates (reglamento 2026):** la app calcula la tabla (PJ, G, E, P, GF, GC, DG y puntos) y la ordena por puntos. Si hay empate a puntos, en la web sale un * y el orden lo pone administración en **Calendario y sedes → Ordenar empates** (enfrentamiento directo, goles, penaltis o sorteo). La app ya no genera sola la fase final: se crea con **Fase final a mano** (o **Fase final conjunta a mano** si hay grupos) y los equipos se eligen en **Partidos y resultados → Cambiar equipos**.
- **Todo a mano (por si hay algún imprevisto):** en **Partidos y resultados**, administración tiene **Nuevo partido** (liga, fase, jornada, equipos, día, hora, sede y campo), y en cada partido **Cambiar equipos** (también en la liguilla), **Hora y sede** y **Borrar partido**. Así la liguilla se puede generar y retocar, o montar entera a mano. La mesa de sede sigue pudiendo cambiar solo resultado, estado, campo y retraso.

## Varios torneos a la vez (actualización 1)

- **Menú:** Inicio · Torneos · Galería (en el móvil, además, Más).
- **Inicio:** si hay un torneo en marcha, su portada (cuenta atrás, avisos, partidos). Si hay varios, la portada de Marbel con un banner por torneo. Si no hay ninguno, la portada de Marbel con el aviso «Ahora mismo no hay ningún torneo en marcha».
- **Torneos:** un banner por cada torneo en marcha. Cada torneo tiene su página (`#/torneos/<id>`) con sus pestañas: Información · Calendario · Equipos · Estadísticas · La Porra · Avisos. «Déjanos tu opinión» va al final de la Información, y el botón «Inscribe tu equipo» en la cabecera del torneo.
- **En marcha = En curso + Publicado** (Panel → Torneos). Al ocultar un torneo desaparece de Inicio y de Torneos; si no queda ninguno, sale el aviso.
- **Cada torneo es un proyecto:** un archivo `.json` con todo su contenido (ver `PROYECTOS.md`; en `proyectos/` está el del IV Torneo Navideño). En Panel → Torneos: **Nuevo torneo (subir proyecto)** (se crea oculto), **Actualizar proyecto**, **Descargar proyecto**.
- **Selector «Torneo»** debajo de la cabecera del panel: equipos, calendario, avisos y opiniones son del torneo elegido. «Partidos y resultados» enseña los de todos los torneos en curso. «Ver cómo queda ↗» abre la página de un torneo aunque esté oculto (solo el personal).
- Las direcciones de antes (`#/calendario`, `#/porra`, `#/avisos`…): si hay un solo torneo en marcha, van a ese apartado; si hay varios o ninguno, a la lista de Torneos.
