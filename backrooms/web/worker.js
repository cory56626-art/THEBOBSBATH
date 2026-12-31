'use strict'
importScripts('rt.js', 'game.js', 'server.js', 'baker.js')
let run = null
onmessage = e => {
	const m = e.data
	if (m.t === 'be') { run = m.what === 'server' ? Server((o, move) => postMessage(o, move || [])) : (b => q => postMessage(...b(q.px, q.pz)))(Baker(m.shapes)); return }
	run(m)
}
