# #73 — Gemelo digital de la quiniela en SWI-Prolog

Extensión del proyecto #73. Enunciado: [`PROBLEMA.md`](PROBLEMA.md) · contexto técnico:
[`CONTEXTO_AGENTES.md`](CONTEXTO_AGENTES.md). El código Erlang del proyecto no se modificó.

Todo el gemelo está en SWI-Prolog: hechos, reglas, explicaciones y servidor web. La página
(`web/`) es estática y solo consulta `/api/...`; ninguna decisión del dominio vive en
JavaScript.

## Cómo correrlo

```bash
sudo apt install -y swi-prolog-nox                       # SWI-Prolog 9
cd proyectos/73-quiniela-del-mundial/gemelo
swipl -g run_tests -t halt tests/reglas_tests.pl           # 41 pruebas plunit
swipl servidor.pl                                          # http://localhost:8091
```

En la página, el panel **Situaciones del gemelo** tiene un botón por cada una de las cinco
situaciones de `PROBLEMA.md`. Cada botón abre sus **datos de entrada** (horas del inicio, del
servidor y del teléfono; tu pronóstico y el reglamento de cada quiniela; cuándo llegó el VAR
y si hay registro oficial; el orden de los criterios de desempate; el valor del bono de
campeón) y **ejecuta** la consulta en Prolog con esos datos: `situacion_reporte/3` arma los
cambios a los hechos, corre las reglas dentro de `con_hipotesis/2` y restaura los hechos al
terminar. La conclusión se construye con lo que respondieron las reglas, y la página muestra
la consulta, los hechos cambiados y los milisegundos de inferencia. La pestaña **Preguntas al gemelo** tiene las cinco preguntas
de «Por qué no basta un script». El ranking, el formulario de pronóstico y el fixture se
mantienen como en la página de Erlang, pero ahora los decide Prolog.

## Archivos

| Archivo | Qué contiene |
|---|---|
| `hechos.pl` | El estado de la quiniela: `ahora/1`, partidos, eventos, fuentes externas, quinielas y sus reglamentos (`regla_quiniela/3`), pronósticos y su recepción |
| `reglas.pl` | Las reglas: `decide/3`, `situacion/3`, bloqueo, marcador vigente, puntos, desempate, ¿puede ganar?, hipótesis |
| `situaciones.pl` | Los reportes de las 5 situaciones y las 5 preguntas (solo consultan `reglas.pl`) |
| `servidor.pl` | Servidor HTTP (`library(http/...)`) con respuestas JSON |
| `tests/reglas_tests.pl` | Pruebas plunit, al menos una por situación |
| `web/` | Interfaz con el sistema de diseño de Stitch del proyecto (ver `design/PROMPT_STITCH.md`) |

## Contrato

- `decide(+Entidad, -Decision, -Explicacion)`. Entidades:
  - `pronostico(Id)`: `aceptado | rechazado | no_se_sabe`
  - `puntos(U, Q, Partido)`: `pts(N) | no_se_sabe | sin_pronostico | no_iniciado`
  - `lugar(U, Q)`: `lugar(Pos, provisional | definitivo)`
  - `puede_ganar(U, Q)`: `puede | depende | ya_no_puede`
  - `marcador(Partido, Q)`: `conocido(L-V) | no_se_sabe | no_iniciado`

  `Explicacion` es una lista de textos con los hechos y condiciones que justifican la decisión.
- `situacion(?Entidad, ?Situacion, -Evidencia)`: `fuera_de_tiempo`, `dato_insuficiente`,
  `empate_provisional`, `empate_sin_romper`, `sin_posibilidad_de_ganar`, `marcador_incierto`,
  `corregido_por_var`. Se consulta en cualquier dirección; por ejemplo,
  `situacion(pronostico(Id), fuera_de_tiempo, _)` enumera los pronósticos tardíos.
- `con_hipotesis(+Cambios, :Meta)`: evalúa una consulta con hechos agregados o quitados y
  los restaura al terminar («¿qué pasaría si…?»).
- Toda condición tiene tres resultados: se cumple, no se cumple o no se sabe (con el dato
  que falta).

## Las reglas en español

1. **Bloqueo (situación 1).** El reloj oficial es el del servidor. La hora del teléfono la
   declara quien más gana con ella, así que solo se le cree cuando va en su contra. El
   bloqueo es el **inicio real** del partido; la hora programada solo cuenta mientras el
   partido no empieza. Si solo existe la hora del teléfono, o si pasó la hora programada
   sin inicio registrado, el resultado es «no se sabe» y se dice qué dato falta.
2. **Puntos (situación 2).** Cada quiniela dice en sus hechos qué marcador cuenta (90' o con
   tiempo extra) y si los penales definen al ganador. La cadena es siempre la misma: el
   marcador que cuenta en esa quiniela, luego la clase de acierto (exacto 3 / ganador o
   empate 1), luego la fase y su bono. No hay un predicado por quiniela.
3. **VAR y fuentes (situación 3).** El marcador vigente sale del registro oficial de
   eventos. Una anulación llegada después del silbatazo final se aplica o no según el
   reglamento (`var_tras_final`). Sin registro oficial se consultan las fuentes externas:
   si coinciden, ese es el marcador; si se contradicen, el marcador es «no se sabe». Los
   afectados son quienes cambian de puntos **o** de lugar, en cualquier sentido.
