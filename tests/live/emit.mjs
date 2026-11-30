// Publica tests/live/out/muestras.json como anotaciones de 3500 caracteres (GitHub
// corta cada anotación a ~4 KB y admite 10 por paso). Uso: node emit.mjs <paso>
// El paso N emite los trozos N*10 a N*10+9. Formato del título: "TROZO i/total".
import { readFileSync, existsSync } from 'node:fs';
const file = new URL('./out/muestras.json', import.meta.url);
if (!existsSync(file)) process.exit(0);
const data = readFileSync(file, 'utf8');
const size = 3500;
const total = Math.ceil(data.length / size);
const step = Number(process.argv[2] || 0);
const esc = (t) => t.replace(/%/g, '%25').replace(/\r/g, '%0D').replace(/\n/g, '%0A');
for (let i = step * 10; i < Math.min(total, step * 10 + 10); i++) {
  console.log(`::notice title=TROZO ${i}/${total}::${esc(data.slice(i * size, (i + 1) * size))}`);
}
