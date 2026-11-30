// Prueba de contrato contra YouTube real (se ejecuta en GitHub Actions, que sí
// tiene acceso a YouTube). Comprueba que los filtros de la app hacen lo que
// dicen, que las sugerencias responden en el formato esperado y guarda las
// respuestas en tests/live/out/ para probar con ellas el analizador de la app.
//
// Uso: node tests/live/contrato.mjs params.json
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';

const params = JSON.parse(readFileSync(process.argv[2], 'utf8'));
const config = readFileSync(new URL('../../app/source/Config.brs', import.meta.url), 'utf8');
const web = config.slice(config.indexOf('function CfgWebClient'));
const version = /version: "([^"]+)"/.exec(web)[1];
const ua = /ua: "([^"]+)"/.exec(web)[1];
const OUT = new URL('./out/', import.meta.url);
mkdirSync(OUT, { recursive: true });

const results = [];
// GitHub muestra como mucho 10 anotaciones de cada nivel por paso: aquí solo los
// fallos; el informe completo y las muestras van al final en anotaciones largas.
const esc = (t) => String(t).replace(/%/g, '%25').replace(/\r/g, '%0D').replace(/\n/g, '%0A');
function record(name, ok, detail, required = true) {
  results.push({ name, ok, detail, required });
  if (!ok) console.log(`::${required ? 'error' : 'warning'} title=${name}::${esc('FALLO · ' + detail).slice(0, 4000)}`);
}
// Muestras reducidas de cada tipo de bloque, para las pruebas del analizador de la app.
const samples = {};
function slim(node, depth = 0) {
  if (Array.isArray(node)) return node.slice(0, 2).map((x) => slim(x, depth + 1));
  if (!node || typeof node !== 'object') return node;
  const out = {};
  for (const [k, v] of Object.entries(node)) {
    if (/^(trackingParams|loggingDirectives|accessibility|accessibilityData|accessibilityText|clickTrackingParams|commandMetadata|webCommandMetadata|menu|rendererContext|searchVideoResultEntityKey|inlinePlaybackEndpoint|expandableMetadata|avatar)$/.test(k)) continue;
    out[k] = depth > 14 ? '…' : slim(v, depth + 1);
  }
  return out;
}
function sample(kind, node) { if (!samples[kind]) samples[kind] = slim(node); }

async function search(query, p, hl = 'en', gl = 'US', continuation) {
  const body = { context: { client: { clientName: 'WEB', clientVersion: version, hl, gl } } };
  if (continuation) body.continuation = continuation; else { body.query = query; if (p !== undefined) body.params = p; }
  const r = await fetch('https://www.youtube.com/youtubei/v1/search?prettyPrint=false', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'User-Agent': ua, 'X-YouTube-Client-Name': '1', 'X-YouTube-Client-Version': version, Origin: 'https://www.youtube.com' },
    body: JSON.stringify(body),
  });
  if (r.status !== 200) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

const text = (n) => !n ? '' : typeof n === 'string' ? n : n.simpleText ?? n.content ?? (n.runs || []).map((x) => x.text).join('');

