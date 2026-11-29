:- encoding(utf8).
% Reglas del gemelo digital de la quiniela (proyecto 73, extension Prolog).
%
% Contrato:
%   decide(+Entidad, -Decision, -Explicacion)   Explicacion: lista de textos que justifican.
%     Entidad = pronostico(Id)            Decision = aceptado | rechazado | no_se_sabe
%             = puntos(U, Q, Partido)     Decision = pts(N) | no_se_sabe | sin_pronostico | no_iniciado
%             = lugar(U, Q)               Decision = lugar(Pos, provisional|definitivo)
%             = puede_ganar(U, Q)         Decision = puede | depende | ya_no_puede
%             = marcador(Partido, Q)      Decision = conocido(L-V) | no_se_sabe | no_iniciado
%   situacion(?Entidad, ?Situacion, -Evidencia)  situaciones deducidas, consultables en
%     cualquier direccion (fuera_de_tiempo, dato_insuficiente, empate_provisional,
%     empate_sin_romper, sin_posibilidad_de_ganar, marcador_incierto, corregido_por_var).
%
% Toda condicion distingue tres resultados: se cumple, no se cumple, no se sabe.
% Ninguna regla usa el reloj del sistema: el "ahora" es el hecho ahora/1.

:- use_module(library(lists)).
:- use_module(library(aggregate)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- ensure_loaded(hechos).

:- thread_local conocimiento/1.
:- discontiguous decide/3.   % "lo que se sabe hasta": para comparar lo publicado con lo corregido

% ================================================================ supuestos del ejercicio
% Cuanto antes de lo programado puede arrancar un partido (supuesto, no viene del original).
supuesto(adelanto_maximo_inicio, 300).

% Reglamento: el de cada quiniela; "oficial" es el criterio neutral del torneo.
regla(Q, C, V) :- regla_quiniela(Q, C, V0), !, V = V0.
regla(_, C, V) :- regla_defecto(C, V).
regla_defecto(marcador_cuenta, con_prorroga).
regla_defecto(penales_definen_ganador, si).
regla_defecto(var_tras_final, aplica).
regla_defecto(exacto, 3).
regla_defecto(ganador, 1).
regla_defecto(bono_fase(_), 0).
regla_defecto(bono_campeon, 0).
regla_defecto(bono_goleador, 0).
regla_defecto(desempate, []).
regla_defecto(lugares_premiados, 3).

% ================================================================ utilidades de texto
txt(F, A, S) :- format(string(S), F, A).

hora(S, T) :-
    D is S // 86400, R is S mod 86400,
    H is R // 3600, M is (R mod 3600) // 60, Sg is R mod 60,
    format(string(T), "día ~w ~|~`0t~d~2+:~|~`0t~d~2+:~|~`0t~d~2+", [D, H, M, Sg]).

nombre(U, N) :- participante(U, N), !.
nombre(E, N) :- seleccion(E, N), !.
nombre(Q, N) :- quiniela(Q, N), !.
nombre(X, X).

marcador_txt(L-V, T) :- txt("~w-~w", [L, V], T).

partido_txt(P, T) :-
    partido(P, Fase, L0, V0),
    equipo_txt(L0, L), equipo_txt(V0, V),
    txt("~w (~w): ~w vs ~w", [P, Fase, L, V], T).

equipo_txt(E, T) :- equipo_real(E, R), !, nombre(R, T).
equipo_txt(ganador(P), T) :- !, txt("ganador de ~w", [P], T).
equipo_txt(E, T) :- nombre(E, T).

% ================================================================ estado de los partidos
inicio_real(P, T) :- evento(P, inicio, _, T).
fin_partido(P, T) :- evento(P, fin, _, T).

estado_en(P, Hasta, E) :-
    partido(P, _, _, _),
    (   fin_partido(P, T), T =< Hasta -> E0 = finalizado
    ;   inicio_real(P, T), T =< Hasta -> E0 = en_juego
    ;   E0 = programado
    ),
    E = E0.

estado_partido(P, E) :- ahora(A), estado_en(P, A, E).

equipo_real(E, E) :- atom(E), !.
equipo_real(ganador(P), E) :- ganador_partido(P, E).

lado(P, Eq, local)     :- partido(P, _, L, _), equipo_real(L, Eq), !.
lado(P, Eq, visitante) :- partido(P, _, _, V), equipo_real(V, Eq).

% ================================================================ marcador (situacion 3)
% marcador(P, Q, Hasta, Estado): Estado = conocido(L-V) | no_se_sabe(Motivo) | no_iniciado.
% Con registro oficial se cuentan los goles del registro; sin el, se consultan las fuentes
% externas y, si se contradicen sin criterio para elegir, el marcador es "no se sabe".
marcador(P, _, Hasta, no_iniciado) :- \+ (inicio_real(P, T), T =< Hasta), !.
marcador(P, Q, Hasta, conocido(L-V)) :-
    registro_oficial(P), !,
    goles_lado(P, Q, Hasta, local, L),
    goles_lado(P, Q, Hasta, visitante, V).
marcador(P, _, Hasta, E) :- marcador_fuentes(P, Hasta, E).

goles_lado(P, Q, Hasta, Lado, N) :-
    aggregate_all(count,
                  ( evento(P, gol, jugador(Eq, _), Tg), Tg =< Hasta,
                    lado(P, Eq, Lado), cuenta_gol(P, Q, Tg, Hasta) ),
                  N).

cuenta_gol(P, Q, Tg, Hasta) :-
    \+ anulado(P, Q, Tg, Hasta),
    (   regla(Q, marcador_cuenta, reglamentario)
    ->  \+ ( evento(P, tiempo_extra, _, Te), Tg > Te )
    ;   true
    ).

% Una anulacion cuenta si ya se conocia (por defecto, si ocurrio antes de Hasta) y si el
% reglamento la acepta cuando llega despues del silbatazo final.
anulado(P, Q, Tg, Hasta) :-
    ( conocimiento(C) -> true ; C = Hasta ),
    evento(P, anulacion_var, gol(Tg), Ta), Ta =< C,
    anulacion_valida(P, Q, Ta).

anulacion_valida(P, Q, Ta) :-
    (   fin_partido(P, Tf), Ta > Tf
    ->  regla(Q, var_tras_final, aplica)
    ;   true
    ).

marcador_fuentes(P, Hasta, E) :-
    findall(F, resultado_fuente(P, F, _, _), Fs0), sort(Fs0, Fs),
    findall(F-M-T, ( member(F, Fs), ultimo_reporte(P, F, Hasta, M, T) ), Rs),
    (   Rs == []
    ->  E = no_se_sabe(sin_datos)
    ;   findall(M, member(_-M-_, Rs), Ms), sort(Ms, [Unico])
    ->  E = conocido(Unico)
    ;   E = no_se_sabe(contradiccion(Rs))
    ).

ultimo_reporte(P, F, Hasta, M, T) :-
    aggregate_all(max(T0, M0), ( resultado_fuente(P, F, M0, T0), T0 =< Hasta ), max(T, M)).

sentido(L, V, local)     :- L > V, !.
sentido(L, V, visitante) :- L < V, !.
sentido(_, _, empate).

% resultado(P, Q, Hasta, R): local | visitante | empate, segun el reglamento de Q.
resultado(P, Q, Hasta, R) :-
    marcador(P, Q, Hasta, conocido(L-V)),
    sentido(L, V, R0),
    (   R0 == empate, regla(Q, penales_definen_ganador, si),
        evento(P, penales, tanda(A, B), Tp), Tp =< Hasta
    ->  sentido(A, B, R)
    ;   R = R0
    ).

ganador_partido(P, G) :-
    fin_partido(P, Tf),
    resultado(P, oficial, Tf, R), R \== empate,
    partido(P, _, L, V),
    (   R == local -> equipo_real(L, G) ; equipo_real(V, G) ).

eliminada(E) :-
    partido(P, Fase, _, _), Fase \== final,
    estado_partido(P, finalizado),
    lado(P, E, _),
    ganador_partido(P, G), G \== E.

goles_jugador(J, N) :-
    ahora(A),
    aggregate_all(count,
                  ( evento(P, gol, jugador(_, J), Tg), Tg =< A, cuenta_gol(P, oficial, Tg, A) ),
                  N).

% ================================================================ bloqueo (situacion 1)
% Regla escrita una vez para todos los pronosticos:
%  - El reloj oficial es el del servidor. La hora del dispositivo la declara quien mas gana
%    con ella; solo se le cree si va en su contra (si ya marca despues del inicio).
%  - La hora de bloqueo es el inicio REAL del partido; la programada solo sirve mientras el
%    partido no ha empezado.
decide(pronostico(Id), D, [Cab|Es]) :-
    pronostico(Id, U, P, M),
    nombre(U, NU), marcador_txt(M, MT), partido_txt(P, PT),
    txt("Pronóstico ~w de ~w para ~w: ~w.", [Id, NU, PT, MT], Cab),
    (   recepcion(Id, servidor, _, Ts)
    ->  veredicto_servidor(P, Ts, D, Es0),
        (   recepcion(Id, dispositivo, Reloj, Td)
        ->  hora(Td, HTd), Df is Td - Ts,
            txt("La hora de su dispositivo (~w, ~w, desfase ~w s) se ignora: el reloj oficial es el del servidor.",
                [Reloj, HTd, Df], Nota),
            append(Es0, [Nota], Es)
        ;   Es = Es0
        )
    ;   recepcion(Id, dispositivo, Reloj, Td)
    ->  veredicto_dispositivo(P, Reloj, Td, D, Es)
    ;   D = no_se_sabe,
        Es = ["No hay ningún registro de recepción.", "Falta: la hora en que lo recibió el servidor."]
    ).

veredicto_servidor(P, Ts, D, [E1, E2 | Es]) :-
    ahora(A), hora(Ts, HTs),
    txt("El servidor lo recibió a las ~w (reloj oficial).", [HTs], E1),
    inicio_programado(P, Tp), hora(Tp, HTp),
    (   inicio_real(P, Ti), Ti =< A
    ->  hora(Ti, HTi), Dif is Ti - Tp,
        (   Dif =:= 0
        ->  txt("El partido inició a las ~w, a la hora programada.", [HTi], E2)
        ;   Dif < 0
        ->  Ad is -Dif,
            txt("El partido inició a las ~w, ~w s ANTES de lo programado (~w): el bloqueo es el inicio real.", [HTi, Ad, HTp], E2)
        ;   txt("El partido inició a las ~w, ~w s después de lo programado (~w): el bloqueo es el inicio real.", [HTi, Dif, HTp], E2)
        ),
        (   Ts < Ti
        ->  D = aceptado, Ant is Ti - Ts,
            txt("Se cumple: llegó ~w s antes del inicio real.", [Ant], E3)
        ;   D = rechazado, Tar is Ts - Ti,
            txt("No se cumple: llegó ~w s después del inicio real; pasado el bloqueo nadie cambia su pronóstico.", [Tar], E3)
        ),
        Es = [E3]
    ;   A < Tp
    ->  D = aceptado,
        txt("El partido aún no inicia (programado a las ~w).", [HTp], E2),
        Es = ["Se cumple: se recibió antes de cualquier inicio posible; el bloqueo será el inicio real."]
    ;   supuesto(adelanto_maximo_inicio, Adel), Ts < Tp - Adel
    ->  D = aceptado,
        txt("Pasó la hora programada (~w) y aún no hay inicio registrado.", [HTp], E2),
        txt("Se cumple: llegó más de ~w s antes de lo programado, el máximo adelanto supuesto.", [Adel], E3),
        Es = [E3]
    ;   D = no_se_sabe,
        txt("Pasó la hora programada (~w) y no hay inicio real registrado.", [HTp], E2),
        Es = ["No se sabe: llegó cerca de la hora programada y el partido pudo empezar antes.",
              "Falta: la hora del inicio real del partido."]
    ).

veredicto_dispositivo(P, Reloj, Td, D, [E1 | Es]) :-
    ahora(A), hora(Td, HTd),
    txt("Solo hay la hora de su dispositivo (~w): ~w. No hay acuse del servidor.", [Reloj, HTd], E1),
    (   inicio_real(P, Ti), Ti =< A, Td >= Ti
    ->  D = rechazado, hora(Ti, HTi),
        txt("No se cumple: incluso su propio reloj marca después del inicio real (~w).", [HTi], E2),
        Es = [E2, "Se le cree a la hora del dispositivo solo cuando va en contra de quien la declara."]
    ;   D = no_se_sabe,
        Es = ["No se sabe: esa hora la declara quien más gana con ella; no es un reloj oficial.",
              "Falta: la hora en que lo recibió el servidor."]
    ).

% El pronostico que vale de un participante para un partido: el ultimo aceptado.
pronostico_vigente(U, P, PV) :-
    findall(Ts-Id-M,
            ( pronostico(Id, U, P, M), decide(pronostico(Id), aceptado, _),
              recepcion(Id, servidor, _, Ts) ),
            L),
    (   L \== []
    ->  max_member(_-Id1-M1, L), PV = valido(Id1, M1)
    ;   pronostico(Id2, U, P, _), decide(pronostico(Id2), no_se_sabe, _)
    ->  PV = no_se_sabe(Id2)
    ;   pronostico(Id3, U, P, _)
    ->  PV = rechazado(Id3)
    ;   PV = ninguno
    ).

% ================================================================ puntos (situacion 2)
% puntos_partido(U, Q, P, Hasta, R): R = pts(N, Desglose) | no_se_sabe(Motivo)
%                                       | sin_pronostico(Motivo) | no_iniciado
% Cadena: que marcador cuenta en Q -> que clase de acierto fue -> fase -> bono de fase.
puntos_partido(_, _, P, Hasta, no_iniciado) :- \+ (inicio_real(P, T), T =< Hasta), !.
puntos_partido(U, Q, P, Hasta, R) :-
    pronostico_vigente(U, P, PV),
    (   PV = valido(Id, Mp)
    ->  marcador(P, Q, Hasta, EM),
        (   EM = conocido(Mr)
        ->  calificar(Q, P, Hasta, Mp, Mr, N, Des), R = pts(N, Des.put(pronostico, Id))
        ;   R = no_se_sabe(marcador)
        )
    ;   PV = no_se_sabe(Id)
    ->  R = no_se_sabe(pronostico(Id))
    ;   PV = rechazado(Id)
    ->  R = sin_pronostico(rechazado(Id))
    ;   R = sin_pronostico(no_envio)
    ).

calificar(Q, P, Hasta, Lp-Vp, Lr-Vr, N, D) :-
    resultado(P, Q, Hasta, Rr),
    sentido(Lp, Vp, Rp),
    (   Lp-Vp == Lr-Vr -> regla(Q, exacto, B), Tipo = exacto
    ;   Rp == Rr       -> regla(Q, ganador, B), Tipo = ganador
    ;   B = 0, Tipo = fallo
    ),
    partido(P, Fase, _, _),
    (   B > 0 -> regla(Q, bono_fase(Fase), BF) ; BF = 0 ),
    N is B + BF,
    regla(Q, marcador_cuenta, Cuenta),
    D = _{tipo: Tipo, base: B, fase: Fase, bono_fase: BF, pronosticado: Lp-Vp,
          marcador_que_cuenta: Lr-Vr, cuenta: Cuenta, resultado: Rr}.

% Bonos especiales (campeon, goleador) solo cuando ya estan decididos (final jugada).
bono_especial(U, Q, Tipo, R) :-
    pronostico_especial(U, Tipo, Valor),
    (   Tipo == campeon -> regla(Q, bono_campeon, B) ; regla(Q, bono_goleador, B) ),
    estado_bono(Tipo, Valor, E),
    R = bono(Tipo, Valor, B, E).

% estado_bono: ganado | perdido | imposible(Motivo) | por_decidir
estado_bono(campeon, Eq, E) :-
    (   estado_partido(f1, finalizado), ganador_partido(f1, G)
    ->  ( G == Eq -> E = ganado ; E = perdido )
    ;   eliminada(Eq)
    ->  E = imposible(eliminada(Eq))
    ;   E = por_decidir
    ).
estado_bono(goleador, J, E) :-
    goles_jugador(J, NJ),
    (   estado_partido(f1, finalizado)
    ->  (   \+ ( evento(_, gol, jugador(_, Otro), _), Otro \== J,
                 goles_jugador(Otro, NO), NO > NJ )
        ->  E = ganado ; E = perdido )
    ;   evento(_, gol, jugador(Eq, J), _), eliminada(Eq),
        evento(_, gol, jugador(_, Otro), _), Otro \== J,
        goles_jugador(Otro, NO), NO > NJ
    ->  E = imposible(superado(J, NJ, Otro, NO))
    ;   jugador_seleccion(J, Eq2), eliminada(Eq2), NJ =:= 0
    ->  E = imposible(eliminada(Eq2))
    ;   E = por_decidir
    ).

jugador_seleccion(J, Eq) :- evento(_, gol, jugador(Eq, J), _), !.

puntos_total(U, Q, Hasta, Total, Detalle) :-
    findall(P-R, ( partido(P, _, _, _), puntos_partido(U, Q, P, Hasta, R), R \== no_iniciado ), Detalle),
    aggregate_all(sum(N), member(_-pts(N, _), Detalle), S0),
    aggregate_all(sum(B), ( bono_especial(U, Q, _, bono(_, _, B, ganado)) ), SB),
    Total is S0 + SB.

decide(puntos(U, Q, P), D, [Cab | Es]) :-
    ahora(A), nombre(U, NU), nombre(Q, NQ), partido_txt(P, PT),
    txt("~w en ~w, ~w.", [NU, NQ, PT], Cab),
    puntos_partido(U, Q, P, A, R),
    explicar_puntos(R, Q, D, Es).

explicar_puntos(no_iniciado, _, no_iniciado, ["El partido aún no inicia."]).
explicar_puntos(sin_pronostico(no_envio), _, sin_pronostico, ["No envió pronóstico: 0 puntos."]).
explicar_puntos(sin_pronostico(rechazado(Id)), _, sin_pronostico,
                [T]) :- txt("Su pronóstico ~w fue rechazado por el bloqueo: no cuenta.", [Id], T).
explicar_puntos(no_se_sabe(pronostico(Id)), _, no_se_sabe, [T, "Falta: la hora de recepción del servidor."]) :-
    txt("No se sabe si su pronóstico ~w vale.", [Id], T).
explicar_puntos(no_se_sabe(marcador), _, no_se_sabe, ["No se sabe el marcador vigente del partido."]).
explicar_puntos(pts(N, D), Q, pts(N), [E1, E2, E3, E4]) :-
    marcador_txt(D.pronosticado, MP), marcador_txt(D.marcador_que_cuenta, MR),
    (   D.cuenta == reglamentario -> Cu = "el de los 90 minutos (sin tiempo extra)"
    ;   Cu = "el final, con tiempo extra"
    ),
    txt("En esta quiniela cuenta el marcador ~w: ~w. Resultado que cuenta: ~w.", [Cu, MR, D.resultado], E1),
    (   D.tipo == exacto  -> txt("Pronosticó ~w: marcador exacto = ~w pts.", [MP, D.base], E2)
    ;   D.tipo == ganador -> txt("Pronosticó ~w: acertó ganador o empate = ~w pt.", [MP, D.base], E2)
    ;   txt("Pronosticó ~w: no acertó = 0 pts.", [MP], E2)
    ),
    txt("Bono de fase (~w): +~w.", [D.fase, D.bono_fase], E3),
    regla(Q, penales_definen_ganador, PD),
    txt("Total: ~w pts. (Reglamento: los penales definen ganador = ~w.)", [N, PD], E4).

% ================================================================ ranking y desempate (situacion 4)
% ranking(Q, Hasta, Filas): Filas = [fila(Pos, U, Pts, Motivo)], Motivo = por_puntos
%   | criterio(C, Valor) | empate_sin_romper. Posiciones de competencia (1, 2, 3, 3, 5).
ranking(Q, Hasta, Filas) :-
    findall(Pts-U, ( miembro(U, Q), puntos_total(U, Q, Hasta, Pts, _) ), Pares),
    sort(1, @>=, Pares, Ord),
    agrupar(Ord, Grupos),
    regla(Q, desempate, Crits),
    colocar(Grupos, 1, Q, Hasta, Crits, Filas).

agrupar([], []).
agrupar([K-X | R], [K-[X | Xs] | G]) :- tomar_iguales(K, R, Xs, Resto), agrupar(Resto, G).
tomar_iguales(K, [K1-X | R], [X | Xs], Resto) :- K1 == K, !, tomar_iguales(K, R, Xs, Resto).
tomar_iguales(_, R, [], R).

colocar([], _, _, _, _, []).
colocar([Pts-Us | G], Pos, Q, H, Cs, Filas) :-
    (   Us = [U] -> F0 = [fila(Pos, U, Pts, por_puntos)]
    ;   desempatar(Us, Cs, Q, H, Pos, Pts, F0)
    ),
    length(Us, N), Pos1 is Pos + N,
    colocar(G, Pos1, Q, H, Cs, F1),
    append(F0, F1, Filas).

desempatar(Us, [], _, _, Pos, Pts, Fs) :- !,
    findall(fila(Pos, U, Pts, empate_sin_romper), member(U, Us), Fs).
desempatar(Us, [C | Cs], Q, H, Pos, Pts, Fs) :-
    findall(V-U, ( member(U, Us), valor_criterio(C, U, Q, H, V) ), VUs),
    sort(1, @>=, VUs, Ord), agrupar(Ord, Sub),
    (   Sub = [_]
    ->  desempatar(Us, Cs, Q, H, Pos, Pts, Fs)
    ;   colocar_sub(Sub, Pos, C, Cs, Q, H, Pts, Fs)
    ).

colocar_sub([], _, _, _, _, _, _, []).
colocar_sub([V-Us | R], Pos, C, Cs, Q, H, Pts, Fs) :-
    (   Us = [U] -> F0 = [fila(Pos, U, Pts, criterio(C, V))]
    ;   desempatar(Us, Cs, Q, H, Pos, Pts, F0)
    ),
    length(Us, N), Pos1 is Pos + N,
    colocar_sub(R, Pos1, C, Cs, Q, H, Pts, F1),
    append(F0, F1, Fs).

% Criterios de desempate (mayor valor = mejor lugar).
valor_criterio(mas_exactos, U, Q, H, N) :-
    puntos_total(U, Q, H, _, Det),
    aggregate_all(count, ( member(_-pts(_, D), Det), get_dict(tipo, D, exacto) ), N).
valor_criterio(menor_error_goles, U, Q, H, V) :-
    puntos_total(U, Q, H, _, Det),
    aggregate_all(sum(E),
                  ( member(_-pts(_, D), Det),
                    get_dict(pronosticado, D, Lp-Vp), get_dict(marcador_que_cuenta, D, Lr-Vr),
                    E is abs(Lp - Lr) + abs(Vp - Vr) ),
                  S),
    V is -S.
valor_criterio(envio_mas_temprano, U, Q, H, V) :-
    puntos_total(U, Q, H, _, Det),
    aggregate_all(max(T),
                  ( member(_-pts(_, D), Det), get_dict(pronostico, D, Id), recepcion(Id, servidor, _, T) ),
                  Max),
    (   Max == -inf -> V = -1.0Inf ; V is -Max ).

criterio_txt(mas_exactos, V, T) :- txt("más marcadores exactos (~w)", [V], T).
criterio_txt(menor_error_goles, V, T) :- E is -V, txt("menor error de goles acumulado (~w)", [E], T).
criterio_txt(envio_mas_temprano, V, T) :- Tm is -V, hora(Tm, H), txt("envió primero su último pronóstico (~w)", [H], T).

estado_ranking(Hasta, provisional) :- partido(P, _, _, _), \+ estado_en(P, Hasta, finalizado), !.
estado_ranking(_, definitivo).

decide(lugar(U, Q), lugar(Pos, Estado), [E1, E2, E3]) :-
    ahora(A), ranking(Q, A, Filas),
    memberchk(fila(Pos, U, Pts, Motivo), Filas),
    estado_ranking(A, Estado),
    nombre(U, NU), nombre(Q, NQ),
    txt("~w va en el lugar ~w de ~w con ~w pts.", [NU, Pos, NQ, Pts], E1),
    motivo_txt(Motivo, Q, E2),
    (   Estado == provisional
    ->  E3 = "Provisional: aún faltan partidos por jugarse."
    ;   E3 = "Definitivo: ya no faltan partidos."
    ).

motivo_txt(por_puntos, _, "Su lugar lo deciden los puntos (sin empate).").
motivo_txt(criterio(C, V), Q, T) :-
    criterio_txt(C, V, CT), regla(Q, desempate, Cs),
    txt("Empatado en puntos; el criterio decisivo fue: ~w. Orden de criterios de esta quiniela: ~w.", [CT, Cs], T).
motivo_txt(empate_sin_romper, Q, T) :-
    regla(Q, desempate, Cs),
    txt("Empate que ningún criterio rompe (~w): se reporta como empate, sin inventar un orden.", [Cs], T).

% ================================================================ ¿todavia puede ganar? (situacion 5)
% Puntos actuales = solo partidos finalizados (lo seguro). Lo que falta por jugarse se
% separa en "seguro alcanzable" y "aun no se sabe" (bonos sin decidir, pronosticos dudosos).
alcance(U, Q, a(Actual, Seguro, Total, Partes)) :-
    ahora(A),
    findall(P, ( partido(P, _, _, _), estado_partido(P, finalizado) ), Fin),
    findall(N, ( member(P, Fin), puntos_partido(U, Q, P, A, pts(N, _)) ), Ns),
    sum_list(Ns, Actual),
    findall(Parte, parte_pendiente(U, Q, Parte), Partes),
    aggregate_all(sum(M), member(parte(_, seguro, M, _), Partes), S),
    aggregate_all(sum(M), member(parte(_, depende, M, _), Partes), D),
    Seguro is Actual + S, Total is Seguro + D.

% parte(Que, seguro|depende|imposible, MaxPuntos, Texto)
parte_pendiente(U, Q, parte(partido(P), Clase, M, T)) :-
    partido(P, Fase, _, _), \+ estado_partido(P, finalizado),
    regla(Q, exacto, Ex), regla(Q, bono_fase(Fase), BF), Max is Ex + BF,
    partido_txt(P, PT),
    (   estado_partido(P, en_juego)
    ->  pronostico_vigente(U, P, PV),
        (   PV = valido(_, Mp)
        ->  Clase = seguro, M = Max, marcador_txt(Mp, MT),
            txt("~w: su pronóstico ~w ya está fijado (hasta ~w pts).", [PT, MT, Max], T)
        ;   PV = no_se_sabe(Id)
        ->  Clase = depende, M = Max,
            txt("~w: no se sabe si su pronóstico ~w vale (hasta ~w pts si vale).", [PT, Id, Max], T)
        ;   Clase = imposible, M = 0,
            txt("~w: ya empezó y no tiene pronóstico válido: 0 pts.", [PT], T)
        )
    ;   Clase = seguro, M = Max,
        txt("~w: aún puede pronosticar (hasta ~w pts).", [PT, Max], T)
    ).
parte_pendiente(U, Q, parte(bono(Tipo, V), Clase, M, T)) :-
    bono_especial(U, Q, Tipo, bono(Tipo, V, B, E)),
    nombre(V, NV),
    (   E = por_decidir
    ->  Clase = depende, M = B,
        txt("Bono ~w (~w): aún no se decide (+~w si se da).", [Tipo, NV, B], T)
    ;   E = imposible(Mot)
    ->  Clase = imposible, M = 0, motivo_bono(Mot, MT),
        txt("Bono ~w (~w): ya es imposible, ~w.", [Tipo, NV, MT], T)
    ;   fail
    ).

motivo_bono(eliminada(Eq), T) :- nombre(Eq, N), txt("~w está eliminada", [N], T).
motivo_bono(superado(J, NJ, O, NO), T) :-
    txt("~w quedó con ~w gol(es) y su selección está eliminada; ~w ya lleva ~w", [J, NJ, O, NO], T).

lider(Q, Lider, Pts) :-
    findall(P-U, ( miembro(U, Q), alcance(U, Q, a(P, _, _, _)) ), L),
    max_member(Pts-Lider, L).

decide(puede_ganar(U, Q), D, [E1, E2 | Es]) :-
    alcance(U, Q, a(Actual, Seguro, Total, Partes)),
    lider(Q, L, PL), nombre(U, NU), nombre(L, NL),
    txt("~w tiene ~w pts seguros; el líder (~w) tiene ~w.", [NU, Actual, NL, PL], E1),
    txt("Máximo alcanzable: ~w pts con lo que sí depende de ella/él; ~w si además se da lo que aún no se sabe.", [Seguro, Total], E2),
    findall(T, member(parte(_, _, _, T), Partes), Ts),
    (   Actual >= PL -> D = puede, Fin = "Puede: va primero (o empatado en el primer lugar)."
    ;   Seguro >= PL -> D = puede, txt("Puede: con lo que depende de ella/él alcanza ~w ≥ ~w.", [Seguro, PL], Fin)
    ;   Total >= PL  -> D = depende, txt("Depende: solo alcanza ~w ≥ ~w si se dan cosas que aún no se saben.", [Total, PL], Fin)
    ;   D = ya_no_puede, txt("Ya no puede: aun con todo a favor llega a ~w < ~w.", [Total, PL], Fin)
    ),
    append(Ts, [Fin], Es).

% La pregunta al reves: que tendria que pasar para que U llegue al primer lugar.
que_tendria_que_pasar(U, Q, Conds) :-
    alcance(U, Q, a(Actual, _, Total, Partes)),
    lider(Q, L, PL),
    (   Actual >= PL
    ->  Conds = ["Nada: ya va primero."]
    ;   Total < PL
    ->  txt("Nada lo logra: su máximo posible es ~w y el líder ya tiene ~w.", [Total, PL], C),
        Conds = [C]
    ;   findall(C, condicion_parte(Partes, C), Cs),
        Margen is Total - PL, nombre(L, NL),
        txt("Que ~w no sume más de ~w pts en lo que falta.", [NL, Margen], CL),
        append(Cs, [CL], Conds)
    ).

condicion_parte(Partes, C) :-
    member(parte(Que, Clase, M, _), Partes), Clase \== imposible, M > 0,
    (   Que = partido(P)
    ->  partido_txt(P, PT),
        (   Clase == depende
        ->  txt("Que su pronóstico de ~w resulte válido (falta la hora del servidor) y sea marcador exacto (+~w).", [PT, M], C)
        ;   txt("Acertar el marcador exacto de ~w (+~w).", [PT, M], C)
        )
    ;   Que = bono(campeon, Eq) -> nombre(Eq, N), txt("Que ~w sea campeón (+~w).", [N, M], C)
    ;   Que = bono(goleador, J) -> txt("Que ~w sea el máximo goleador (+~w).", [J, M], C)
    ).

% ================================================================ marcador vigente como decision
decide(marcador(P, Q), D, [Cab | Es]) :-
    ahora(A), partido_txt(P, PT), nombre(Q, NQ),
    txt("Marcador vigente de ~w para ~w.", [PT, NQ], Cab),
    marcador(P, Q, A, E),
    (   E = conocido(M)
    ->  D = conocido(M), marcador_txt(M, MT),
        (   registro_oficial(P)
        ->  txt("~w según el registro oficial de eventos del partido.", [MT], E1)
        ;   txt("~w: todas las fuentes externas coinciden.", [MT], E1)
        ),
        findall(T, nota_var(P, Q, T), Vs),
        Es = [E1 | Vs]
    ;   E = no_iniciado
    ->  D = no_iniciado, Es = ["El partido aún no inicia."]
    ;   E = no_se_sabe(contradiccion(Rs))
    ->  D = no_se_sabe,
        findall(T, ( member(F-M-Tm, Rs), marcador_txt(M, MT), hora(Tm, HT),
                     txt("~w reporta ~w (~w).", [F, MT, HT], T) ), Ts),
        append(["No hay registro oficial y las fuentes externas se contradicen.",
                "Sin criterio para elegir, el marcador es «no se sabe» (no uno de los dos)." | Ts],
               ["Falta: el registro oficial o que las fuentes coincidan."], Es)
    ;   D = no_se_sabe, Es = ["No hay registro oficial ni reportes de fuentes externas."]
    ).

nota_var(P, Q, T) :-
    evento(P, anulacion_var, gol(Tg), Ta),
    evento(P, gol, jugador(Eq, J), Tg),
    nombre(Eq, NE), hora(Tg, HG), hora(Ta, HA),
    (   anulacion_valida(P, Q, Ta)
    ->  txt("El gol de ~w (~w, ~w) fue anulado por el VAR a las ~w: no cuenta.", [J, NE, HG, HA], T)
    ;   txt("El VAR anuló el gol de ~w (~w) a las ~w, después del silbatazo final: este reglamento no aplica la anulación.", [J, NE, HA], T)
    ).

% ================================================================ hipotesis
% con_hipotesis(+Cambios, :Meta): evalua Meta con los hechos cambiados y los restaura.
% Cambios: lista de quitar(Hecho) | agregar(Hecho).
:- meta_predicate con_hipotesis(+, 0).
con_hipotesis(Cambios, Meta) :-
    with_mutex(gemelo_hipotesis,
               setup_call_cleanup(aplicar(Cambios), once(Meta), deshacer(Cambios))).

aplicar([]).
aplicar([quitar(H) | R]) :- retract(H), aplicar(R).
aplicar([agregar(H) | R]) :- assertz(H), aplicar(R).

deshacer(Cs) :- reverse(Cs, Rs), maplist(deshacer1, Rs).
deshacer1(quitar(H)) :- assertz(H).
deshacer1(agregar(H)) :- retract(H).

% Evalua Meta como si en el instante Hasta ya se supiera todo lo ocurrido hasta Conoc.
con_conocimiento(Conoc, Meta) :-
    setup_call_cleanup(asserta(conocimiento(Conoc)), once(Meta), retractall(conocimiento(_))).

% ================================================================ correccion del VAR (situacion 3)
% Compara el ranking publicado con el mismo ranking corregido (lo que hoy se sabe de ese
% minuto) y con el cierre de la jornada. Los afectados son quienes cambian de puntos o lugar,
% en cualquier sentido.
comparacion_publicado(Q, Antes, Corregido) :-
    ranking_publicado(Q, Tp), ahora(A),
    ranking(Q, Tp, Antes),
    con_conocimiento(A, ranking(Q, Tp, Corregido)).

afectados(Antes, Despues, Afectados) :-
    findall(af(U, PA, PtsA, PD, PtsD),
            ( member(fila(PA, U, PtsA, _), Antes),
              member(fila(PD, U, PtsD, _), Despues),
              ( PA =\= PD -> true ; PtsA =\= PtsD ) ),
            Afectados).

% ================================================================ situaciones deducidas
situacion(pronostico(Id), fuera_de_tiempo, E) :-
    pronostico(Id, _, _, _), decide(pronostico(Id), rechazado, E).
situacion(pronostico(Id), dato_insuficiente, E) :-
    pronostico(Id, _, _, _), decide(pronostico(Id), no_se_sabe, E).
situacion(participante(U, Q), empate_provisional, E) :-
    miembro(U, Q), ahora(A), estado_ranking(A, provisional),
    ranking(Q, A, Fs), memberchk(fila(Pos, U, Pts, _), Fs),
    once(( member(fila(_, O, Pts, _), Fs), O \== U )),
    decide(lugar(U, Q), lugar(Pos, _), E).
situacion(participante(U, Q), empate_sin_romper, E) :-
    miembro(U, Q), ahora(A), ranking(Q, A, Fs),
    memberchk(fila(_, U, _, empate_sin_romper), Fs),
    decide(lugar(U, Q), _, E).
situacion(participante(U, Q), sin_posibilidad_de_ganar, E) :-
    miembro(U, Q), decide(puede_ganar(U, Q), ya_no_puede, E).
situacion(partido(P), marcador_incierto, E) :-
    partido(P, _, _, _), decide(marcador(P, oficial), no_se_sabe, E).
situacion(partido(P), corregido_por_var, E) :-
    partido(P, _, _, _), evento(P, anulacion_var, _, _),
    decide(marcador(P, oficial), _, E).
