% Hechos del gemelo digital de la quiniela (proyecto 73, extension Prolog).
%
% Escala reducida del ejercicio (no del problema original): 8 selecciones, 7 partidos de
% eliminacion directa, 2 quinielas y 6 participantes. Nombres, marcadores y horas son
% ilustrativos. El tiempo se mide en segundos desde el dia 0 a las 00:00 del torneo
% (dia 1 12:00 = 1*86400 + 12*3600 = 129600). El "ahora" es un hecho, no el reloj del sistema.
%
% Todos los hechos son dinamicos: las hipotesis ("que pasaria si...") los cambian dentro de
% una transaccion y los restauran al terminar.

:- dynamic ahora/1, partido/4, inicio_programado/2, evento/4, miembro/2, regla_quiniela/3,
           pronostico/4, recepcion/4, pronostico_especial/3, resultado_fuente/4,
           registro_oficial/1, ranking_publicado/2, quiniela/2, participante/2, seleccion/2.
:- discontiguous evento/4, pronostico/4, recepcion/4.

% ---------------------------------------------------------------- el momento del modelo
% Dia 5, 14:10:00: la semifinal s1 lleva 10 minutos; faltan s2 y la final.
ahora(483000).

% ---------------------------------------------------------------- selecciones y partidos
seleccion(mexico, 'Mexico').      seleccion(japon, 'Japon').
seleccion(argentina, 'Argentina'). seleccion(brasil, 'Brasil').
seleccion(francia, 'Francia').    seleccion(marruecos, 'Marruecos').
seleccion(espana, 'Espana').      seleccion(portugal, 'Portugal').

% partido(Partido, Fase, Local, Visitante)
partido(c1, cuartos,   mexico,    japon).
partido(c2, cuartos,   argentina, brasil).
partido(c3, cuartos,   francia,   marruecos).
partido(c4, cuartos,   espana,    portugal).
partido(s1, semifinal, mexico,    argentina).     % ganador c1 vs ganador c2
partido(s2, semifinal, francia,   portugal).      % ganador c3 vs ganador c4
partido(f1, final,     ganador(s1), ganador(s2)).

inicio_programado(c1, 129600).   % dia 1 12:00
inicio_programado(c2, 144000).   % dia 1 16:00
inicio_programado(c3, 216000).   % dia 2 12:00
inicio_programado(c4, 230400).   % dia 2 16:00
inicio_programado(s1, 482400).   % dia 5 14:00
inicio_programado(s2, 568800).   % dia 6 14:00
inicio_programado(f1, 828000).   % dia 9 14:00

% Partidos con registro oficial de eventos (el arbitraje/feed propio de la quiniela).
% Sin registro oficial, el marcador sale solo de las fuentes externas.
registro_oficial(c1). registro_oficial(c2). registro_oficial(c3).
registro_oficial(c4). registro_oficial(s1).

% ---------------------------------------------------------------- eventos
% evento(Partido, Tipo, Detalle, Segundo)
% Tipos: inicio, gol (jugador(Seleccion, Nombre)), anulacion_var (gol(SegundoDelGol)),
%        tiempo_extra, penales (tanda(GolesLocal, GolesVisitante)), fin.

% c1 Mexico 2-1 Japon
evento(c1, inicio, -, 129600).
evento(c1, gol, jugador(mexico, gimenez), 130800).
evento(c1, gol, jugador(japon, mitoma),   133500).
evento(c1, gol, jugador(mexico, lozano),  135300).
evento(c1, fin, -, 136200).

% c2 Argentina 1-1 Brasil en los 90'; 2-2 tras el tiempo extra; Argentina gana 4-3 en penales
evento(c2, inicio, -, 144000).
evento(c2, gol, jugador(argentina, messi),  144900).
evento(c2, gol, jugador(brasil, vinicius),  148920).
evento(c2, tiempo_extra, -, 150480).
evento(c2, gol, jugador(brasil, rodrygo),   151200).
evento(c2, gol, jugador(argentina, messi),  151920).
evento(c2, penales, tanda(4, 3), 152700).
evento(c2, fin, -, 153600).

% c3 Francia 1-0 Marruecos
evento(c3, inicio, -, 216000).
evento(c3, gol, jugador(francia, mbappe), 220200).
evento(c3, fin, -, 222600).

% c4 Espana 1-2 Portugal. El 2-1 de Espana (min 72) lo anula el VAR en el min 77,
% despues de que se publico el ranking (min 75). Portugal gana con un gol en el min 84.
evento(c4, inicio, -, 230400).
evento(c4, gol, jugador(espana, morata),    231360).
evento(c4, gol, jugador(portugal, ronaldo), 232980).
evento(c4, gol, jugador(espana, yamal),     235620).
evento(c4, anulacion_var, gol(235620),      235920).
evento(c4, gol, jugador(portugal, leao),    236340).
evento(c4, fin, -, 236940).

