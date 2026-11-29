:- encoding(utf8).
% Reportes de las cinco situaciones y de las cinco preguntas de "Por que no basta un script".
% Solo consultan las reglas de reglas.pl (decide/3, ranking/3, alcance/2, con_hipotesis/2...):
% ningun reporte tiene una regla propia. El resultado es un dict listo para JSON que la
% interfaz solo pinta.
%
% Forma: _{id, titulo, pregunta, resumen, bloques:[_{titulo, nota, filas:[_{sujeto, decision,
%          clase, explicacion}]}]}   clase: ok | mal | duda | info (solo para el color).

:- ensure_loaded(reglas).
:- discontiguous situacion_reporte/2, situacion_reporte/3, pregunta_reporte/2, reporte/3, cambios_situacion/3.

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

% ================================================================ situaciones ejecutables
% situacion_reporte(+N, +Params, -Reporte). Params es un dict con lo que el usuario eligio
% en la pagina; cada situacion arma una lista de cambios a los hechos, ejecuta las reglas
% dentro de con_hipotesis/2 (los hechos se restauran al terminar) y construye la conclusion
% a partir de lo que respondieron las reglas: no hay conclusiones escritas a mano.
situacion_reporte(N, R) :- situacion_reporte(N, _{}, R).

situacion_reporte(N, Params, R) :-
    integer(N), between(1, 5, N),
    cambios_situacion(N, Params, Cambios),
    get_time(T0),
    con_hipotesis(Cambios, reporte(N, Params, R0)),
    get_time(T1),
    Ms is round((T1 - T0) * 10000) / 10,
    neto(Cambios, Netos), maplist(cambio_txt, Netos, CT),
    consulta_situacion(N, Consulta),
    R = R0.put(_{ejecucion: _{milisegundos: Ms, hechos_cambiados: CT, consulta: Consulta}}).

param(P, K, Def, V) :- ( get_dict(K, P, V0), V0 \== '' -> V = V0 ; V = Def ).
param_num(P, K, Def, V) :-
    param(P, K, Def, V0),
    ( number(V0) -> V = V0 ; atom(V0), atom_number(V0, V1) -> V = V1 ; string(V0), number_string(V1, V0) -> V = V1 ; V = V0 ).
param_atom(P, K, Def, V) :- param(P, K, Def, V0), ( atom(V0) -> V = V0 ; atom_string(V, V0) ).

% Solo los cambios reales (quitar y volver a agregar el mismo hecho no es un cambio).
neto(Cs, Ns) :- exclude([C]>>( C = quitar(H) -> memberchk(agregar(H), Cs) ; C = agregar(H), memberchk(quitar(H), Cs) ), Cs, Ns).

cambio_txt(quitar(H), T) :- txt("− ~q", [H], T).
cambio_txt(agregar(H), T) :- txt("+ ~q", [H], T).

consulta_situacion(1, "decide(pronostico(Id), Decision, Explicacion)  % para cada pronóstico de la semifinal").
consulta_situacion(2, "decide(puntos(U, Q, c2), pts(N), Explicacion)  % para cada participante y quiniela").
consulta_situacion(3, "decide(marcador(c4, Q), M, E), comparacion_publicado(Q, Antes, Corregido), afectados(Antes, Corregido, Afs)").
consulta_situacion(4, "ranking(Q, FinDeCuartos, Filas)  % con los criterios regla_quiniela(Q, desempate, Cs)").
consulta_situacion(5, "decide(puede_ganar(U, Q), D, E), que_tendria_que_pasar(U, Q, Condiciones)").

