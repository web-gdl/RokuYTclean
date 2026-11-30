// Comprueba los XML de app/components: cada nodo debe existir (de Roku o propio)
// y cada atributo debe ser un campo de ese nodo (o de los que hereda) o de la
// interfaz del componente propio. BrighterScript no valida esto.
// Uso: node tests/check-xml.mjs
import { readFileSync, readdirSync } from 'node:fs';
import { createRequire } from 'node:module';
const require = createRequire(new URL('../tools/', import.meta.url));
const data = require('brighterscript/dist/roku-types/data.json');
const dir = new URL('../app/components/', import.meta.url);

const nodes = {};
for (const [k, v] of Object.entries(data.nodes)) nodes[k.toLowerCase()] = v;
const builtinFields = (name, seen = new Set()) => {
  const n = nodes[name.toLowerCase()]; if (!n || seen.has(name)) return null;
  seen.add(name);
  const out = new Set((n.fields || []).map((f) => f.name.toLowerCase()));
  for (const f of n.interfaces || []) for (const x of f.fields || []) out.add(x.name.toLowerCase());
  const parent = n.extends?.name;
  if (parent) { const p = builtinFields(parent, seen); if (p) p.forEach((x) => out.add(x)); }
  return out;
};
// Campos que Roku documenta en Node/Group pero que data.json a veces omite.
const common = ['id', 'translation', 'visible', 'opacity', 'rotation', 'scale', 'scalerotatecenter', 'inheritparenttransform', 'inheritparentopacity', 'clippingrect', 'renderpass', 'muteaudioguide', 'enablerenderTracking'.toLowerCase(), 'focusable', 'focusedchild', 'role', 'change'];

const files = readdirSync(dir).filter((f) => f.endsWith('.xml'));
const custom = {};
for (const f of files) {
  const x = readFileSync(new URL(f, dir), 'utf8');
  const m = /<component\s+name="([^"]+)"\s+extends="([^"]+)"/.exec(x);
  if (!m) continue;
  const fields = new Set([...x.matchAll(/<field\s+id="([^"]+)"/g)].map((r) => r[1].toLowerCase()));
  custom[m[1].toLowerCase()] = { extends: m[2], fields, file: f };
}
const fieldsOf = (name) => {
  const c = custom[name.toLowerCase()];
  if (c) { const base = fieldsOf(c.extends) || new Set(); c.fields.forEach((x) => base.add(x)); return base; }
  return builtinFields(name);
};

let errors = 0;
for (const f of files) {
  const x = readFileSync(new URL(f, dir), 'utf8');
  const children = x.slice(x.indexOf('<children>') + 1);
  if (x.indexOf('<children>') < 0) continue;
  for (const m of children.matchAll(/<([A-Za-z][A-Za-z0-9_]*)((?:\s+[A-Za-z_:][\w:.-]*="[^"]*")*)\s*\/?>/g)) {
    const tag = m[1];
    if (tag === 'children') continue;
    const fields = fieldsOf(tag);
    if (!fields) { console.log(`${f}: nodo desconocido <${tag}>`); errors++; continue; }
    for (const a of m[2].matchAll(/([A-Za-z_:][\w:.-]*)="/g)) {
      const attr = a[1].toLowerCase();
      if (!fields.has(attr) && !common.includes(attr)) { console.log(`${f}: <${tag}> no tiene el campo «${a[1]}»`); errors++; }
    }
  }
}
console.log(errors ? `${errors} problemas en los XML` : `XML correctos (${files.length} componentes)`);
process.exit(errors ? 1 : 0);
