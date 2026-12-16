import { defineConfig } from 'vite';
import { copyFileSync, mkdirSync } from 'node:fs';

// Keep the unmodified GPL worker and its companion WASM side by side.
mkdirSync('public', { recursive: true });
for (const ext of ['js', 'wasm']) {
  const file = 'stockfish-19-lite-single.' + ext;
  copyFileSync('node_modules/stockfish/bin/' + file, 'public/' + file);
}
copyFileSync('node_modules/stockfish/Copying.txt', 'public/stockfish-GPL.txt');
export default defineConfig({
  base: '/THEBOBSBATH/',
  build: { target: 'es2022', assetsInlineLimit: 0 },
  worker: { format: 'es' },
});