% ---------------------------------------------------------------- situacion 1: el silbatazo
% Parametros (segundos respecto a la hora PROGRAMADA de s1, 14:00:00):
%   inicio  = cuando arranco realmente (-30 por defecto) o "sin" si no hay inicio registrado
%   srv     = cuando el servidor recibio TU pronostico, o "sin" si no hay acuse
%   disp    = la hora que dice tu telefono, o "sin"
cambios_situacion(1, P, Cs) :-
    inicio_programado(s1, Tp),
    param_num(P, inicio, -30, Ini), param_num(P, srv, -10, Srv), param_num(P, disp, -40, Disp),
    param_num(P, l, 1, L), param_num(P, v, 0, V), param_atom(P, quien, carla, U),
    findall(quitar(evento(s1, inicio, -, T)), evento(s1, inicio, -, T), Q0),
    ( number(Ini) -> Ti is Tp + Ini, A0 = [agregar(evento(s1, inicio, -, Ti))] ; A0 = [] ),
    A1 = [agregar(pronostico(tu_s1, U, s1, L-V))],
    ( number(Srv) -> Ts is Tp + Srv, A2 = [agregar(recepcion(tu_s1, servidor, utc_servidor, Ts))] ; A2 = [] ),
    ( number(Disp) -> Td is Tp + Disp, A3 = [agregar(recepcion(tu_s1, dispositivo, tu_telefono, Td))] ; A3 = [] ),
    append([Q0, A0, A1, A2, A3], Cs).

reporte(1, _, R) :-
    decide(pronostico(tu_s1), DT0, ET), decision_txt(DT0, DTT), clase_decision(DT0, CT),
    fila("Tu pronóstico (simulado)", DTT, CT, ET, FT),
    findall(F, ( member(Pp, [s1, s2]), pronostico(Id, U, Pp, _), Id \== tu_s1,
                 decide(pronostico(Id), D, E),
                 nombre(U, NU), txt("~w · ~w (~w)", [NU, Pp, Id], S),
                 decision_txt(D, DT), clase_decision(D, C),
                 fila(S, DT, C, E, F) ),
            Filas),
    contar(Filas, "Aceptado", NA), contar(Filas, "Rechazado", NR), contar(Filas, "No se sabe", NS),
    inicio_programado(s1, Tp), hora(Tp, HTp),
    (   inicio_real(s1, Ti) -> hora(Ti, HTi), txt("arrancó a las ~w", [HTi], Arr)
    ;   Arr = "no tiene inicio real registrado"
    ),
    txt("Semifinal s1 programada a las ~w; con tus datos ~w. Reloj oficial: el del servidor; bloqueo: el inicio real.", [HTp, Arr], Nota),
    (   member(Razon, ET), ( sub_string(Razon, 0, _, _, "Se cumple") ; sub_string(Razon, 0, _, _, "No se") )
    ->  true ; last(ET, Razon) ),
    txt("Tu pronóstico: ~w. Motivo: ~w Con el mismo inicio, los demás quedan: ~w aceptados, ~w rechazados, ~w «no se sabe».",
        [DTT, Razon, NA, NR, NS], Res),
    bloque("Tu caso", "Cambia las horas arriba y vuelve a ejecutar: la regla es la misma para todos.", [FT], B0),
    bloque("Los demás pronósticos de la semifinal, con el mismo inicio", Nota, Filas, B1),
    R = _{id: 1, titulo: "El pronóstico que llegó con el silbatazo",
          pregunta: "¿Tu pronóstico quedó dentro o fuera del bloqueo, con qué reloj y qué falta para decidir?",
          resumen: Res, bloques: [B0, B1]}.

contar(Filas, D, N) :- aggregate_all(count, ( member(F, Filas), get_dict(decision, F, D) ), N).

% ---------------------------------------------------------------- situacion 2: dos quinielas
% Parametros: l, v (tu pronostico para c2) y el reglamento de cada quiniela:
%   of_cuenta, pr_cuenta = reglamentario | con_prorroga;  of_pen, pr_pen = si | no
cambios_situacion(2, P, Cs) :-
    param_num(P, l, 1, L), param_num(P, v, 1, V),
    param_atom(P, of_cuenta, reglamentario, OC), param_atom(P, of_pen, no, OP),
    param_atom(P, pr_cuenta, con_prorroga, PC), param_atom(P, pr_pen, si, PP),
    Cs = [agregar(participante(tu, 'Tú')), agregar(miembro(tu, oficina)), agregar(miembro(tu, prepa)),
          agregar(pronostico(tu_c2, tu, c2, L-V)), agregar(recepcion(tu_c2, servidor, utc_servidor, 120000)),
          quitar(regla_quiniela(oficina, marcador_cuenta, reglamentario)), agregar(regla_quiniela(oficina, marcador_cuenta, OC)),
          quitar(regla_quiniela(oficina, penales_definen_ganador, no)), agregar(regla_quiniela(oficina, penales_definen_ganador, OP)),
          quitar(regla_quiniela(prepa, marcador_cuenta, con_prorroga)), agregar(regla_quiniela(prepa, marcador_cuenta, PC)),
          quitar(regla_quiniela(prepa, penales_definen_ganador, si)), agregar(regla_quiniela(prepa, penales_definen_ganador, PP))].