% s1 Mexico vs Argentina: arranco 30 s ANTES de lo programado; va 0-1.
evento(s1, inicio, -, 482370).
evento(s1, gol, jugador(argentina, messi), 482910).

% ---------------------------------------------------------------- fuentes externas
% resultado_fuente(Partido, Fuente, Marcador, Segundo): lo que publico cada API y cuando.
% api_a nunca aplico la anulacion del VAR en c4; api_b si.
resultado_fuente(c4, api_a, 2-1, 235700).
resultado_fuente(c4, api_a, 2-2, 237000).
resultado_fuente(c4, api_b, 1-1, 236000).
resultado_fuente(c4, api_b, 1-2, 237060).
resultado_fuente(s1, api_a, 0-1, 482950).
resultado_fuente(s1, api_b, 0-1, 482970).

% El ranking de cada quiniela se publico en el minuto 75 de c4 (antes de la anulacion).
ranking_publicado(oficina, 235800).
ranking_publicado(prepa,   235800).

% ---------------------------------------------------------------- quinielas y reglamentos
quiniela(oficina, 'Quiniela de la oficina').
quiniela(prepa,   'Quiniela de la prepa').

participante(ana, 'Ana').     participante(beto, 'Beto').   participante(carla, 'Carla').
participante(diego, 'Diego'). participante(elena, 'Elena'). participante(fer, 'Fer').

miembro(ana, oficina).   miembro(beto, oficina).  miembro(carla, oficina).
miembro(diego, oficina). miembro(elena, oficina). miembro(fer, oficina).
miembro(ana, prepa).     miembro(beto, prepa).    miembro(carla, prepa).
miembro(diego, prepa).   miembro(elena, prepa).

% regla_quiniela(Quiniela, Concepto, Valor). El reglamento es un dato, no codigo.
% Del problema original: 3 por marcador exacto, 1 por ganador o empate, bonos por fase.
% Todo lo demas es supuesto del ejercicio.
regla_quiniela(oficina, exacto, 3).
regla_quiniela(oficina, ganador, 1).
regla_quiniela(oficina, bono_fase(cuartos), 2).
regla_quiniela(oficina, bono_fase(semifinal), 2).
regla_quiniela(oficina, bono_fase(final), 3).
regla_quiniela(oficina, bono_campeon, 5).
regla_quiniela(oficina, bono_goleador, 3).
regla_quiniela(oficina, marcador_cuenta, reglamentario).      % solo los 90'
regla_quiniela(oficina, penales_definen_ganador, no).         % 1-1 tras 90' es empate
regla_quiniela(oficina, var_tras_final, no_aplica).           % el silbatazo cierra el marcador
regla_quiniela(oficina, desempate, [mas_exactos, envio_mas_temprano]).
regla_quiniela(oficina, lugares_premiados, 3).

regla_quiniela(prepa, exacto, 3).
regla_quiniela(prepa, ganador, 1).
regla_quiniela(prepa, bono_fase(cuartos), 0).
regla_quiniela(prepa, bono_fase(semifinal), 2).
regla_quiniela(prepa, bono_fase(final), 3).
regla_quiniela(prepa, bono_campeon, 4).
regla_quiniela(prepa, bono_goleador, 2).
regla_quiniela(prepa, marcador_cuenta, con_prorroga).         % cuenta el marcador de los 120'
regla_quiniela(prepa, penales_definen_ganador, si).           % quien avanza es el ganador
regla_quiniela(prepa, var_tras_final, aplica).
regla_quiniela(prepa, desempate, [menor_error_goles, mas_exactos]).
regla_quiniela(prepa, lugares_premiados, 3).

% ---------------------------------------------------------------- pronosticos
% pronostico(Id, Participante, Partido, Marcador)
% recepcion(Id, Fuente, Reloj, Segundo): Fuente servidor | dispositivo.

% Cuartos (todos recibidos por el servidor antes de cada partido)
pronostico(ana_c1, ana, c1, 2-1).   recepcion(ana_c1, servidor, utc_servidor, 122400).
pronostico(ana_c2, ana, c2, 1-1).   recepcion(ana_c2, servidor, utc_servidor, 122400).
pronostico(ana_c3, ana, c3, 1-0).   recepcion(ana_c3, servidor, utc_servidor, 122400).
pronostico(ana_c4, ana, c4, 1-2).   recepcion(ana_c4, servidor, utc_servidor, 122400).

