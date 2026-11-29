:- encoding(utf8).
% Servidor web del gemelo: todo en SWI-Prolog. La pagina (web/) es estatica y solo
% pregunta a las rutas /api/...; ninguna decision del dominio vive en JavaScript.
% Uso: swipl servidor.pl            (puerto 8091)
%      swipl servidor.pl 9000

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_parameters)).
:- use_module(library(http/http_json)).
:- ensure_loaded(situaciones).

:- initialization(main, main).

:- http_handler(root(.),                     inicio,        []).
:- http_handler(root(api/estado),            api_estado,    []).
:- http_handler(root(api/ranking),           api_ranking,   []).
:- http_handler(root(api/partidos),          api_partidos,  []).
:- http_handler(root(api/pronosticos),       api_pronosticos, []).
:- http_handler(root(api/pronostico),        api_pronostico, [method(post)]).
:- http_handler(root(api/reiniciar),         api_reiniciar, [method(post)]).
:- http_handler(root(api/situacion/N),       api_situacion(N), []).
:- http_handler(root(api/pregunta/N),        api_pregunta(N), []).
:- http_handler(root(api/participante),      api_participante, []).
:- prolog_load_context(directory, D), atom_concat(D, '/web', W),
   asserta(user:file_search_path(gemelo_web, W)).
:- http_handler(root(web), servir_web, [prefix]).

:- dynamic agregado/1.   % pronosticos enviados desde la pagina (se quitan al reiniciar)

main(Argv) :-
    (   Argv = [A | _], atom_number(A, Puerto) -> true ; Puerto = 8091 ),
    http_server(http_dispatch, [port(Puerto)]),
    format("Gemelo de la quiniela en http://localhost:~w/~n", [Puerto]),
    thread_get_message(_).

inicio(Peticion) :-
    http_reply_file(gemelo_web('index.html'), [cache(false)], Peticion).

% Archivos estaticos de web/ (html, js, css, fuentes). Sin rutas con "..".
servir_web(Peticion) :-
    memberchk(path_info(Rel0), Peticion),
    atom_concat('/', Rel, Rel0),
    (   Rel \== '', \+ sub_atom(Rel, _, _, _, '..')
    ->  http_reply_file(gemelo_web(Rel), [cache(false)], Peticion)
    ;   http_404([], Peticion)
    ).

responder(Dict) :- reply_json_dict(Dict, [width(0)]).

% ---------------------------------------------------------------- GET /api/estado
api_estado(_) :-
    ahora(A), hora(A, HA),
    aggregate_all(count, partido(_, _, _, _), NP),
    aggregate_all(count, estado_partido(_, finalizado), NF),
    aggregate_all(count, estado_partido(_, en_juego), NJ),
    NPr is NP - NF - NJ,
    aggregate_all(count, participante(_, _), NU),
    aggregate_all(count, quiniela(_, _), NQ),
    aggregate_all(count, ( pronostico(Id, _, _, _), decide(pronostico(Id), aceptado, _) ), NA),
    aggregate_all(count, ( pronostico(Id, _, _, _), decide(pronostico(Id), rechazado, _) ), NR),
    aggregate_all(count, ( pronostico(Id, _, _, _), decide(pronostico(Id), no_se_sabe, _) ), NS),
    findall(_{id: Q, nombre: N}, quiniela(Q, N), Qs),
    findall(_{id: U, nombre: N}, participante(U, N), Us),
    findall(_{id: P, texto: T}, ( partido(P, _, _, _), partido_txt(P, T) ), Ps),
    responder(_{ahora: HA, partidos: NP, finalizados: NF, en_juego: NJ, programados: NPr,
                participantes: NU, quinielas: NQ, aceptados: NA, rechazados: NR, no_se_sabe: NS,
                lista_quinielas: Qs, lista_participantes: Us, lista_partidos: Ps}).

% ---------------------------------------------------------------- GET /api/ranking
% ?quiniela=oficina&momento=ahora|jornada|publicado
api_ranking(Peticion) :-
    http_parameters(Peticion, [quiniela(Q, [atom, default(oficina)]),
                               momento(M, [oneof([ahora, jornada, publicado]), default(ahora)])]),
    momento(M, Q, H, Desc),
    ranking(Q, H, Filas), estado_ranking(H, Est),
    findall(P, ( partido(P, _, _, _), inicio_real(P, T), T =< H ), Ps),
    findall(R, ( member(fila(Pos, U, Pts, Mot), Filas), fila_ranking(Q, H, Ps, Pos, U, Pts, Mot, R) ), Rs),
    regla(Q, desempate, Cs), regla(Q, lugares_premiados, Prem),
    format(string(CsT), "~w", [Cs]),
    responder(_{quiniela: Q, momento: Desc, estado: Est, desempate: CsT, premiados: Prem,
                partidos: Ps, filas: Rs}).

momento(ahora, _, A, "ahora (incluye el partido en juego, provisional)") :- ahora(A).
momento(jornada, _, 236940, "cierre de la jornada de cuartos").
momento(publicado, Q, T, "ranking publicado (min 75 de c4, antes del VAR)") :- ranking_publicado(Q, T).

fila_ranking(Q, H, Ps, Pos, U, Pts, Mot, R) :-
    nombre(U, NU), motivo_txt(Mot, Q, MT),
    ( Mot == empate_sin_romper -> Emp = "empate" ; Mot = criterio(_, _) -> Emp = "desempatado" ; Emp = "" ),
    findall(_{partido: P, puntos: X},
            ( member(P, Ps), puntos_partido(U, Q, P, H, RP), celda(RP, X) ),
            PP),
    decide(puede_ganar(U, Q), DG, _),
    R = _{pos: Pos, id: U, nombre: NU, puntos: Pts, motivo: MT, empate: Emp,
          puede_ganar: DG, por_partido: PP}.

