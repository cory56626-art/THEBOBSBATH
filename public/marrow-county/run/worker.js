import { createLoop } from './loop.js';
const take = createLoop(m => postMessage(m), import.meta.url);
onmessage = e => take(e.data);
postMessage({ kind: 'here' });