pronostico(beto_c1, beto, c1, 2-1). recepcion(beto_c1, servidor, utc_servidor, 115200).
pronostico(beto_c2, beto, c2, 0-1). recepcion(beto_c2, servidor, utc_servidor, 115200).
pronostico(beto_c3, beto, c3, 2-0). recepcion(beto_c3, servidor, utc_servidor, 115200).
pronostico(beto_c4, beto, c4, 3-0). recepcion(beto_c4, servidor, utc_servidor, 115200).

pronostico(carla_c1, carla, c1, 2-1). recepcion(carla_c1, servidor, utc_servidor, 126000).
pronostico(carla_c2, carla, c2, 0-2). recepcion(carla_c2, servidor, utc_servidor, 126000).
pronostico(carla_c3, carla, c3, 0-1). recepcion(carla_c3, servidor, utc_servidor, 210000).
pronostico(carla_c4, carla, c4, 0-1). recepcion(carla_c4, servidor, utc_servidor, 228600).

pronostico(diego_c1, diego, c1, 1-0). recepcion(diego_c1, servidor, utc_servidor, 127000).
pronostico(diego_c2, diego, c2, 1-3). recepcion(diego_c2, servidor, utc_servidor, 127000).
pronostico(diego_c3, diego, c3, 1-0). recepcion(diego_c3, servidor, utc_servidor, 212000).
pronostico(diego_c4, diego, c4, 2-0). recepcion(diego_c4, servidor, utc_servidor, 228600).

pronostico(elena_c1, elena, c1, 1-0). recepcion(elena_c1, servidor, utc_servidor, 126000).
pronostico(elena_c2, elena, c2, 2-2). recepcion(elena_c2, servidor, utc_servidor, 126000).
pronostico(elena_c3, elena, c3, 1-0). recepcion(elena_c3, servidor, utc_servidor, 126000).
pronostico(elena_c4, elena, c4, 2-1). recepcion(elena_c4, servidor, utc_servidor, 126000).

pronostico(fer_c1, fer, c1, 0-2).   recepcion(fer_c1, servidor, utc_servidor, 127800).
pronostico(fer_c2, fer, c2, 0-3).   recepcion(fer_c2, servidor, utc_servidor, 127800).
pronostico(fer_c3, fer, c3, 0-2).   recepcion(fer_c3, servidor, utc_servidor, 127800).
pronostico(fer_c4, fer, c4, 3-1).   recepcion(fer_c4, servidor, utc_servidor, 127800).

% Semifinal s1 (programada 14:00:00, arranco 13:59:30): la oleada del silbatazo.
pronostico(ana_s1, ana, s1, 1-2).
recepcion(ana_s1, servidor, utc_servidor, 478800).          % 13:00:00
recepcion(ana_s1, dispositivo, telefono_ana, 478790).
pronostico(carla_s1, carla, s1, 1-1).
recepcion(carla_s1, servidor, utc_servidor, 482280).        % 13:58:00
pronostico(elena_s1, elena, s1, 0-1).
recepcion(elena_s1, servidor, utc_servidor, 482365).        % 13:59:25, 5 s antes del inicio real
recepcion(elena_s1, dispositivo, telefono_elena, 482360).
pronostico(beto_s1, beto, s1, 2-1).
recepcion(beto_s1, servidor, utc_servidor, 482385).         % 13:59:45, despues del inicio real
recepcion(beto_s1, dispositivo, telefono_beto, 482350).     % su telefono dice 13:59:10
pronostico(diego_s1, diego, s1, 0-0).
recepcion(diego_s1, servidor, utc_servidor, 482410).        % 14:00:10
recepcion(diego_s1, dispositivo, telefono_diego, 482390).
pronostico(fer_s1, fer, s1, 0-2).
recepcion(fer_s1, dispositivo, telefono_fer, 482340).       % solo la hora del telefono (sin acuse del servidor)

% Semifinal s2 (aun no empieza)
pronostico(ana_s2, ana, s2, 2-0).
recepcion(ana_s2, servidor, utc_servidor, 482500).

% ---------------------------------------------------------------- pronosticos especiales
% pronostico_especial(Participante, Tipo, Valor): campeon | goleador
pronostico_especial(ana,   campeon, argentina). pronostico_especial(ana,   goleador, messi).
pronostico_especial(beto,  campeon, brasil).    pronostico_especial(beto,  goleador, vinicius).
pronostico_especial(carla, campeon, francia).   pronostico_especial(carla, goleador, mbappe).
pronostico_especial(diego, campeon, portugal).  pronostico_especial(diego, goleador, mbappe).
pronostico_especial(elena, campeon, mexico).    pronostico_especial(elena, goleador, gimenez).
pronostico_especial(fer,   campeon, argentina). pronostico_especial(fer,   goleador, messi).
