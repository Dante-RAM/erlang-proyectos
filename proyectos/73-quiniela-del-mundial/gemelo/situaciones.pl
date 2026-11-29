:- encoding(utf8).
% Reportes de las cinco situaciones y de las cinco preguntas de "Por que no basta un script".
% Solo consultan las reglas de reglas.pl (decide/3, ranking/3, alcance/2, con_hipotesis/2...):
% ningun reporte tiene una regla propia. El resultado es un dict listo para JSON que la
% interfaz solo pinta.
%
% Forma: _{id, titulo, pregunta, resumen, bloques:[_{titulo, nota, filas:[_{sujeto, decision,
%          clase, explicacion}]}]}   clase: ok | mal | duda | info (solo para el color).

:- ensure_loaded(reglas).
:- discontiguous situacion_reporte/2, pregunta_reporte/2.

fila(Sujeto, Decision, Clase, Explicacion,
     _{sujeto: Sujeto, decision: Decision, clase: Clase, explicacion: Explicacion}).

bloque(Titulo, Nota, Filas, _{titulo: Titulo, nota: Nota, filas: Filas}).

clase_decision(aceptado, ok).
clase_decision(rechazado, mal).
clase_decision(no_se_sabe, duda).
clase_decision(puede, ok).
clase_decision(depende, duda).
clase_decision(ya_no_puede, mal).

decision_txt(aceptado, "Aceptado").
decision_txt(rechazado, "Rechazado").
decision_txt(no_se_sabe, "No se sabe").
decision_txt(puede, "Puede").
decision_txt(depende, "Depende").
decision_txt(ya_no_puede, "Ya no puede").

% ---------------------------------------------------------------- situacion 1
situacion_reporte(1, R) :-
    findall(F, ( member(P, [s1, s2]), pronostico(Id, U, P, _),
                 decide(pronostico(Id), D, E),
                 nombre(U, NU), txt("~w · ~w (~w)", [NU, P, Id], S),
                 decision_txt(D, DT), clase_decision(D, C),
                 fila(S, DT, C, E, F) ),
            Filas),
    contar(Filas, "Aceptado", NA), contar(Filas, "Rechazado", NR), contar(Filas, "No se sabe", NS),
    inicio_programado(s1, Tp), inicio_real(s1, Ti), hora(Tp, HTp), hora(Ti, HTi),
    txt("Semifinal s1 programada a las ~w; arrancó a las ~w. Reloj oficial: el del servidor; bloqueo: el inicio real.", [HTp, HTi], Nota),
    txt("~w aceptados, ~w rechazados y ~w «no se sabe». Beto envió antes según su teléfono, pero el servidor lo recibió después del inicio real: se rechaza.", [NA, NR, NS], Res),
    bloque("Pronósticos que llegaron con el silbatazo", Nota, Filas, B),
    R = _{id: 1, titulo: "El pronóstico que llegó con el silbatazo",
          pregunta: "¿Cada pronóstico quedó dentro o fuera del bloqueo, con qué reloj y qué falta para decidir?",
          resumen: Res, bloques: [B]}.

contar(Filas, D, N) :- aggregate_all(count, ( member(F, Filas), get_dict(decision, F, D) ), N).

