# Manual de usuario — Quiniela del Mundial 2026 (proyecto 73)

Proyecto 73 del repositorio [Dante-RAM/erlang-proyectos](https://github.com/Dante-RAM/erlang-proyectos/tree/main/proyectos/73-quiniela-del-mundial).
Tiene dos partes:

1. **La quiniela en Erlang/OTP.** Simula el torneo con miles de participantes, recibe
   pronósticos, calcula el ranking en vivo y se recupera de fallas.
2. **El gemelo digital en SWI-Prolog.** Razona sobre los casos difíciles (pronóstico en el
   límite del bloqueo, gol anulado por VAR, empates, «¿todavía puede ganar?») y explica cada
   decisión.

Demo grabada en la terminal (Ubuntu 24.04, OTP 27): https://asciinema.org/a/V17HGU3jdqlUVnCi

---

## 1. Requisitos y arranque

| Parte | Requisitos | Puerto |
|---|---|---|
| Quiniela (Erlang) | Erlang/OTP 27 y rebar3 | 8080 (8090 si el 8080 está ocupado) |
| Gemelo (Prolog) | SWI-Prolog 9 (`sudo apt install swi-prolog-nox`) | 8091 |

```bash
git clone https://github.com/Dante-RAM/erlang-proyectos.git
cd erlang-proyectos/proyectos/73-quiniela-del-mundial

# Quiniela en Erlang
rebar3 eunit                     # 73 pruebas automáticas
rebar3 compile
nohup setsid erl -noshell -config config/sys.config -pa _build/default/lib/*/ebin \
  -eval '{ok,_}=application:ensure_all_started(p73_quiniela_del_mundial)' > /tmp/nodo.log 2>&1 < /dev/null &

# Gemelo en Prolog
cd gemelo
swipl -g run_tests -t halt tests/reglas_tests.pl   # 41 pruebas plunit
swipl servidor.pl                                  # http://localhost:8091
```

Abre `http://localhost:8080` (quiniela) y `http://localhost:8091` (gemelo). En AWS usa la IP
pública de la instancia y abre ese puerto en el Security Group.

---

## 2. La quiniela en Erlang

### 2.1 Pantalla inicial

La aplicación arranca vacía: no hay participantes, quinielas ni partidos hasta que corres una
simulación. Arriba están las pestañas **Dashboard Principal**, **Detalle de partido** y
**Bitácora & Alertas**; el reloj que se muestra es el reloj simulado del servidor.

![Pantalla inicial](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e01_inicio.png)

### 2.2 Iniciar una simulación

En el **Panel de Simulación & Carga Masiva** (columna derecha):

1. Escribe los **participantes virtuales**, las **quinielas** y los **partidos a simular**.
   El escenario del enunciado es 5000 / 50 / 64.
2. Deja el **token admin** (`demo-token`).
3. Marca o desmarca **Inyectar fallas durante los partidos** (la prueba de caos).
4. Elige la **velocidad**:
   - **Demo:** pausa de 4 s antes de cada grupo de partidos, para que alcances a pronosticar en vivo.
   - **Media:** pausa de 1.5 s.
   - **Máxima:** sin pausas; es la prueba de carga.
5. Pulsa **Iniciar Simulación**. La barra muestra la ventana y los partidos jugados.

![Panel de simulación](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e02_panel_simulacion.png)

Mientras corre, las tarjetas, el ranking y los marcadores se actualizan solos, sin recargar
(llegan por SSE). El banner naranja avisa cuando el VAR anula un gol y el ranking se
recalcula.

![Simulación en curso](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e03_simulando.png)

| Tarjeta | Qué significa |
|---|---|
| En vivo / Finalizados / Programados | Procesos de partido según su estado |
| Participantes / Quinielas | Procesos creados por la simulación |
| Pronósticos | Aceptados a tiempo |
| Rechazados (tarde) | Llegaron después del cierre del partido (el servidor los bloquea) |
| Goles anulados VAR | Goles revertidos, con su recálculo de puntos |
| Fallas inyectadas | Procesos que se mataron a propósito y se recuperaron |
| Clientes SSE | Navegadores conectados recibiendo eventos |

### 2.3 Guardar un pronóstico

En **Ingresar Pronóstico Rápido**:

1. Escribe el **participante** (por ejemplo `U0001`). Existen `U0001` … `U<número de participantes>`.
2. Elige un **partido abierto**: solo aparecen los que siguen `programado`.
3. Escribe el **marcador** y pulsa **Guardar Pronóstico**.

Si llegó a tiempo, sale en verde «¡Pronóstico aceptado y guardado!». Si el partido ya empezó,
sale en rojo y el servidor responde 409. **El cierre lo decide el reloj del servidor**; la
hora del navegador se ignora.

![Pronóstico aceptado](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e04_pronostico.png)

### 2.4 Mis pronósticos

Debajo del formulario, **Mis pronósticos** lista los del participante escrito:
- Los que guardaste tú aparecen arriba con la etiqueta **TUYO**.
- Cada uno muestra el resultado real y si fue **exacto ✓**, **ganador ✓** o **falló ✗**.
- Se actualiza solo; también tiene el botón **Actualizar**.

Al terminar la simulación quedan **6 partidos abiertos** (#1001–#1006) para seguir
pronosticando.

![Mis pronósticos](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e06_mis_pronosticos.png)

![Fin de la simulación](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e05_fin_simulacion.png)

### 2.5 Detalle de partido

La pestaña **Detalle de partido** muestra un partido con su marcador, sus estadísticas, la
línea de tiempo de eventos (goles, VAR, cierre) y la señal SSE en vivo.

![Detalle de partido](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e07_detalle_partido.png)

### 2.6 Bitácora & Alertas y prueba de caos

**Bitácora & Alertas** muestra la auditoría en tiempo real: goles, cierres, anulaciones,
pronósticos rechazados y fallas. Elige un objetivo (partido, quiniela o participante) y pulsa
**Matar proceso al azar**. Aparece `PROCESO_MUERTO` y, unos milisegundos después,
`PROCESO_RECUPERADO`: el supervisor de OTP lo reinició con su estado intacto, porque el
estado vive en ETS.

![Bitácora y caos](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/e08_bitacora.png)

---

## 3. El gemelo digital en Prolog

### 3.1 Pantalla inicial

Mantiene el diseño de la quiniela. Todo lo decide Prolog; la página solo muestra las
respuestas. Arriba están las tarjetas del escenario: 7 partidos, 6 participantes, 2
quinielas, y los pronósticos aceptados, rechazados y en «no se sabe». Debajo está el panel
**Situaciones del gemelo**, con un botón por situación.

![Gemelo: inicio](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/g01_gemelo_inicio.png)

### 3.2 Cómo se usa una situación

1. Pulsa una situación. Aparecen sus **datos de entrada** y se ejecuta con los valores de
   ejemplo.
2. Cambia los datos y pulsa **Ejecutar en Prolog**.
3. Lee el resultado:
   - El **recuadro negro** muestra la consulta Prolog que se ejecutó, los hechos que se
     cambiaron para esa ejecución (se restauran al terminar) y cuántos milisegundos tardó.
   - La **conclusión del gemelo** se arma con lo que respondieron las reglas.
   - Cada **tarjeta** muestra una decisión (Aceptado, Rechazado, No se sabe, Puede, Depende o
     Ya no puede) con su explicación.

| Situación | Datos que puedes cambiar | Qué probar |
|---|---|---|
| 1 · El pronóstico que llegó con el silbatazo | Participante, marcador, inicio real, hora del servidor y hora del teléfono (segundos respecto a las 14:00; `sin` si no existe) | Inicio real en `20`: Beto y Diego pasan a «Aceptado». Hora del servidor `sin`: «No se sabe» |
| 2 · Mismo partido, dos quinielas | Tu pronóstico de c2 y el reglamento de cada quiniela | `1-1`: 5 pts en la oficina y 0 en la prepa. Cambia «marcador que cuenta» y compara |
| 3 · El gol que dejó de existir | Cuándo llegó la anulación del VAR; si hay registro oficial | Registro oficial «No existe»: el marcador queda en «No se sabe» |
| 4 · Tres empatados en el tercer lugar | Orden de los criterios de desempate de cada quiniela | Quita un criterio y observa qué empates quedan «sin romper» |
| 5 · ¿Todavía puede ganar? | Quiniela, participante para «¿qué le falta?» y valor del bono de campeón | Bono de campeón `0`: Fer pasa de «Depende» a «Ya no puede» |

**Situación 1** (inicio real 20 s después de lo programado, servidor a las 14:00:10):

![Situación 1](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/g02_situacion1.png)

**Situación 3** (sin registro oficial: las APIs se contradicen y el marcador es «no se sabe»):

![Situación 3](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/g03_situacion3.png)

**Situación 5** (bono de campeón = 0):

![Situación 5](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/g04_situacion5.png)

### 3.3 Ranking, participante y pronóstico

- **Tabla de Ranking:** elige la quiniela y el momento (ahora, cierre de cuartos o lo
  publicado antes del VAR). Muestra los puntos por partido, el chip de empate y si cada quien
  todavía puede ganar.
- **Detalle de un participante:** haz clic en una fila para ver por qué va en ese lugar y qué
  le falta para llegar al primero.
- **Ingresar Pronóstico:** el servidor de Prolog lo registra con su reloj (el «ahora» del
  modelo) y responde si lo acepta, con la explicación. **Restaurar escenario** quita los
  pronósticos que enviaste.

![Ranking del gemelo](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/g05_ranking.png)

### 3.4 Preguntas al gemelo

La pestaña **Preguntas al gemelo** tiene cinco preguntas que se responden con las mismas
reglas:
- **Decisión:** ¿qué hago con el pronóstico de Ana?
- **Explicación:** ¿por qué se rechazó el de Beto?
- **Todas las respuestas:** ¿quiénes aún pueden ganar?
- **Pregunta al revés:** ¿qué tendría que pasar para que Beto llegue primero?
- **Hipótesis:** ¿y si el VAR anula el último gol de la semifinal?

![Preguntas al gemelo](https://raw.githubusercontent.com/Dante-RAM/erlang-proyectos/main/proyectos/73-quiniela-del-mundial/docs/capturas/manual/g06_preguntas.png)

---

## 4. Solución de problemas

| Síntoma | Causa y solución |
|---|---|
| La página dice «Sin quinielas» y no hay partidos | La app arranca vacía: corre una simulación |
| «Guardar» no hace nada durante la simulación | El partido elegido ya empezó o la simulación está a máxima velocidad: usa velocidad **Demo** o los partidos #1001–#1006 |
| `eaddrinuse` en `/tmp/nodo.log` | Otro programa usa el puerto (p. ej. Apache en 8080): cambia `{port, 8080}` en `config/sys.config` o detén el nodo viejo con `pkill -f beam.smp` |
| El nodo se muere en AWS | Falta de memoria (instancia de 1 GB): crea swap de 2 GB o simula con 2000 participantes |
| La página muestra datos viejos | Recarga con Ctrl+F5; el servidor envía `cache-control: no-store` |
| `swipl: command not found` | `sudo apt install -y swi-prolog-nox` |
| `erl` dice OTP 25 | En esa terminal: `. ~/otp-27/activate` (OTP 27 compilado con kerl) |

## 5. Referencia rápida de la API

- **Quiniela (Erlang):**
  - `GET /api/estado`, `/api/partidos`, `/api/quinielas`, `/api/ranking`,
    `/api/participantes/:id`, `/api/bitacora`, `/api/diagnostico` (recon), `/metrics`
  - Tiempo real: `/api/eventos` (SSE) y `/ws` (WebSocket)
  - `POST /api/predicciones`, `/api/simulacion`, `/api/falla` (los dos últimos con
    `x-admin-token`)
- **Gemelo (Prolog):**
  - `GET /api/estado`, `/api/ranking`, `/api/partidos`, `/api/participante`,
    `/api/situacion/1..5?<datos>`, `/api/pregunta/1..5`
  - `POST /api/pronostico`, `/api/reiniciar`
