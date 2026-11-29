:- encoding(utf8).
% Pruebas plunit del gemelo: al menos una por situacion y por criterio de aceptacion.
% Uso: swipl -g run_tests -t halt tests/reglas_tests.pl

:- use_module(library(plunit)).
:- prolog_load_context(directory, D), atom_concat(D, '/../situaciones', S), ensure_loaded(S).

contiene(Lista, Sub) :- member(T, Lista), sub_string(T, _, _, _, Sub), !.

% ---------------------------------------------------------------- situacion 1: bloqueo
:- begin_tests(s1_bloqueo).

test(claramente_antes_se_acepta) :-
    decide(pronostico(ana_s1), aceptado, _).
test(cinco_segundos_antes_del_inicio_real_se_acepta) :-
    decide(pronostico(elena_s1), aceptado, E), contiene(E, "5 s antes").
test(tarde_aunque_su_telefono_diga_lo_contrario) :-
    decide(pronostico(beto_s1), rechazado, E),
    contiene(E, "se ignora"), contiene(E, "después del inicio real").
test(antes_de_lo_programado_pero_despues_del_inicio_real, [nondet]) :-
    % beto_s1 llego a las 13:59:45: antes de las 14:00 programadas, pero el partido arranco 13:59:30
    recepcion(beto_s1, servidor, _, T), inicio_programado(s1, Tp), T < Tp,
    decide(pronostico(beto_s1), rechazado, _).
test(solo_hora_del_dispositivo_no_se_sabe) :-
    decide(pronostico(fer_s1), no_se_sabe, E), contiene(E, "Falta: la hora en que lo recibió el servidor").
test(partido_no_iniciado_se_acepta) :-
    decide(pronostico(ana_s2), aceptado, _).
test(sin_inicio_registrado_no_se_sabe_y_dice_que_falta) :-
    % hipotesis: s1 sin inicio real registrado y un pronostico 10 s antes de la hora programada
    con_hipotesis([quitar(evento(s1, inicio, -, 482370)),
                   agregar(pronostico(hip, carla, s1, 1-0)),
                   agregar(recepcion(hip, servidor, utc_servidor, 482390))],
                  decide(pronostico(hip), D, E)),
    D == no_se_sabe, contiene(E, "Falta: la hora del inicio real").
test(dispositivo_en_contra_de_quien_lo_declara_se_le_cree) :-
    con_hipotesis([agregar(pronostico(hip2, carla, s1, 1-0)),
                   agregar(recepcion(hip2, dispositivo, telefono, 482400))],
                  decide(pronostico(hip2), D, _)),
    D == rechazado.
test(situacion_consultable_en_reversa, [set(Id == [beto_s1, diego_s1])]) :-
    situacion(pronostico(Id), fuera_de_tiempo, _).

:- end_tests(s1_bloqueo).

% ---------------------------------------------------------------- situacion 2: puntos por quiniela
:- begin_tests(s2_puntos).

test(mismo_pronostico_puntos_distintos) :-
    decide(puntos(ana, oficina, c2), pts(5), Eo), contiene(Eo, "90 minutos"),
    decide(puntos(ana, prepa, c2), pts(0), Ep), contiene(Ep, "con tiempo extra").
test(al_reves_para_elena) :-
    decide(puntos(elena, oficina, c2), pts(3), _),
    decide(puntos(elena, prepa, c2), pts(3), Ep), contiene(Ep, "marcador exacto").
test(marcador_que_cuenta_segun_reglamento) :-
    marcador(c2, oficina, 999999999, conocido(1-1)),
    marcador(c2, prepa, 999999999, conocido(2-2)),
    resultado(c2, oficina, 999999999, empate),
    resultado(c2, prepa, 999999999, local).
test(sin_predicados_por_quiniela) :-
    % las dos quinielas usan exactamente las mismas clausulas: solo cambian los hechos regla_quiniela/3
    \+ ( current_predicate(user:N/_),
         ( sub_atom(N, _, _, _, oficina) ; sub_atom(N, _, _, _, prepa) ) ).

:- end_tests(s2_puntos).

% ---------------------------------------------------------------- situacion 3: VAR y fuentes
:- begin_tests(s3_var).

test(marcador_vigente_tras_anulacion) :-
    decide(marcador(c4, oficial), conocido(1-2), E), contiene(E, "anulado por el VAR").
test(afectados_incluyen_a_quien_gana) :-
    comparacion_publicado(oficina, Antes, Corr),
    Antes = [fila(1, elena, _, _) | _],               % se felicito a Elena
    Corr  = [fila(1, ana, _, _) | _],                 % el lider corregido es Ana
    afectados(Antes, Corr, Afs),
    memberchk(af(ana, 2, 15, 1, 15), Afs),            % Ana sube sin ganar un punto
    memberchk(af(elena, 1, 16, 2, 11), Afs).
test(fuentes_contradictorias_sin_registro_no_se_sabe) :-
    con_hipotesis([quitar(registro_oficial(c4))], decide(marcador(c4, oficial), D, E)),
    D == no_se_sabe, contiene(E, "no uno de los dos").
test(fuentes_que_coinciden_dan_el_marcador) :-
    con_hipotesis([quitar(registro_oficial(s1))], decide(marcador(s1, oficial), D, _)),
    D == conocido(0-1).
