// Interfaz del gemelo: SOLO pregunta a Prolog (/api/...) y pinta. Ninguna regla del
// dominio vive aqui: decisiones, puntos, desempates y explicaciones vienen del servidor.
'use strict';
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

async function api(ruta, opciones) {
  const r = await fetch('/api/' + ruta, opciones);
  return { status: r.status, datos: await r.json().catch(() => ({})) };
}

// Solo traduce el nombre de la decision a un color/etiqueta (presentacion, no regla).
const ESTILO = {
  ok: 'bg-secondary-container text-on-secondary-fixed', mal: 'bg-error-container text-on-error-container',
  duda: 'bg-tertiary-fixed text-on-tertiary-fixed', info: 'bg-surface-container-high text-on-surface',
};
const DECISION = {
  aceptado: ['Aceptado', 'ok'], rechazado: ['Rechazado', 'mal'], no_se_sabe: ['No se sabe', 'duda'],
  puede: ['Puede', 'ok'], depende: ['Depende', 'duda'], ya_no_puede: ['Ya no puede', 'mal'],
};
const chip = (texto, clase) => `<span class="inline-flex items-center px-2 py-0.5 rounded font-label-sm text-label-sm font-bold ${ESTILO[clase] || ESTILO.info}">${esc(texto)}</span>`;
const lista = (xs) => `<ul class="list-disc pl-5 flex flex-col gap-0.5">${xs.filter((x) => x).map((x) => `<li>${esc(x)}</li>`).join('')}</ul>`;

// ---------------------------------------------------------------- estado y tarjetas
async function cargarEstado() {
  const { datos: e } = await api('estado');
  $('ahora').textContent = e.ahora; $('reloj').textContent = 'ahora del modelo: ' + e.ahora;
  const t = (titulo, valor, pie, clase) => `<div class="bg-surface-container-lowest rounded-lg shadow-sm p-space-md flex flex-col gap-1">
     <span class="font-label-sm text-label-sm uppercase tracking-wider text-on-surface-variant">${titulo}</span>
     <div class="flex items-end justify-between"><span class="font-metric-display text-metric-display">${valor}</span>${chip(pie, clase)}</div></div>`;
  $('resumen').innerHTML = [
    t('Finalizados', e.finalizados, 'Partidos', 'info'), t('En juego', e.en_juego, 'Vivo', 'ok'),
    t('Programados', e.programados, 'Por jugar', 'duda'), t('Participantes', e.participantes, 'Hechos', 'info'),
    t('Quinielas', e.quinielas, 'Reglamentos', 'info'), t('Aceptados', e.aceptados, 'A tiempo', 'ok'),
    t('Rechazados', e.rechazados, 'Tarde', 'mal'), t('No se sabe', e.no_se_sabe, 'Falta dato', 'duda'),
  ].join('');
  if (!$('sel-quiniela').options.length) {
    $('sel-quiniela').innerHTML = e.lista_quinielas.map((q) => `<option value="${esc(q.id)}">${esc(q.nombre)}</option>`).join('');
    $('p-part').innerHTML = e.lista_participantes.map((u) => `<option value="${esc(u.id)}">${esc(u.nombre)}</option>`).join('');
    $('p-partido').innerHTML = e.lista_partidos.map((p) => `<option value="${esc(p.id)}">${esc(p.texto)}</option>`).join('');
    $('p-partido').value = 's2';
  }
}

// ---------------------------------------------------------------- ranking
async function cargarRanking() {
  const q = $('sel-quiniela').value || 'oficina', m = $('sel-momento').value;
  const { datos: r } = await api(`ranking?quiniela=${encodeURIComponent(q)}&momento=${m}`);
  $('rk-desc').textContent = `${r.momento} · ${r.estado}`;
  $('rk-reglas').textContent = `Desempate: ${r.desempate} · premia hasta el lugar ${r.premiados}`;
  $('rk-head').innerHTML = '<th class="py-2.5 px-3 text-center w-12">Pos</th><th class="py-2.5 px-3">Participante</th>' +
    r.partidos.map((p) => `<th class="py-2.5 px-2 text-center">${esc(p)}</th>`).join('') +
    '<th class="py-2.5 px-3 text-right">Puntos</th><th class="py-2.5 px-3 text-center">&iquest;Puede ganar?</th>';
  $('ranking').innerHTML = r.filas.map((f) => {
    const [dt, dc] = DECISION[f.puede_ganar] || [f.puede_ganar, 'info'];
    const premio = f.pos <= r.premiados ? 'bg-tertiary-fixed text-on-tertiary-fixed' : 'bg-surface-container-high text-on-surface';
    return `<tr data-u="${esc(f.id)}" class="fila-rk border-b border-surface-variant hover:bg-surface-container-low cursor-pointer">
      <td class="py-2 px-3 text-center"><span class="inline-flex h-7 w-7 items-center justify-center rounded-full font-bold ${premio}">${f.pos}</span></td>
      <td class="py-2 px-3"><div class="font-bold text-on-surface">${esc(f.nombre)} ${f.empate ? chip(f.empate, f.empate === 'empate' ? 'duda' : 'info') : ''}</div>
        <div class="text-[11px] text-on-surface-variant">${esc(f.motivo)}</div></td>
      ${f.por_partido.map((c) => `<td class="py-2 px-2 text-center font-mono">${esc(c.puntos)}</td>`).join('')}
      <td class="py-2 px-3 text-right font-metric-display text-headline-md">${f.puntos}</td>
      <td class="py-2 px-3 text-center">${chip(dt, dc)}</td></tr>`;
  }).join('');
  document.querySelectorAll('.fila-rk').forEach((tr) => tr.addEventListener('click', () => detalleParticipante(tr.dataset.u)));
}