% ---------------------------------------------------------------- situacion 2
situacion_reporte(2, R) :-
    findall(F, ( member(U, [ana, elena, beto]), member(Q, [oficina, prepa]),
                 decide(puntos(U, Q, c2), pts(N), E),
                 nombre(U, NU), nombre(Q, NQ), txt("~w · ~w", [NU, NQ], S),
                 txt("~w pts", [N], DT), ( N > 0 -> C = ok ; C = mal ),
                 fila(S, DT, C, E, F) ),
            Filas),
    findall(F, ( member(Q, [oficina, prepa]), nombre(Q, NQ),
                 regla(Q, marcador_cuenta, MC), regla(Q, penales_definen_ganador, PD),
                 regla(Q, bono_fase(cuartos), BF), regla(Q, exacto, Ex), regla(Q, ganador, Ga),
                 marcador(c2, Q, 999999999, conocido(M)), marcador_txt(M, MT),
                 resultado(c2, Q, 999999999, Rr),
                 txt("marcador_cuenta = ~w; penales_definen_ganador = ~w", [MC, PD], E1),
                 txt("exacto = ~w, ganador o empate = ~w, bono de cuartos = +~w", [Ex, Ga, BF], E2),
                 txt("Para esta quiniela c2 terminó ~w y el resultado es: ~w.", [MT, Rr], E3),
                 fila(NQ, MT, info, [E1, E2, E3], F) ),
            Reg),
    bloque("Puntos del partido c2 (Argentina vs Brasil) por quiniela", "1-1 a los 90', 2-2 tras el tiempo extra y Argentina gana 4-3 en penales.", Filas, B1),
    bloque("Qué significa «terminó» en cada reglamento", "El reglamento es un dato (regla_quiniela/3); las reglas de puntos son las mismas para las dos.", Reg, B2),
    R = _{id: 2, titulo: "Mismo partido, dos quinielas, puntos distintos",
          pregunta: "¿Cuántos puntos tiene cada quien por c2 en cada quiniela y por qué el mismo pronóstico vale distinto?",
          resumen: "Ana (1-1) clava el marcador de los 90' y gana 5 en la oficina, pero 0 en la prepa, donde cuenta el 2-2 y el ganador es quien avanzó en penales. Elena (2-2) es al revés: 3 en la oficina (acertó el empate) y 3 en la prepa (marcador exacto).",
          bloques: [B1, B2]}.

% ---------------------------------------------------------------- situacion 3
situacion_reporte(3, R) :-
    findall(F, ( member(Q, [oficial, oficina, prepa]),
                 decide(marcador(c4, Q), conocido(M), E), marcador_txt(M, MT),
                 ( Q == oficial -> S = "Registro oficial" ; nombre(Q, S) ),
                 fila(S, MT, ok, E, F) ),
            FM),
    findall(F, ( resultado_fuente(c4, Fu, M, T), marcador_txt(M, MT), hora(T, HT),
                 txt("Publicado a las ~w.", [HT], E1),
                 ( ahora(A), marcador(c4, oficial, A, conocido(MO)), M \== MO, T > 236940
                 -> C = mal, txt("Desactualizada: el registro oficial dice ~w.", [MO], E2), Ex = [E1, E2]
                 ;  C = info, Ex = [E1] ),
                 txt("Fuente ~w", [Fu], S), fila(S, MT, C, Ex, F) ),
            FF),
    findall(B, ( member(Q, [oficina, prepa]), bloque_publicado(Q, B) ), BP),
    bloque_hipotesis_silbatazo(BH),
    bloque_hipotesis_sin_registro(BS),
    bloque("Marcador vigente de c4 (España vs Portugal)", "El 2-1 de Yamal (min 72) se anuló por VAR en el min 77; el ranking se había publicado en el min 75.", FM, B1),
    bloque("Lo que publicó cada fuente externa", "Los datos externos llegan con retraso y pueden ser inconsistentes.", FF, B2),
    append([[B1, B2], BP, [BH, BS]], Bloques),
    R = _{id: 3, titulo: "El gol que dejó de existir",
          pregunta: "¿Cuál es el marcador vigente, a quién le cambian puntos y lugar, y qué parte de lo publicado quedó mal?",
          resumen: "La oficina felicitó a Elena como líder, pero con el gol anulado la líder de ese mismo minuto era Ana. Los afectados no son solo quienes pierden puntos: Ana sube al primer lugar sin ganar un punto. Sin registro oficial y con las APIs contradiciéndose, el marcador es «no se sabe».",
          bloques: Bloques}.