function collect(json) {
  const items = []; let cont = '';
  const walk = (node) => {
    if (Array.isArray(node)) return node.forEach(walk);
    if (!node || typeof node !== 'object') return;
    for (const [k, v] of Object.entries(node)) {
      if (['videoRenderer', 'channelRenderer', 'playlistRenderer', 'lockupViewModel', 'shortsLockupViewModel', 'reelItemRenderer'].includes(k)) {
        const variant = k === 'lockupViewModel' ? `lockup_${v.contentType}` : k === 'videoRenderer' && JSON.stringify(v.badges || v.thumbnailOverlays || '').includes('LIVE') ? 'videoRenderer_live' : k;
        sample(variant, { [k]: v });
      }
      if (k === 'videoRenderer' && v.videoId) {
        const live = (v.badges || []).some((b) => /LIVE/.test(JSON.stringify(b))) || (v.thumbnailOverlays || []).some((o) => o.thumbnailOverlayTimeStatusRenderer?.style === 'LIVE');
        items.push({ kind: 'video', id: v.videoId, title: text(v.title), when: text(v.publishedTimeText), views: text(v.viewCountText), len: text(v.lengthText), live });
      } else if (k === 'channelRenderer' && v.channelId) {
        items.push({ kind: 'channel', id: v.channelId, title: text(v.title) });
      } else if (k === 'playlistRenderer' && v.playlistId) {
        items.push({ kind: 'playlist', id: v.playlistId, title: text(v.title) });
      } else if (k === 'lockupViewModel' && v.contentId) {
        const t = String(v.contentType || '');
        const kind = /PLAYLIST|PODCAST/.test(t) ? 'playlist' : /CHANNEL/.test(t) ? 'channel' : /VIDEO/.test(t) ? 'video' : t;
        items.push({ kind, id: v.contentId, title: text(v.metadata?.lockupMetadataViewModel?.title), lockup: true });
      } else if ((k === 'shortsLockupViewModel' || k === 'reelItemRenderer')) {
        items.push({ kind: 'short', id: JSON.stringify(v).match(/"videoId":"([^"]+)"/)?.[1] });
      } else if (k === 'continuationItemRenderer') {
        cont = v.continuationEndpoint?.continuationCommand?.token || cont;
      }
      walk(v);
    }
  };
  walk(json);
  return { items, cont };
}

const UNIT = { second: 1, minute: 60, hour: 3600, day: 86400, week: 604800, month: 2592000, year: 31536000 };
function age(when) { const m = /(\d+)\s+(second|minute|hour|day|week|month|year)s?\s+ago/.exec(when || ''); return m ? +m[1] * UNIT[m[2]] : null; }
function views(v) {
  if (/no views/i.test(v || '')) return 0;
  const m = /([\d.,]+)\s*([KMB])?\s*(views|watching)/i.exec(v || ''); if (!m) return null;
  const n = parseFloat(m[1].replace(/,/g, '')); return Math.round(n * ({ K: 1e3, M: 1e6, B: 1e9 }[(m[2] || '').toUpperCase()] || 1));
}
function secs(len) { if (!len) return null; const p = len.split(':').map(Number); return p.reduce((a, b) => a * 60 + b, 0); }
function inversions(list, cmp) { let n = 0; for (let i = 1; i < list.length; i++) if (cmp(list[i - 1], list[i]) > 0) n++; return n; }

async function run(name, query, extra = {}) {
  try {
    const json = await search(query, params[name] ?? extra.params, extra.hl, extra.gl);
    writeFileSync(new URL(`${name}.json`, OUT), JSON.stringify(json));
    return collect(json);
  } catch (e) { record(name, false, `petición fallida: ${e.message}`); return null; }
}

const vids = (r) => r.items.filter((i) => i.kind === 'video' && !i.live);

// Base y forma del parámetro (%3D frente a =).
const base = await run('base', 'cooking');
if (base) {
  record('base', vids(base).length >= 5, `${vids(base).length} vídeos, ${base.items.length} elementos; tipos: ${[...new Set(base.items.map((i) => i.kind))].join(',')}; continuación: ${base.cont ? 'sí' : 'no'}`);
  // ¿YouTube da los mismos resultados si se repite la petición? Si no, comparar formas no sirve.
  const again = collect(await search('cooking', params.base));
  const raw = collect(await search('cooking', params.base.replace(/%3D/g, '=')));
  const ids = (r) => new Set(vids(r).slice(0, 10).map((i) => i.id));
  const overlap = (a, b) => [...ids(a)].filter((x) => ids(b).has(x)).length;
  record('params_forma', overlap(raw, base) >= overlap(again, base) - 2, `coincidencias en los 10 primeros: repetida ${overlap(again, base)}/10, con «=» ${overlap(raw, base)}/10`, false);
  if (base.cont) {
    const page2 = collect(await search('', undefined, 'en', 'US', base.cont));
    writeFileSync(new URL('base_page2.json', OUT), JSON.stringify(page2));
    record('continuacion', vids(page2).length >= 5, `página 2: ${vids(page2).length} vídeos`);
  }
}

// Orden.
// La app ya no genera este parámetro (orden por fecha): se prueba con su valor conocido.
params.sort_date = 'CAISAhAB';
const byDate = await run('sort_date', 'cooking');
if (byDate) {
  const ages = vids(byDate).slice(0, 10).map((i) => age(i.when)).filter((a) => a !== null);
  const recent = ages.filter((a) => a <= 30 * 86400).length;
  const inv = inversions(ages, (a, b) => a - b);
  // Informativo: YouTube quitó «ordenar por fecha» en 2025 y la app ya no lo ofrece.
  record('orden_fecha_retirado', ages.length >= 5 && recent >= Math.ceil(ages.length * 0.7) && inv <= 3, `edades (h): ${ages.map((a) => Math.round(a / 3600)).join(' ')} · recientes(≤30 d): ${recent}/${ages.length} · inversiones: ${inv}`, false);
}
const byViews = await run('sort_views', 'cooking');
if (byViews) {
  const v = vids(byViews).slice(0, 10).map((i) => views(i.views)).filter((x) => x !== null);
  const inv = inversions(v, (a, b) => b - a);
  const relV = base ? vids(base).slice(0, 10).map((i) => views(i.views)).filter((x) => x !== null) : [];
  const median = (a) => [...a].sort((x, y) => x - y)[Math.floor(a.length / 2)] || 0;
  record('orden_vistas', v.length >= 5 && inv <= 3 && median(v) >= median(relV), `vistas (M): ${v.map((x) => (x / 1e6).toFixed(1)).join(' ')} · inversiones: ${inv} · mediana ${(median(v) / 1e6).toFixed(1)} M frente a ${(median(relV) / 1e6).toFixed(1)} M por relevancia`);
}

// Fecha de subida.
const bounds = { date_hour: 3600, date_today: 86400, date_week: 7 * 86400, date_month: 31 * 86400, date_year: 366 * 86400 };
for (const [name, limit] of Object.entries(bounds)) {
  const r = await run(name, name === 'date_hour' || name === 'date_today' ? 'news' : 'cooking');
  if (!r) continue;
  const ages = vids(r).map((i) => age(i.when)).filter((a) => a !== null);
  // YouTube redondea ("1 day ago" puede ser hasta 47 h): margen de una unidad.
  const slack = limit <= 3600 ? 3 * 3600 : limit <= 86400 ? 86400 : limit <= 7 * 86400 ? 7 * 86400 : limit;
  const over = ages.filter((a) => a > limit + slack).length;
  // «Última hora» de YouTube cuela a veces algún vídeo de horas antes (hasta un 20 %);
  // la app los descarta por su fecha (SearchKeepByDate).
  record(name, ages.length >= 3 && over <= Math.max(1, Math.floor(ages.length / 5)), `${ages.length} con fecha · fuera de rango: ${over} · edades (h): ${ages.slice(0, 12).map((a) => Math.round(a / 3600)).join(' ')}`);
}

// Duración.
const durs = { dur_short: [0, 240], dur_medium: [240, 1200], dur_long: [1200, Infinity] };
for (const [name, [lo, hi]] of Object.entries(durs)) {
  const r = await run(name, 'cooking');
  if (!r) continue;
  const s = vids(r).map((i) => secs(i.len)).filter((x) => x !== null);
  const bad = s.filter((x) => x < lo - 1 || x > hi + 1).length;
  record(name, s.length >= 5 && bad === 0, `${s.length} vídeos · fuera de rango: ${bad} · duraciones (min): ${s.slice(0, 12).map((x) => (x / 60).toFixed(1)).join(' ')}`);
}

// Tipo.
const live = await run('live', 'news');
if (live) { const n = live.items.filter((i) => i.live).length; record('tipo_directo', n >= 3, `${n} en directo de ${live.items.length}`); }
const channel = await run('channel', 'cooking');
if (channel) { const n = channel.items.filter((i) => i.kind === 'channel').length; record('tipo_canal', n >= 3, `${n} canales de ${channel.items.length} · formatos: ${[...new Set(channel.items.map((i) => i.kind + (i.lockup ? '(lockup)' : '')))].join(',')}`); }
const playlist = await run('playlist', 'cooking');
if (playlist) { const n = playlist.items.filter((i) => i.kind === 'playlist').length; record('tipo_lista', n >= 3, `${n} listas de ${playlist.items.length} · formatos: ${[...new Set(playlist.items.map((i) => i.kind + (i.lockup ? '(lockup)' : '')))].join(',')}`); }

// Combinación: más recientes + este mes + 4-20 min.
const combo = await run('combo', 'cooking');
if (combo) {
  const v = vids(combo);
  const s = v.map((i) => secs(i.len)).filter((x) => x !== null);
  const a = v.map((i) => age(i.when)).filter((x) => x !== null);
  record('combinado', v.length >= 3 && s.every((x) => x >= 239 && x <= 1201) && a.filter((x) => x > 62 * 86400).length <= 1, `${v.length} vídeos · duraciones (min): ${s.slice(0, 8).map((x) => (x / 60).toFixed(1)).join(' ')} · edades (d): ${a.slice(0, 8).map((x) => Math.round(x / 86400)).join(' ')}`);
}

// Resultados en español (como la Roku de un usuario hispanohablante).
const es = await run('es_base', 'pan casero', { params: params.base, hl: 'es', gl: 'MX' });
if (es) record('espanol', vids(es).length >= 5, `${vids(es).length} vídeos · ejemplo de fecha: «${vids(es)[0]?.when}» · vistas: «${vids(es)[0]?.views}»`);

// Sugerencias: la app usa el cliente «firefox» con ie/oe=utf-8 (YtSuggest); el
// cliente «youtube» se comprueba solo como alternativa informativa.
for (const [name, url] of [
  ['sugerencias_youtube', 'https://suggestqueries-clients6.youtube.com/complete/search?client=youtube&ds=yt&xhr=t&ie=utf-8&oe=utf-8&hl=es&gl=MX&q=pan%20cas'],
  ['sugerencias_acentos', 'https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&ie=utf-8&oe=utf-8&hl=es&gl=MX&q=canci%C3%B3n%20de'],
  ['sugerencias_firefox', 'https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&ie=utf-8&oe=utf-8&hl=es&gl=MX&q=pan%20cas'],
]) {
  try {
    const r = await fetch(url, { headers: { 'User-Agent': ua } });
    const body = await r.text();
    writeFileSync(new URL(`${name}.txt`, OUT), body);
    samples[name] = body.slice(0, 3000);
    let list = [];
    try {
      const j = JSON.parse(body.slice(body.indexOf('['), body.lastIndexOf(']') + 1));
      list = (j[1] || []).map((x) => (Array.isArray(x) ? x[0] : x)).filter((x) => typeof x === 'string');
    } catch { /* formato inesperado */ }
    const accentsOk = name !== 'sugerencias_acentos' || list.some((x) => x.includes('canción'));
    record(name, r.status === 200 && list.length >= 3 && accentsOk, `HTTP ${r.status} · ${r.headers.get('content-type')} · ${list.length} sugerencias: ${list.slice(0, 5).join(' | ')} · inicio: ${JSON.stringify(body.slice(0, 80))}`, name !== 'sugerencias_youtube');
  } catch (e) { record(name, false, `petición fallida: ${e.message}`, name !== 'sugerencias_youtube'); }
}

const failed = results.filter((r) => !r.ok && r.required);
const summary = ['| Comprobación | Resultado | Detalle |', '|---|---|---|', ...results.map((r) => `| ${r.name} | ${r.ok ? '✅' : r.required ? '❌' : '⚠️'} | ${r.detail.replace(/\|/g, '/')} |`)].join('\n');
writeFileSync(new URL('informe.md', OUT), summary + '\n');
if (process.env.GITHUB_STEP_SUMMARY) writeFileSync(process.env.GITHUB_STEP_SUMMARY, `## Contrato con YouTube\n\n${summary}\n`, { flag: 'a' });
writeFileSync(new URL('muestras.json', OUT), JSON.stringify(samples));
console.log(`::notice title=INFORME (${results.length - failed.length}/${results.length} correctas)::${esc(results.map((r) => `${r.ok ? 'OK ' : r.required ? 'FALLO ' : 'AVISO '}${r.name}: ${r.detail}`).join('\n'))}`);
console.log(`::notice title=TIPOS DE BLOQUE::${Object.keys(samples).join(', ')}`);
process.exit(failed.length ? 1 : 0);