reporte(2, _, R) :-
    findall(F-N, ( member(U, [tu, ana, elena]), member(Q, [oficina, prepa]),
                   decide(puntos(U, Q, c2), pts(N), E),
                   nombre(U, NU), nombre(Q, NQ), txt("~w · ~w", [NU, NQ], S),
                   txt("~w pts", [N], DT), ( N > 0 -> C = ok ; C = mal ),
                   fila(S, DT, C, E, F) ),
            FN),
    pairs_keys(FN, Filas),
    findall(F, ( member(Q, [oficina, prepa]), nombre(Q, NQ),
                 regla(Q, marcador_cuenta, MC), regla(Q, penales_definen_ganador, PD),
                 marcador(c2, Q, 999999999, conocido(M)), marcador_txt(M, MT),
                 resultado(c2, Q, 999999999, Rr),
                 txt("marcador_cuenta = ~w; penales_definen_ganador = ~w", [MC, PD], E1),
                 txt("Con este reglamento c2 terminó ~w y el resultado es: ~w.", [MT, Rr], E2),
                 fila(NQ, MT, info, [E1, E2], F) ),
            Reg),
    decide(puntos(tu, oficina, c2), pts(NO), _), decide(puntos(tu, prepa, c2), pts(NP), _),
    pronostico(tu_c2, _, _, MTu), marcador_txt(MTu, MTuT),
    marcador(c2, oficina, 999999999, conocido(MO)), marcador_txt(MO, MOT),
    marcador(c2, prepa, 999999999, conocido(MP)), marcador_txt(MP, MPT),
    (   NO =:= NP
    ->  txt("Tu pronóstico ~w vale lo mismo en las dos (~w pts): con estos reglamentos ambas cuentan el partido igual o el acierto coincide.", [MTuT, NO], Res)
    ;   txt("Tu pronóstico ~w vale ~w pts en la oficina (allí c2 terminó ~w) y ~w pts en la prepa (allí terminó ~w). Mismo pronóstico, mismas reglas; cambia solo el reglamento, que es un dato.",
            [MTuT, NO, MOT, NP, MPT], Res)
    ),
    bloque("Puntos por c2 (Argentina vs Brasil) en cada quiniela", "1-1 a los 90', 2-2 tras el tiempo extra y Argentina gana 4-3 en penales.", Filas, B1),
    bloque("Qué significa «terminó» con el reglamento elegido", "El reglamento es un dato (regla_quiniela/3); cámbialo arriba y vuelve a ejecutar.", Reg, B2),
    R = _{id: 2, titulo: "Mismo partido, dos quinielas, puntos distintos",
          pregunta: "¿Cuántos puntos vale tu pronóstico de c2 en cada quiniela y por qué?",
          resumen: Res, bloques: [B1, B2]}.

% ---------------------------------------------------------------- situacion 3: el VAR
% Parametros: var = durante | tras_final | sin_var ; registro = si | no
cambios_situacion(3, P, Cs) :-
    param_atom(P, var, durante, Var), param_atom(P, registro, si, Reg),
    Gol = evento(c4, anulacion_var, gol(235620), 235920),
    (   Var == tras_final -> C1 = [quitar(Gol), agregar(evento(c4, anulacion_var, gol(235620), 237100))]
    ;   Var == sin_var    -> C1 = [quitar(Gol)]
    ;   C1 = []
    ),
    ( Reg == no -> C2 = [quitar(registro_oficial(c4))] ; C2 = [] ),
    append(C1, C2, Cs).