bloque_publicado(Q, B) :-
    comparacion_publicado(Q, Antes, Corr),
    afectados(Antes, Corr, Afs),
    findall(F, ( member(af(U, PA, PtsA, PD, PtsD), Afs), nombre(U, NU),
                 Dp is PtsD - PtsA,
                 txt("Publicado: lugar ~w con ~w pts.", [PA, PtsA], E1),
                 txt("Corregido (mismo minuto, sin el gol anulado): lugar ~w con ~w pts.", [PD, PtsD], E2),
                 ( PD < PA -> C = ok, Mov = "sube" ; PD > PA -> C = mal, Mov = "baja" ; C = info, Mov = "mismo lugar" ),
                 txt("~w pts · ~w", [Dp, Mov], DT),
                 fila(NU, DT, C, [E1, E2], F) ),
            Filas),
    nombre(Q, NQ),
    Antes = [fila(_, L1, _, _) | _], Corr = [fila(_, L2, _, _) | _],
    nombre(L1, N1), nombre(L2, N2),
    (   L1 == L2
    ->  txt("El líder publicado (~w) sigue siendo el líder.", [N1], Nota)
    ;   txt("Quedó mal lo publicado: se felicitó a ~w como líder, pero el líder corregido es ~w.", [N1, N2], Nota)
    ),
    txt("~w: ranking publicado vs corregido (afectados)", [NQ], Ti),
    bloque(Ti, Nota, Filas, B).

% Hipotesis: la anulacion llega despues del silbatazo final. Cada reglamento decide si aplica.
bloque_hipotesis_silbatazo(B) :-
    Gol = evento(c4, anulacion_var, gol(235620), 235920),
    Tarde = evento(c4, anulacion_var, gol(235620), 237100),
    findall(F, ( member(Q, [oficina, prepa]), nombre(Q, NQ),
                 con_hipotesis([quitar(Gol), agregar(Tarde)],
                               ( decide(marcador(c4, Q), conocido(MH), EH),
                                 ahora(A), ranking(Q, A, RH) )),
                 marcador(c4, Q, 999999999, conocido(MR)),
                 ranking(Q, A, RR),
                 afectados(RR, RH, Afs), length(Afs, NAf),
                 marcador_txt(MH, MHT), marcador_txt(MR, MRT),
                 regla(Q, var_tras_final, VA),
                 txt("Reglamento: var_tras_final = ~w.", [VA], E0),
                 txt("Marcador real ~w → en la hipótesis ~w; ~w participantes cambiarían de puntos o lugar en el ranking de hoy.", [MRT, MHT, NAf], E1),
                 append([E0, E1], EH, Ex),
                 fila(NQ, MHT, info, Ex, F) ),
            Filas),
    bloque("Hipótesis: ¿y si la anulación llegara tras el silbatazo final?", "Se evalúa con los hechos cambiados y se restauran al terminar (con_hipotesis/2).", Filas, B).

% Hipotesis: sin el registro oficial, solo quedan las dos APIs y se contradicen.
bloque_hipotesis_sin_registro(B) :-
    con_hipotesis([quitar(registro_oficial(c4))],
                  ( decide(marcador(c4, oficial), D, E),
                    ahora(A), puntos_partido(ana, oficina, c4, A, PA) )),
    ( D == no_se_sabe -> DT = "No se sabe" ; D = conocido(M), marcador_txt(M, DT) ),
    ( PA = no_se_sabe(_) -> E2 = "Los puntos de c4 también quedan en «no se sabe» (no se reparten con un marcador dudoso)." ; E2 = "" ),
    append(E, [E2], Ex),
    fila("Sin registro oficial", DT, duda, Ex, F),
    bloque("Hipótesis: ¿y si no hubiera registro oficial de c4?", "Con fuentes contradictorias y sin criterio para elegir, el marcador no es uno de los dos.", [F], B).