test(anulacion_tras_el_silbatazo_depende_del_reglamento) :-
    con_hipotesis([quitar(evento(c4, anulacion_var, gol(235620), 235920)),
                   agregar(evento(c4, anulacion_var, gol(235620), 237100))],
                  ( marcador(c4, oficina, 999999999, conocido(MO)),
                    marcador(c4, prepa, 999999999, conocido(MP)) )),
    MO == 2-2, MP == 1-2.
test(las_hipotesis_restauran_los_hechos) :-
    aggregate_all(count, evento(_, _, _, _), N0),
    con_hipotesis([quitar(registro_oficial(c4))], true),
    aggregate_all(count, evento(_, _, _, _), N1),
    N0 == N1, registro_oficial(c4).

:- end_tests(s3_var).

% ---------------------------------------------------------------- situacion 4: desempate
:- begin_tests(s4_desempate).

test(mismos_tres_lugares_distintos_en_cada_quiniela) :-
    ranking(oficina, 236940, RO), ranking(prepa, 236940, RP),
    memberchk(fila(3, beto, 8, criterio(envio_mas_temprano, _)), RO),
    memberchk(fila(4, carla, 8, empate_sin_romper), RO),
    memberchk(fila(4, diego, 8, empate_sin_romper), RO),
    memberchk(fila(3, carla, 4, criterio(menor_error_goles, _)), RP),
    memberchk(fila(4, diego, 4, criterio(menor_error_goles, _)), RP),
    memberchk(fila(5, beto, 4, criterio(menor_error_goles, _)), RP).
test(empate_no_roto_se_reporta_como_empate) :-
    ranking(oficina, 236940, RO),
    findall(U, member(fila(4, U, _, empate_sin_romper), RO), Us), Us == [carla, diego].
test(provisional_si_faltan_partidos) :-
    estado_ranking(236940, provisional),
    decide(lugar(beto, oficina), lugar(_, provisional), E), contiene(E, "Provisional").
test(explicacion_nombra_el_criterio_decisivo, [nondet]) :-
    ranking(prepa, 236940, RP), memberchk(fila(_, carla, _, M), RP),
    motivo_txt(M, prepa, T), sub_string(T, _, _, _, "menor error de goles").

:- end_tests(s4_desempate).

% ---------------------------------------------------------------- situacion 5: ¿todavia puede ganar?
:- begin_tests(s5_puede_ganar).

test(tres_respuestas) :-
    decide(puede_ganar(ana, oficina), puede, _),
    decide(puede_ganar(carla, oficina), puede, _),
    decide(puede_ganar(diego, oficina), depende, _),
    decide(puede_ganar(fer, oficina), depende, _),
    decide(puede_ganar(beto, oficina), ya_no_puede, _).
test(bono_aun_sin_dato_es_depende_no_no) :-
    estado_bono(campeon, portugal, por_decidir),
    estado_bono(campeon, brasil, imposible(eliminada(brasil))),
    estado_bono(goleador, mbappe, por_decidir),
    estado_bono(goleador, vinicius, imposible(_)).
test(pregunta_al_reves) :-
    que_tendria_que_pasar(fer, oficina, Cs),
    contiene(Cs, "Argentina sea campeón"), contiene(Cs, "Ana no sume más de").
test(pregunta_al_reves_sin_salida, [nondet]) :-
    que_tendria_que_pasar(beto, oficina, [C]), sub_string(C, _, _, _, "Nada lo logra").
test(todas_las_respuestas, [set(U == [beto])]) :-
    situacion(participante(U, oficina), sin_posibilidad_de_ganar, _).

:- end_tests(s5_puede_ganar).

% ---------------------------------------------------------------- las cinco preguntas y los reportes
:- begin_tests(cinco_preguntas).

test(cada_pregunta_tiene_respuesta, [forall(between(1, 5, N))]) :-
    pregunta_reporte(N, R), is_dict(R), R.filas \== [].
test(cada_situacion_tiene_reporte, [forall(between(1, 5, N))]) :-
    situacion_reporte(N, R), is_dict(R), R.bloques \== [].
test(hipotesis_de_la_semifinal) :-
    con_hipotesis([agregar(evento(s1, anulacion_var, gol(482910), 483000))],
                  decide(marcador(s1, oficial), D, _)),
    D == conocido(0-0),
    decide(marcador(s1, oficial), conocido(0-1), _).

test(situaciones_ejecutan_con_los_datos_elegidos) :-
    situacion_reporte(1, _{inicio: 20, srv: 10}, R1),
    R1.bloques = [B0 | _], B0.filas = [F0], F0.decision == "Aceptado",
    situacion_reporte(1, _{srv: sin, disp: -50}, R2),
    R2.bloques = [B2 | _], B2.filas = [F2], F2.decision == "No se sabe",
    situacion_reporte(5, _{campeon: 0}, R5), sub_string(R5.resumen, _, _, _, "ya no pueden Beto, Fer").
test(las_ejecuciones_no_dejan_rastro) :-
    aggregate_all(count, ( pronostico(_, _, _, _) ; regla_quiniela(_, _, _) ; evento(_, _, _, _) ), N0),
    forall(between(1, 5, N), situacion_reporte(N, _{l: 3, v: 3, var: sin_var, registro: no, of_1: ninguno, campeon: 9}, _)),
    aggregate_all(count, ( pronostico(_, _, _, _) ; regla_quiniela(_, _, _) ; evento(_, _, _, _) ), N1),
    N0 == N1, decide(pronostico(beto_s1), rechazado, _).

:- end_tests(cinco_preguntas).