async function detalleParticipante(u) {
  const q = $('sel-quiniela').value || 'oficina';
  const { datos: d } = await api(`participante?id=${encodeURIComponent(u)}&quiniela=${encodeURIComponent(q)}`);
  const [dt, dc] = DECISION[d.puede_ganar] || [d.puede_ganar, 'info'];
  $('rk-detalle').hidden = false;
  $('rk-detalle').innerHTML = `<div class="flex items-center justify-between mb-2"><b class="font-headline-sm text-headline-sm">${esc(d.nombre)}: lugar ${d.lugar} (${esc(d.estado)})</b>${chip(dt, dc)}</div>
    <div class="grid md:grid-cols-2 gap-space-md"><div><div class="font-label-md text-label-md uppercase text-on-surface-variant mb-1">&iquest;Por qu&eacute;?</div>${lista(d.lugar_explicacion.concat(d.explicacion))}</div>
    <div><div class="font-label-md text-label-md uppercase text-on-surface-variant mb-1">&iquest;Qu&eacute; le falta para llegar al primer lugar?</div>${lista(d.que_falta)}</div></div>`;
}

// ---------------------------------------------------------------- fixture
async function cargarPartidos() {
  const { datos } = await api('partidos');
  const color = { finalizado: 'info', en_juego: 'ok', programado: 'duda' };
  $('partidos').innerHTML = datos.partidos.map((p) => `<div class="bg-surface-container-low rounded-lg p-space-md flex flex-col gap-1">
     <div class="flex items-center justify-between">${chip(p.estado.replace('_', ' '), color[p.estado])}<span class="font-label-sm text-label-sm text-on-surface-variant">${esc(p.id)} &middot; ${esc(p.fase)} &middot; ${esc(p.inicio)}</span></div>
     <div class="flex items-center justify-between gap-2"><span class="font-headline-sm text-headline-sm flex-1">${esc(p.local)}</span>
       <span class="font-metric-display text-metric-display px-2">${esc(p.marcador)}</span>
       <span class="font-headline-sm text-headline-sm flex-1 text-right">${esc(p.visitante)}</span></div>
     ${p.notas.length ? `<div class="font-body-sm text-body-sm text-on-surface-variant">${lista(p.notas)}</div>` : ''}</div>`).join('');
}

// ---------------------------------------------------------------- reporte generico (situaciones y preguntas)
function pintarFilas(filas) {
  return `<div class="grid grid-cols-1 lg:grid-cols-2 gap-space-sm">${filas.map((f) => `<div class="bg-surface-container-low rounded-lg p-space-md flex flex-col gap-1.5">
      <div class="flex items-center justify-between gap-2"><b class="text-on-surface">${esc(f.sujeto)}</b>${chip(f.decision, f.clase)}</div>
      <div class="font-body-sm text-body-sm text-on-surface-variant">${lista(f.explicacion)}</div></div>`).join('')}</div>`;
}

function pintarReporte(r) {
  const bloques = r.bloques || [{ titulo: r.tipo ? `Consulta: ${r.consulta}` : '', nota: '', filas: r.filas }];
  return `<div class="flex flex-col gap-space-md">
    <div class="bg-surface-container-low rounded-lg p-space-md">
      <div class="font-label-sm text-label-sm uppercase text-secondary">${r.tipo ? 'Pregunta · ' + esc(r.tipo) : 'Situación ' + r.id}</div>
      <h3 class="font-headline-md text-headline-md text-on-surface">${esc(r.titulo || r.pregunta)}</h3>
      ${r.titulo ? `<p class="font-body-md text-body-md text-on-surface-variant">${esc(r.pregunta)}</p>` : ''}
      ${r.resumen ? `<p class="mt-2 font-body-md text-body-md bg-tertiary-fixed text-on-tertiary-fixed rounded-lg p-space-sm"><b>Conclusi&oacute;n del gemelo:</b> ${esc(r.resumen)}</p>` : ''}
    </div>
    ${bloques.map((b) => `<div class="flex flex-col gap-space-sm">
      ${b.titulo ? `<h4 class="font-headline-sm text-headline-sm text-on-surface">${esc(b.titulo)}</h4>` : ''}
      ${b.nota ? `<p class="font-body-sm text-body-sm text-on-surface-variant">${esc(b.nota)}</p>` : ''}
      ${pintarFilas(b.filas)}</div>`).join('')}</div>`;
}