% ---------------------------------------------------------------- situacion 4
situacion_reporte(4, R) :-
    H = 236940,
    findall(B, ( member(Q, [oficina, prepa]), bloque_desempate(Q, H, B) ), Bs),
    R = _{id: 4, titulo: "Tres empatados en el tercer lugar",
          pregunta: "¿Qué lugar tiene cada quien al cierre de la jornada, qué criterio rompió el empate y es definitivo o provisional?",
          resumen: "Beto, Carla y Diego empatan en puntos en las dos quinielas. En la oficina (más exactos, luego quien envió primero) Beto queda tercero y Carla y Diego siguen empatados: ningún criterio los separa y se reporta como empate. En la prepa (menor error de goles) quedan Carla 3.º, Diego 4.º y Beto 5.º. Las dos son correctas, y todo es provisional porque faltan las semifinales y la final.",
          bloques: Bs}.

bloque_desempate(Q, H, B) :-
    ranking(Q, H, Filas), estado_ranking(H, Est), regla(Q, lugares_premiados, Prem),
    findall(F, ( member(fila(Pos, U, Pts, Mot), Filas), nombre(U, NU),
                 motivo_txt(Mot, Q, E1),
                 txt("~w pts.", [Pts], E0),
                 ( Est == provisional -> E2 = "Provisional: aún faltan partidos por jugarse." ; E2 = "Definitivo." ),
                 ( Mot == empate_sin_romper -> C = duda ; Pos =< Prem -> C = ok ; C = info ),
                 txt("Lugar ~w", [Pos], DT),
                 fila(NU, DT, C, [E0, E1, E2], F) ),
            FF),
    nombre(Q, NQ), regla(Q, desempate, Cs),
    txt("~w · cierre de la jornada de cuartos", [NQ], Ti),
    txt("Criterios en orden: ~w. Reconoce hasta el lugar ~w.", [Cs, Prem], Nota),
    bloque(Ti, Nota, FF, B).

% ---------------------------------------------------------------- situacion 5
situacion_reporte(5, R) :-
    findall(B, ( member(Q, [oficina, prepa]), bloque_puede_ganar(Q, B) ), Bs),
    findall(F, ( member(U, [fer, diego, beto]),
                 que_tendria_que_pasar(U, oficina, Cs), nombre(U, NU),
                 decide(puede_ganar(U, oficina), D, _), decision_txt(D, DT), clase_decision(D, C),
                 txt("~w (oficina)", [NU], S), fila(S, DT, C, Cs, F) ),
            FI),
    bloque("La pregunta al revés: ¿qué tendría que pasar para llegar al primer lugar?", "Mismas reglas, consulta inversa (que_tendria_que_pasar/3).", FI, BI),
    append(Bs, [BI], Bloques),
    R = _{id: 5, titulo: "¿Todavía puede ganar?",
          pregunta: "Quedan las semifinales y la final: ¿quién puede, quién ya no y quién depende de algo que aún no se sabe?",
          resumen: "En la oficina, Beto ya no puede: su pronóstico de la semifinal se rechazó y su campeón (Brasil) y su goleador ya son imposibles. Diego y Fer «dependen»: solo alcanzan a Ana si se dan bonos que aún no se deciden (campeón, goleador) o si se valida un pronóstico dudoso. Que un bono aún no exista es «depende», no «no».",
          bloques: Bloques}.

bloque_puede_ganar(Q, B) :-
    findall(F, ( miembro(U, Q), nombre(U, NU),
                 decide(puede_ganar(U, Q), D, E),
                 decision_txt(D, DT), clase_decision(D, C),
                 fila(NU, DT, C, E, F) ),
            FF),
    nombre(Q, NQ), lider(Q, L, PL), nombre(L, NL),
    txt("Líder actual: ~w con ~w pts seguros (solo partidos terminados).", [NL, PL], Nota),
    bloque(NQ, Nota, FF, B).