reporte(3, _, R) :-
    findall(F, ( member(Q, [oficial, oficina, prepa]),
                 decide(marcador(c4, Q), D, E), dec_marcador(D, DT, C),
                 ( Q == oficial -> S = "Criterio oficial" ; nombre(Q, S) ),
                 fila(S, DT, C, E, F) ),
            FM),
    findall(F, ( resultado_fuente(c4, Fu, M, T), marcador_txt(M, MT), hora(T, HT),
                 txt("Publicado a las ~w.", [HT], E1),
                 txt("Fuente ~w", [Fu], S), fila(S, MT, info, [E1], F) ),
            FF),
    findall(B, ( member(Q, [oficina, prepa]), bloque_publicado(Q, B) ), BP),
    decide(marcador(c4, oficina), DO, _), dec_marcador(DO, DOT, _),
    decide(marcador(c4, prepa), DP, _), dec_marcador(DP, DPT, _),
    comparacion_publicado(oficina, [fila(_, L1, _, _) | _], [fila(_, L2, _, _) | _]),
    nombre(L1, N1), nombre(L2, N2),
    (   L1 == L2 -> txt("El líder publicado de la oficina (~w) se sostiene.", [N1], RL)
    ;   txt("La oficina felicitó a ~w, pero con lo que hoy se sabe el líder de ese minuto era ~w.", [N1, N2], RL)
    ),
    txt("Marcador vigente de c4: oficina ~w, prepa ~w. ~w", [DOT, DPT, RL], Res),
    bloque("Marcador vigente de c4 (España vs Portugal)", "El gol de Yamal (min 72) y el ranking publicado en el min 75.", FM, B1),
    bloque("Lo que publicó cada fuente externa", "Sin registro oficial, solo cuentan si coinciden.", FF, B2),
    append([[B1, B2], BP], Bloques),
    R = _{id: 3, titulo: "El gol que dejó de existir",
          pregunta: "¿Cuál es el marcador vigente, a quién le cambian puntos y lugar, y qué parte de lo publicado quedó mal?",
          resumen: Res, bloques: Bloques}.

dec_marcador(conocido(M), T, ok) :- !, marcador_txt(M, T).
dec_marcador(no_se_sabe, "No se sabe", duda) :- !.
dec_marcador(D, T, info) :- txt("~w", [D], T).

% ---------------------------------------------------------------- situacion 4: desempate
% Parametros: of_1, of_2, pr_1, pr_2 = mas_exactos | menor_error_goles | envio_mas_temprano | ninguno
cambios_situacion(4, P, Cs) :-
    param_atom(P, of_1, mas_exactos, O1), param_atom(P, of_2, envio_mas_temprano, O2),
    param_atom(P, pr_1, menor_error_goles, P1), param_atom(P, pr_2, mas_exactos, P2),
    exclude(==(ninguno), [O1, O2], OL0), list_to_set(OL0, OL),
    exclude(==(ninguno), [P1, P2], PL0), list_to_set(PL0, PL),
    regla_quiniela(oficina, desempate, OV), regla_quiniela(prepa, desempate, PV),
    Cs = [quitar(regla_quiniela(oficina, desempate, OV)), agregar(regla_quiniela(oficina, desempate, OL)),
          quitar(regla_quiniela(prepa, desempate, PV)), agregar(regla_quiniela(prepa, desempate, PL))].

reporte(4, _, R) :-
    H = 236940,
    findall(B, ( member(Q, [oficina, prepa]), bloque_desempate(Q, H, B) ), Bs),
    findall(T, ( member(Q, [oficina, prepa]), resumen_desempate(Q, H, T) ), Ts),
    atomic_list_concat(Ts, ' ', Res0), atom_string(Res0, Res),
    R = _{id: 4, titulo: "Tres empatados en el tercer lugar",
          pregunta: "¿Qué lugar tiene cada quien al cierre de la jornada y qué criterio rompió el empate?",
          resumen: Res, bloques: Bs}.

resumen_desempate(Q, H, T) :-
    ranking(Q, H, Fs), nombre(Q, NQ), regla(Q, desempate, Cs),
    findall(N, ( member(fila(3, U, _, _), Fs), nombre(U, N) ), Terceros),
    findall(N, ( member(fila(_, U, _, empate_sin_romper), Fs), nombre(U, N) ), Empatados),
    atomic_list_concat(Terceros, ' y ', TT),
    (   Empatados == []
    ->  txt("~w (criterios ~w): tercer lugar para ~w; todos los empates se rompen.", [NQ, Cs, TT], T)
    ;   atomic_list_concat(Empatados, ', ', ET),
        txt("~w (criterios ~w): tercer lugar para ~w; siguen empatados sin romper: ~w.", [NQ, Cs, TT, ET], T)
    ).