// ---------------------------------------------------------------- entradas de cada situacion
// Solo describe los campos del formulario (presentacion). Que significan y que se decide con
// ellos lo hace Prolog: la pagina manda los valores tal cual a /api/situacion/N.
const PART = [['ana', 'Ana'], ['beto', 'Beto'], ['carla', 'Carla'], ['diego', 'Diego'], ['elena', 'Elena'], ['fer', 'Fer']];
const CRIT = [['mas_exactos', 'Más exactos'], ['menor_error_goles', 'Menor error de goles'], ['envio_mas_temprano', 'Envió primero'], ['ninguno', '(ninguno)']];
const CAMPOS = {
  1: { ayuda: 'Horas en segundos respecto a la hora PROGRAMADA de la semifinal s1 (14:00:00): -30 = 13:59:30, 10 = 14:00:10. Escribe «sin» si ese dato no existe.',
       campos: [['quien', 'Participante', PART, 'carla'], ['l', 'Goles local (México)', 'num', 1], ['v', 'Goles visitante (Argentina)', 'num', 0],
                ['inicio', 'Inicio real del partido (s)', 'txt', -30], ['srv', 'Hora del servidor (s)', 'txt', -10], ['disp', 'Hora de tu teléfono (s)', 'txt', -40]] },
  2: { ayuda: 'c2 terminó 1-1 a los 90\', 2-2 con tiempo extra y Argentina ganó en penales. Escribe tu pronóstico y cambia qué entiende cada quiniela por «terminó».',
       campos: [['l', 'Tu pronóstico: Argentina', 'num', 1], ['v', 'Tu pronóstico: Brasil', 'num', 1],
                ['of_cuenta', 'Oficina: marcador que cuenta', [['reglamentario', '90 minutos'], ['con_prorroga', 'Con tiempo extra']], 'reglamentario'],
                ['of_pen', 'Oficina: ¿penales definen ganador?', [['no', 'No'], ['si', 'Sí']], 'no'],
                ['pr_cuenta', 'Prepa: marcador que cuenta', [['reglamentario', '90 minutos'], ['con_prorroga', 'Con tiempo extra']], 'con_prorroga'],
                ['pr_pen', 'Prepa: ¿penales definen ganador?', [['no', 'No'], ['si', 'Sí']], 'si']] },
  3: { ayuda: 'Cambia cuándo llegó la anulación del gol de Yamal (c4) y si existe el registro oficial del partido; sin él solo quedan las dos APIs externas.',
       campos: [['var', 'Anulación del VAR', [['durante', 'Durante el partido (min 77)'], ['tras_final', 'Después del silbatazo final'], ['sin_var', 'No hubo anulación']], 'durante'],
                ['registro', 'Registro oficial de c4', [['si', 'Sí existe'], ['no', 'No existe']], 'si']] },
  4: { ayuda: 'Elige el orden de los criterios de desempate de cada quiniela. Si ninguno separa a dos participantes, Prolog reporta el empate en vez de inventar un orden.',
       campos: [['of_1', 'Oficina: 1.er criterio', CRIT, 'mas_exactos'], ['of_2', 'Oficina: 2.º criterio', CRIT, 'envio_mas_temprano'],
                ['pr_1', 'Prepa: 1.er criterio', CRIT, 'menor_error_goles'], ['pr_2', 'Prepa: 2.º criterio', CRIT, 'mas_exactos']] },
  5: { ayuda: 'Elige la quiniela, a quién hacerle la pregunta al revés y cuánto vale el bono de campeón: con un bono más chico o más grande cambia quién «depende» y quién «ya no puede».',
       campos: [['q', 'Quiniela', [['oficina', 'Oficina'], ['prepa', 'Prepa']], 'oficina'], ['quien', '¿Qué le falta a…?', PART, 'fer'],
                ['campeon', 'Bono de campeón (pts)', 'num', 5]] },
};