% ================================================================ las cinco preguntas
pregunta_reporte(1, R) :-
    decide(pronostico(ana_s1), D, E), decision_txt(D, DT), clase_decision(D, C),
    fila("Ana · semifinal s1", DT, C, E, F),
    R = _{id: 1, tipo: "decisión", pregunta: "¿Qué hago con el pronóstico de Ana en la semifinal?",
          consulta: "decide(pronostico(ana_s1), D, _).", filas: [F]}.
pregunta_reporte(2, R) :-
    decide(pronostico(beto_s1), D, E), decision_txt(D, DT), clase_decision(D, C),
    fila("Beto · semifinal s1", DT, C, E, F),
    R = _{id: 2, tipo: "explicación", pregunta: "¿Por qué rechazaste el pronóstico de Beto si su teléfono dice que llegó antes?",
          consulta: "decide(pronostico(beto_s1), _, Explicacion).", filas: [F]}.
pregunta_reporte(3, R) :-
    findall(F, ( miembro(U, oficina), decide(puede_ganar(U, oficina), D, E), D \== ya_no_puede,
                 nombre(U, NU), decision_txt(D, DT), clase_decision(D, C),
                 fila(NU, DT, C, E, F) ),
            Filas),
    R = _{id: 3, tipo: "todas las respuestas", pregunta: "¿Quiénes aún pueden ganar la quiniela de la oficina?",
          consulta: "findall(U, (miembro(U, oficina), decide(puede_ganar(U, oficina), D, _), D \\== ya_no_puede), Us).",
          filas: Filas}.
pregunta_reporte(4, R) :-
    que_tendria_que_pasar(beto, oficina, Cs),
    decide(puede_ganar(beto, oficina), D, E), decision_txt(D, DT), clase_decision(D, C),
    append(Cs, E, Ex),
    fila("Beto · oficina", DT, C, Ex, F),
    R = _{id: 4, tipo: "la pregunta al revés", pregunta: "¿Qué tendría que pasar para que Beto llegue al primer lugar?",
          consulta: "que_tendria_que_pasar(beto, oficina, Condiciones).", filas: [F]}.
pregunta_reporte(5, R) :-
    ahora(A),
    Hip = [agregar(evento(s1, anulacion_var, gol(482910), A))],
    decide(marcador(s1, oficial), conocido(M0), _), marcador_txt(M0, MT0),
    ranking(oficina, A, R0),
    con_hipotesis(Hip, ( decide(marcador(s1, oficial), conocido(M1), E1), ranking(oficina, A, R1),
                         findall(U-D, ( miembro(U, oficina), decide(puede_ganar(U, oficina), D, _) ), PG1) )),
    marcador_txt(M1, MT1),
    afectados(R0, R1, Afs),
    findall(F, ( member(af(U, PA, PtsA, PD, PtsD), Afs), nombre(U, NU),
                 txt("Ahora: lugar ~w con ~w pts (en vivo).", [PA, PtsA], X1),
                 txt("Con la anulación: lugar ~w con ~w pts.", [PD, PtsD], X2),
                 Dp is PtsD - PtsA, txt("~w pts", [Dp], DT),
                 ( Dp >= 0 -> C = ok ; C = mal ),
                 fila(NU, DT, C, [X1, X2], F) ),
            FA),
    findall(X, ( member(U-D, PG1), nombre(U, NU), decision_txt(D, DT), txt("~w: ~w", [NU, DT], X) ), XPG),
    txt("Marcador de s1: ~w → ~w", [MT0, MT1], Tm),
    fila("Semifinal s1", Tm, info, E1, F0),
    fila("¿Todavía puede ganar? (con la anulación)", "Oficina", info, XPG, FP),
    append([[F0], FA, [FP]], Filas),
    R = _{id: 5, tipo: "hipótesis", pregunta: "¿Qué pasaría si el VAR anula el último gol de la semifinal?",
          consulta: "con_hipotesis([agregar(evento(s1, anulacion_var, gol(482910), Ahora))], ...).",
          filas: Filas}.