celda(pts(N, _), N) :- !.
celda(no_se_sabe(_), "?") :- !.
celda(sin_pronostico(rechazado(_)), "rech.") :- !.
celda(_, "—").

% ---------------------------------------------------------------- GET /api/partidos
api_partidos(_) :-
    ahora(A),
    findall(D, ( partido(P, Fase, L0, V0), dato_partido(A, P, Fase, L0, V0, D) ), Ds),
    responder(_{partidos: Ds}).

dato_partido(A, P, Fase, L0, V0, D) :-
    equipo_txt(L0, L), equipo_txt(V0, V),
    estado_partido(P, E),
    inicio_programado(P, Tp), hora(Tp, HP),
    decide(marcador(P, oficial), DM, Expl),
    (   DM = conocido(M) -> marcador_txt(M, MT)
    ;   DM == no_iniciado -> MT = "vs"
    ;   MT = "¿?"
    ),
    findall(N, nota_partido(P, A, N), Notas0),
    (   DM == no_se_sabe -> append(Notas0, Expl, Notas) ; Notas = Notas0 ),
    D = _{id: P, fase: Fase, local: L, visitante: V, estado: E, inicio: HP,
          marcador: MT, notas: Notas}.

nota_partido(P, _, T) :- inicio_real(P, Ti), inicio_programado(P, Tp), Ti =\= Tp,
    hora(Ti, H), D is Tp - Ti, txt("Inició a las ~w (~w s antes de lo programado).", [H, D], T).
nota_partido(P, _, T) :- evento(P, penales, tanda(X, Y), _), txt("Penales: ~w-~w.", [X, Y], T).
nota_partido(P, _, T) :- evento(P, tiempo_extra, _, _), marcador(P, oficina, 999999999, conocido(M)),
    marcador_txt(M, MT), txt("A los 90': ~w; hubo tiempo extra.", [MT], T).
nota_partido(P, _, T) :- nota_var(P, oficial, T).

% ---------------------------------------------------------------- GET /api/pronosticos
api_pronosticos(_) :-
    findall(_{id: Id, participante: NU, partido: P, marcador: MT, decision: D, explicacion: E},
            ( pronostico(Id, U, P, M), nombre(U, NU), marcador_txt(M, MT),
              decide(pronostico(Id), D, E) ),
            L),
    responder(_{pronosticos: L}).

% ---------------------------------------------------------------- POST /api/pronostico
% {"participante":"ana","partido":"s2","local":1,"visitante":0,"hora_dispositivo":null}
% El servidor lo registra con SU reloj (el "ahora" del modelo) y deja que las reglas decidan.
api_pronostico(Peticion) :-
    http_read_json_dict(Peticion, In),
    (   atom_string(U, In.get(participante)), participante(U, _),
        atom_string(P, In.get(partido)), partido(P, _, _, _),
        L = In.get(local), V = In.get(visitante), integer(L), integer(V), L >= 0, V >= 0
    ->  with_mutex(gemelo_hipotesis, registrar(U, P, L, V, In, Id)),
        decide(pronostico(Id), D, E),
        responder(_{id: Id, decision: D, explicacion: E})
    ;   reply_json_dict(_{error: "datos inválidos: participante, partido, local y visitante (enteros)"}, [status(400)])
    ).

registrar(U, P, L, V, In, Id) :-
    flag(web_pronostico, N, N + 1),
    format(atom(Id), "web_~w_~w_~w", [U, P, N]),
    ahora(A),
    assertz(pronostico(Id, U, P, L-V)), assertz(agregado(Id)),
    assertz(recepcion(Id, servidor, utc_servidor, A)),
    (   Td = In.get(hora_dispositivo, null), integer(Td)
    ->  assertz(recepcion(Id, dispositivo, telefono, Td))
    ;   true
    ).

api_reiniciar(_) :-
    with_mutex(gemelo_hipotesis,
               forall(retract(agregado(Id)),
                      ( retractall(pronostico(Id, _, _, _)), retractall(recepcion(Id, _, _, _)) ))),
    responder(_{ok: true}).

% ---------------------------------------------------------------- situaciones y preguntas
api_situacion(N, Peticion) :-
    (   memberchk(search(Qs), Peticion) -> true ; Qs = [] ),
    findall(K-V, member(K=V, Qs), Pares0),
    sort(1, @<, Pares0, Pares),                % una sola entrada por parametro
    dict_pairs(Params, _, Pares),
    (   atom_number(N, I), situacion_reporte(I, Params, R) -> responder(R)
    ;   reply_json_dict(_{error: "situación desconocida"}, [status(404)])
    ).

api_pregunta(N, _) :-
    (   atom_number(N, I), pregunta_reporte(I, R) -> responder(R)
    ;   reply_json_dict(_{error: "pregunta desconocida"}, [status(404)])
    ).

% GET /api/participante?id=fer&quiniela=oficina — ¿puede ganar? y que le falta
api_participante(Peticion) :-
    http_parameters(Peticion, [id(U, [atom]), quiniela(Q, [atom, default(oficina)])]),
    (   miembro(U, Q)
    ->  decide(puede_ganar(U, Q), D, E), que_tendria_que_pasar(U, Q, Cs),
        decide(lugar(U, Q), lugar(Pos, Est), EL), nombre(U, NU),
        responder(_{id: U, nombre: NU, quiniela: Q, lugar: Pos, estado: Est, lugar_explicacion: EL,
                    puede_ganar: D, explicacion: E, que_falta: Cs})
    ;   reply_json_dict(_{error: "no es miembro de esa quiniela"}, [status(404)])
    ).