% ---------------------------------------------------------------- situacion 5: ¿puede ganar?
% Parametros: q = oficina | prepa ; quien = participante para la pregunta al reves ;
%             campeon = valor del bono de campeon en esa quiniela
cambios_situacion(5, P, Cs) :-
    param_atom(P, q, oficina, Q),
    regla_quiniela(Q, bono_campeon, B0),
    param_num(P, campeon, B0, B),
    Cs = [quitar(regla_quiniela(Q, bono_campeon, B0)), agregar(regla_quiniela(Q, bono_campeon, B))].

reporte(5, P, R) :-
    param_atom(P, q, oficina, Q), param_atom(P, quien, fer, U0),
    ( miembro(U0, Q) -> U = U0 ; once(miembro(U, Q)) ),
    bloque_puede_ganar(Q, B1),
    que_tendria_que_pasar(U, Q, Cs), decide(puede_ganar(U, Q), D, _),
    decision_txt(D, DT), clase_decision(D, C), nombre(U, NU), nombre(Q, NQ),
    txt("~w en ~w", [NU, NQ], S), fila(S, DT, C, Cs, FI),
    bloque("La pregunta al revés: ¿qué tendría que pasar para llegar al primer lugar?", "Misma regla, consulta inversa (que_tendria_que_pasar/3).", [FI], B2),
    findall(N-Dx, ( miembro(X, Q), decide(puede_ganar(X, Q), Dx, _), nombre(X, N) ), L),
    grupo(L, puede, GP), grupo(L, depende, GD), grupo(L, ya_no_puede, GN),
    regla(Q, bono_campeon, BC), lider(Q, Li, PL), nombre(Li, NL),
    txt("~w (bono de campeón = ~w, líder ~w con ~w): pueden ~w; dependen de algo que aún no se sabe ~w; ya no pueden ~w.",
        [NQ, BC, NL, PL, GP, GD, GN], Res),
    R = _{id: 5, titulo: "¿Todavía puede ganar?",
          pregunta: "Quedan las semifinales y la final: ¿quién puede, quién ya no y quién depende?",
          resumen: Res, bloques: [B1, B2]}.

grupo(L, D, T) :-
    findall(N, member(N-D, L), Ns),
    ( Ns == [] -> T = "nadie" ; atomic_list_concat(Ns, ', ', A), atom_string(A, T) ).

bloque_publicado(Q, B) :-
    comparacion_publicado(Q, Antes, Corr),
    afectados(Antes, Corr, Afs),
    findall(F, ( member(af(U, PA, PtsA, PD, PtsD), Afs), nombre(U, NU),
                 Dp is PtsD - PtsA,
                 txt("Publicado: lugar ~w con ~w pts.", [PA, PtsA], E1),
                 txt("Corregido (mismo minuto, con lo que hoy se sabe): lugar ~w con ~w pts.", [PD, PtsD], E2),
                 ( PD < PA -> C = ok, Mov = "sube" ; PD > PA -> C = mal, Mov = "baja" ; C = info, Mov = "mismo lugar" ),
                 txt("~w pts · ~w", [Dp, Mov], DT),
                 fila(NU, DT, C, [E1, E2], F) ),
            Filas0),
    ( Filas0 == [] -> fila("Nadie", "sin cambios", info, ["Lo publicado coincide con lo corregido."], F0), Filas = [F0] ; Filas = Filas0 ),
    nombre(Q, NQ),
    Antes = [fila(_, L1, _, _) | _], Corr = [fila(_, L2, _, _) | _],
    nombre(L1, N1), nombre(L2, N2),
    (   L1 == L2
    ->  txt("El líder publicado (~w) sigue siendo el líder.", [N1], Nota)
    ;   txt("Quedó mal lo publicado: se felicitó a ~w como líder, pero el líder corregido es ~w.", [N1, N2], Nota)
    ),
    txt("~w: ranking publicado vs corregido (afectados)", [NQ], Ti),
    bloque(Ti, Nota, Filas, B).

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