let sitActual = null;
function pintarCampos(n) {
  const def = CAMPOS[n];
  $('sit-form').hidden = false;
  $('sit-ayuda').textContent = def.ayuda;
  $('sit-campos').innerHTML = def.campos.map(([k, et, tipo, val]) => {
    const base = 'w-full bg-surface-container-lowest text-on-surface font-body-sm text-body-sm px-space-sm py-1.5 rounded-lg shadow-sm focus:outline-none';
    const ctl = Array.isArray(tipo)
      ? `<select name="${k}" class="${base}">${tipo.map(([v, t]) => `<option value="${esc(v)}" ${v === val ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select>`
      : `<input name="${k}" value="${esc(val)}" ${tipo === 'num' ? 'type="number" min="0"' : 'type="text"'} class="${base}">`;
    return `<label class="flex flex-col gap-1"><span class="font-label-sm text-label-sm text-on-surface-variant">${esc(et)}</span>${ctl}</label>`;
  }).join('');
}

function pintarEjecucion(e) {
  if (!e) return '';
  return `<div class="bg-primary-container text-inverse-on-surface rounded-lg p-space-md font-mono text-[12px] flex flex-col gap-1">
    <div class="flex flex-wrap justify-between gap-2"><span class="text-secondary-fixed font-bold">?- ${esc(e.consulta)}</span><span>${e.milisegundos} ms de inferencia en SWI-Prolog</span></div>
    <div class="text-on-primary-container">${e.hechos_cambiados.length ? 'Hechos cambiados para esta ejecución (se restauran al terminar):' : 'Sin cambios a los hechos: escenario base.'}</div>
    ${e.hechos_cambiados.map((h) => `<div>${esc(h)}</div>`).join('')}</div>`;
}

async function correr(tipo, n, destino, botones, query) {
  document.querySelectorAll(botones).forEach((b) => b.classList.toggle('ring-2', b.dataset[tipo === 'situacion' ? 'sit' : 'preg'] === String(n)));
  $(destino).innerHTML = '<p class="font-body-sm text-body-sm text-on-surface-variant p-space-md">Ejecutando en Prolog&hellip;</p>';
  const { status, datos } = await api(`${tipo}/${n}${query ? '?' + query : ''}`);
  $(destino).innerHTML = status === 200 ? pintarEjecucion(datos.ejecucion) + '<div class="h-3"></div>' + pintarReporte(datos)
                                        : `<p class="text-error">${esc(datos.error || 'Error')}</p>`;
}

function ejecutarSituacion() {
  const q = new URLSearchParams(new FormData($('sit-form'))).toString();
  correr('situacion', sitActual, 'sit-res', '.b-sit', q);
}

document.querySelectorAll('.b-sit').forEach((b) => b.addEventListener('click', () => {
  sitActual = b.dataset.sit; pintarCampos(sitActual); ejecutarSituacion();
}));
$('sit-form').addEventListener('submit', (ev) => { ev.preventDefault(); ejecutarSituacion(); });
document.querySelectorAll('.b-preg').forEach((b) => b.addEventListener('click', () => correr('pregunta', b.dataset.preg, 'preg-res', '.b-preg')));

// ---------------------------------------------------------------- pronostico
$('form-pron').addEventListener('submit', async (ev) => {
  ev.preventDefault();
  const cuerpo = { participante: $('p-part').value, partido: $('p-partido').value, local: +$('p-l').value, visitante: +$('p-v').value };
  const { status, datos } = await api('pronostico', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(cuerpo) });
  const caja = $('pron-res'); caja.hidden = false;
  if (status !== 200) { caja.className = 'rounded-lg p-space-md ' + ESTILO.mal; caja.textContent = datos.error || 'Error'; return; }
  const [dt, dc] = DECISION[datos.decision] || [datos.decision, 'info'];
  caja.className = 'rounded-lg p-space-md font-body-sm text-body-sm bg-surface-container-low';
  caja.innerHTML = `<div class="mb-1">${chip(dt, dc)} <b>${esc(datos.id)}</b></div>${lista(datos.explicacion)}`;
  refrescar();
});

$('b-reiniciar').addEventListener('click', async () => { await api('reiniciar', { method: 'POST' }); $('pron-res').hidden = true; refrescar(); });
$('sel-quiniela').addEventListener('change', () => { $('rk-detalle').hidden = true; cargarRanking(); });
$('sel-momento').addEventListener('change', cargarRanking);

// ---------------------------------------------------------------- vistas
function irA(vista) {
  ['dashboard', 'preguntas'].forEach((v) => { $('v-' + v).hidden = v !== vista; });
  document.querySelectorAll('.tab').forEach((t) => t.setAttribute('aria-selected', String(t.dataset.vista === vista)));
  history.replaceState(null, '', '#' + vista);
}
document.querySelectorAll('.tab').forEach((t) => t.addEventListener('click', () => irA(t.dataset.vista)));

async function refrescar() { await cargarEstado(); await Promise.all([cargarRanking(), cargarPartidos()]); }
refrescar().then(() => irA(location.hash === '#preguntas' ? 'preguntas' : 'dashboard'));