4. **Desempate (situación 4).** Primero los puntos y después los criterios de cada
   quiniela, en su orden. Si se agotan los criterios, se reporta empate en vez de inventar
   un orden. Mientras falten partidos, el lugar es provisional.
5. **¿Puede ganar? (situación 5).** Los puntos seguros son solo los de partidos terminados.
   Lo que falta se separa en «alcanzable» (partidos que aún puede pronosticar o ya
   pronosticó con un pronóstico válido) y «aún no se sabe» (bonos de campeón o goleador sin
   decidir, pronósticos dudosos). Si alcanza al líder con lo alcanzable, **puede**; si
   alcanza solo con lo que no se sabe, **depende**; si ni así, **ya no puede**. Un bono cuya
   selección ya fue eliminada es imposible; uno que aún no se decide es «depende».

## Escenario y resultados

Ahora = día 5, 14:10 (la semifinal s1 lleva 10 minutos). En la quiniela de la oficina:

- **Situación 1:** Ana, Carla y Elena aceptadas (Elena llegó 5 s antes del inicio real).
  Beto y Diego rechazados: s1 arrancó 30 s antes de lo programado y Beto llegó después del
  inicio real, aunque su teléfono diga lo contrario. Fer queda en «no se sabe» porque solo
  tiene la hora de su teléfono.
- **Situación 2:** por c2 (1-1 a los 90', 2-2 con tiempo extra, penales para Argentina), Ana
  gana 5 en la oficina y 0 en la prepa; Elena gana 3 en cada una por razones distintas.
- **Situación 3:** se felicitó a Elena como líder; corregido el gol, la líder era Ana. Ana
  es afectada sin ganar ni perder un punto. Sin registro oficial, el marcador de c4 es
  «no se sabe».
- **Situación 4:** Beto, Carla y Diego empatan en puntos en las dos quinielas. En la
  oficina, Beto queda 3.º y Carla y Diego siguen empatados; en la prepa quedan Carla 3.ª,
  Diego 4.º y Beto 5.º. Todo es provisional.
- **Situación 5:** Ana, Carla y Elena pueden; Diego y Fer dependen; Beto ya no puede (19 <
  20).

## Supuestos

- La escala reducida (6 participantes, 2 quinielas, 8 selecciones, 7 partidos), los nombres,
  las horas y los marcadores son del ejercicio, no resultados reales.
- Del problema original vienen solo 3 puntos por marcador exacto, 1 por ganador o empate y
  «bonos por fases (campeón, goleador)». Todos los demás valores son supuestos míos:
  - bonos por fase: oficina +2/+2/+3, prepa 0/+2/+3;
  - campeón 5/4 y goleador 3/2;
  - qué marcador cuenta, si los penales definen al ganador y si aplica un VAR posterior al
    final;
  - los criterios de desempate (oficina: más exactos y luego quién envió primero; prepa:
    menor error de goles y luego más exactos).
- Un partido no arranca más de 300 s antes de lo programado (`supuesto/2`).
- El «ahora» es un hecho (`ahora/1`), no el reloj del sistema, para que las respuestas se
  puedan repetir.
- Los pronósticos que se envían desde la página se registran con la hora del servidor =
  `ahora/1`. El botón «Restaurar escenario» los quita.

## Cifras verificadas

- Mundial 2026: 48 selecciones y 104 partidos; Qatar 2022: 32 selecciones y 64 partidos
  (FIFA, marzo de 2023: [Axios](https://www.axios.com/2023/03/14/2026-fifa-world-cup-new-format-teams-schedule),
  [Al Jazeera](https://www.aljazeera.com/sports/2023/3/14/fifa-confirms-expanded-2026-world-cup-with-record-104-matches)).
- 5,000 participantes, 50 quinielas, 4 partidos en simultáneo y 2,000 pronósticos en 60 s
  son del escenario original y se resolvieron en la parte de Erlang.

## Erlang y Prolog: qué resolvió cada uno

En Erlang resolví la carga y la concurrencia: miles de procesos de participante, ráfagas de
2,000 pronósticos, partidos en simultáneo, recuperación ante fallas y un ranking
incremental que aguanta el tráfico. Es decir, la pregunta «¿aguanta el sistema?». En
Prolog resolví la pregunta del organizador: «¿quién tiene cuántos puntos, por qué y quién
todavía puede ganar?». Ahí lo difícil no es calcular rápido, sino deducir, explicar y
contestar «no se sabe» cuando falta un dato. Las mismas reglas responden la decisión, la
explicación, todas las respuestas, la pregunta al revés y las hipótesis, algo que en un
script exigiría una función por pregunta. Del simulador de Erlang, lo que alimentaría a
este gemelo son los eventos del partido con su instante y la hora de recepción de cada
pronóstico en el servidor. Erlang recalculaba el ranking de forma incremental; aquí se
deduce completo desde los hechos, lo que permite comparar lo publicado con lo corregido.

## API

`GET /api/estado` · `GET /api/ranking?quiniela=oficina&momento=ahora|jornada|publicado` ·
`GET /api/partidos` · `GET /api/pronosticos` · `GET /api/participante?id=fer&quiniela=oficina` ·
`GET /api/situacion/1..5` · `GET /api/pregunta/1..5` · `POST /api/pronostico` ·
`POST /api/reiniciar`
