// Roblox's sounds, groups and effects for a web page, so Ears.luau can run as it is.  Files are ours (tools/sounds.py); water is made here, because
// the recordings in the game belong to Roblox's own library
'use strict'
const Sounds = (() => {
	const AC = window.AudioContext || window.webkitAudioContext, ctx = new AC({ latencyHint: 'interactive' })
	const files = {}, byId = {}; let master
	const db = v => 10 ** (v / 20)
	master = ctx.createGain(); const last = ctx.createDynamicsCompressor(); last.threshold.value = -1; last.knee.value = 0; last.ratio.value = 20; last.attack.value = .001; last.release.value = .06; const trim = ctx.createGain(); trim.gain.value = .92; master.connect(last); last.connect(trim); trim.connect(ctx.destination)
	const noise = n => { const b = ctx.createBuffer(1, n, ctx.sampleRate), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1; return b }
	// a leg pushing through water: a rush that swells and falls, with bubbles in it
	const splash = len => {
		const n = Math.ceil(len * ctx.sampleRate), b = ctx.createBuffer(1, n, ctx.sampleRate), d = b.getChannelData(0), s = ctx.sampleRate; let lo = 0, lo2 = 0
		for (let i = 0; i < n; i++) { const t = i / n, a = Math.sin(Math.PI * Math.min(1, t * 1.02)) ** 1.5 * (1 - .45 * t), w = 2 * Math.PI * (380 + 900 * (1 - t)) / s; lo += w * (Math.random() * 2 - 1 - lo); lo2 += w * .6 * (lo - lo2); d[i] = (lo * .55 + (lo - lo2) * .8) * a * .5 }
		for (let k = 0; k < len * 16; k++) { const at = Math.floor((.1 + .75 * Math.random()) * n), f = 420 + Math.random() * 900, m = Math.floor(s * (.02 + Math.random() * .035)); for (let i = 0; i < m && at + i < n; i++) { const t = i / m; d[at + i] += Math.sin(2 * Math.PI * (f + f * .8 * t) * i / s) * Math.sin(Math.PI * t) * .05 } }
		return b
	}
	// your own steps, made here too: the thud of a shoe, what carpet or grass does under it, something hard.  By the number of the recording the game uses
	const burst = (len, f, soft, seed) => { const s = ctx.sampleRate, n = Math.ceil(len * s), b = ctx.createBuffer(1, n, s), d = b.getChannelData(0); let a = 0, c = 0; for (let i = 0; i < n; i++) { const t = i / s, w = Math.min(1, 2 * Math.PI * f / s); a += w * (Math.random() * 2 - 1 - a); c += w * (a - c); d[i] = (soft ? a - c * .6 : c) * Math.min(1, t / (soft ? .02 : .002)) * Math.exp(-t / (len * .17)) } let m = 0; for (const v of d) m = Math.max(m, Math.abs(v)); for (let i = 0; i < n; i++) d[i] *= .3 / m; return b }
	const made = {}, make = (id, a, b) => { const k = id + ':' + a; return made[k] || (made[k] = id >= 9120609000 && id < 9120610000 ? splash(b - a) : id < 9114530000 && id > 9114520000 ? burst(.42, 190, false) : id > 9118000000 && id < 9119000000 ? burst(.2, 1500, false) : burst(Math.max(.1, b - a), 2400, true)) }
	const quietly = { 9114523636: .74, 9114523612: .78, 9114523629: 1.27, 9114523161: .85, 9114523358: 1.3, 9114523345: 1.4, 9114523351: 1.69 } // those recordings aren't equally loud, ours are
	class Effect extends Inst {
		constructor(k) {
			super(k)
			if (k === 'EqualizerSoundEffect') {
				const q = (type, f) => { const b = ctx.createBiquadFilter(); b.type = type; b.frequency.value = f; return b }
				this.lo = q('lowshelf', 400); this.mid = q('peaking', 1300); this.mid.Q.value = .5; this.hi = q('highshelf', 3800); this.lo.connect(this.mid); this.mid.connect(this.hi); this.in = this.lo; this.out = this.hi
			} else if (k === 'CompressorSoundEffect') { this.in = ctx.createDynamicsCompressor(); this.in.knee.value = 0; this.out = ctx.createGain(); this.in.connect(this.out); this.set() }
			else if (k === 'ReverbSoundEffect') {
				this.in = ctx.createGain(); this.out = ctx.createGain(); this.wet = ctx.createGain(); const c = ctx.createConvolver(), n = Math.floor(ctx.sampleRate * 2.2), b = ctx.createBuffer(2, n, ctx.sampleRate)
				for (let h = 0; h < 2; h++) { const d = b.getChannelData(h); let l = 0; for (let i = 0; i < n; i++) { const t = i / ctx.sampleRate; l += .35 * (Math.random() * 2 - 1 - l); d[i] = l * Math.exp(-t * 3.2) * Math.min(1, t / .02) } }
				c.buffer = b; this.in.connect(this.out); this.in.connect(c); c.connect(this.wet); this.wet.connect(this.out); this.wet.gain.value = 0
			}
		}
		to(p, v) { if (p.last !== v) { p.last = v; p.setTargetAtTime(v, ctx.currentTime, .012) } }
		set $LowGain(v) { if (this.lo) this.to(this.lo.gain, v) } set $MidGain(v) { if (this.mid) this.to(this.mid.gain, v) } set $HighGain(v) { if (this.hi) this.to(this.hi.gain, v) }
		set $Threshold(v) { this.th = v; this.set() } set $GainMakeup(v) { this.up_ = v; this.set() }
		set $Attack(v) { this.in.attack.value = v } set $Release(v) { this.in.release.value = v }
		// browsers turn a compressor up by themselves; take that off again
		set() { if (!this.th) return; this.in.threshold.value = this.th; this.in.ratio.value = 20; this.out.gain.value = db((this.up_ || 0) + this.th * .95 * .6) }
		set $WetLevel(v) { if (this.wet) this.wet.gain.value = db(v) }
		$Clone(s) { const c = new Effect(s.kind); if (s.wet) c.wet.gain.value = s.wet.gain.value; return c }
		get $Parent() { return this.up } set $Parent(p) { this.up = p; if (p) { p.kids.push(this); if (p.wire) p.wire() } }
	}
	class Group extends Inst {
		constructor() { super('SoundGroup'); this.in = ctx.createGain(); this.out = ctx.createGain(); this.in.connect(this.out); this.out.connect(master) }
		wire() { this.in.disconnect(); let at = this.in; for (const e of this.kids.filter(k => k instanceof Effect).sort((a, b) => (a.$Priority || 0) - (b.$Priority || 0))) { try { e.out.disconnect() } catch (x) { } at.connect(e.in); if (e.wet) e.wet.connect(e.out); at = e.out } at.connect(this.out) }
		get $Parent() { return this.up } set $Parent(p) { this.up = p; if (p) p.kids.push(this); this.out.disconnect(); this.out.connect(p instanceof Group ? p.in : master) }
	}
	class Sound extends Inst {
		constructor() { super('Sound'); this.g = ctx.createGain(); this.g.gain.value = 0; this.vol = 0; this.speed = 1; this.pos = 0; this.src = null; this.from = 0 }
		get $SoundId() { return this.id } set $SoundId(v) { this.id = v; const n = byId[+v.replace(/\D/g, '')]; this.file = n; this.num = +v.replace(/\D/g, ''); this.b = files[n] || (this.num > 9e9 && this.num < 1e10 ? make(this.num, 0, .42) : undefined) }
		get $SoundGroup() { return this.grp } set $SoundGroup(v) { this.grp = v; this.wire() }
		wire() { const e = this.kids.find(k => k instanceof Effect); this.g.disconnect(); if (e) { e.out.disconnect(); this.g.connect(e.in); e.out.connect(this.grp ? this.grp.in : master) } else this.g.connect(this.grp ? this.grp.in : master) }
		get $PlaybackRegion() { return this.reg } set $PlaybackRegion(v) { this.reg = v; if (!this.file) { this.b = make(this.num, v.a, v.b); this.shift = v.a } }
		get $Volume() { return this.vol } set $Volume(v) { if (v !== this.vol) { this.vol = v; this.g.gain.setTargetAtTime(v, ctx.currentTime, .006) } }
		get $TimeLength() { return this.b ? this.b.duration : 0 }
		get where() { return this.src ? this.pos + (ctx.currentTime - this.t0) * this.speed : this.pos }
		get $IsPlaying() { if (this.src && !this.$Looped && this.where >= (this.reg && !this.shift ? this.reg.b : this.b.duration) - 1e-3) this.halt(); return !!this.src }
		get $TimePosition() { const w = this.where; return (this.$Looped && this.b ? w % this.b.duration : w) + (this.shift || 0) }
		set $TimePosition(v) { v -= this.shift || 0; if (this.src) this.begin(v); else this.pos = v }
		get $PlaybackSpeed() { return this.speed } set $PlaybackSpeed(v) { if (v === this.speed) return; if (this.src) { this.pos = this.where; this.t0 = ctx.currentTime; this.src.playbackRate.value = v } this.speed = v }
		halt() { if (this.src) { const s = this.src; this.src = null; try { s.stop() } catch (e) { } s.disconnect() } }
		begin(at) {
			this.halt(); if (!this.b) return
			const s = ctx.createBufferSource(), d = this.b.duration; s.buffer = this.b; s.loop = !!this.$Looped; s.playbackRate.value = this.speed; s.connect(this.g)
			if (s.loop) at = (at % d + d) % d; else at = Math.min(Math.max(0, at), d)
			if (this.reg && !this.shift) s.start(0, at, Math.max(0, this.reg.b - at)); else s.start(0, at)
			this.src = s; this.pos = at; this.t0 = ctx.currentTime
		}
		$Play(s) { s.g.gain.cancelScheduledValues(ctx.currentTime); s.g.gain.setValueAtTime(s.vol, ctx.currentTime); s.begin(s.reg && !s.shift ? s.reg.a : 0) }
		$Stop(s) { if (!s.src) return; s.halt(); s.pos = 0 }
		$Clone(s) { const c = new Sound(); c.$Name = s.$Name; c.$SoundId = s.id; c.$Looped = s.$Looped; if (s.reg) c.$PlaybackRegion = s.reg; c.$SoundGroup = s.grp; c.$Volume = s.vol; return c }
	}
	const plain = G.$Instance.$new
	G.$Instance.$new = k => k === 'Sound' ? new Sound() : k === 'SoundGroup' ? new Group() : /SoundEffect$/.test(k) ? new Effect(k) : plain(k)
	// the pools: water lapping, and drops from a long way up
	let lap, lapGain, nextDrop = 0, hall
	const pools = (wet, near) => {
		if (!lap) {
			lap = ctx.createBufferSource(); lap.buffer = noise(ctx.sampleRate * 6); lap.loop = true; const f = ctx.createBiquadFilter(); f.type = 'bandpass'; f.frequency.value = 520; f.Q.value = .8
			const lfo = ctx.createOscillator(), deep = ctx.createGain(), sway = ctx.createGain(); lfo.frequency.value = .37; deep.gain.value = .5; sway.gain.value = .5; lfo.connect(deep); deep.connect(sway.gain); lfo.start()
			lapGain = ctx.createGain(); lapGain.gain.value = 0; lap.connect(f); f.connect(sway); sway.connect(lapGain); lapGain.connect(master); lap.start(); hall = new Effect('ReverbSoundEffect'); hall.$WetLevel = -2; hall.out.connect(master)
		}
		lapGain.gain.setTargetAtTime(.035 * Math.max(wet, near), ctx.currentTime, .3)
		if (wet > .5 && ctx.currentTime > nextDrop) {
			nextDrop = ctx.currentTime + 1.5 + Math.random() ** 2 * 9; const o = ctx.createOscillator(), g = ctx.createGain(), t = ctx.currentTime, f = 700 + Math.random() * 900
			o.frequency.setValueAtTime(f, t); o.frequency.exponentialRampToValueAtTime(f * 1.9, t + .05); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.03 + Math.random() * .04, t + .004); g.gain.exponentialRampToValueAtTime(.0004, t + .11); o.connect(g); g.connect(hall.in); o.start(t); o.stop(t + .13)
		}
	}
	return {
		ctx, files, byId, pools, out: trim,
		load: (name, data) => new Promise((ok, no) => ctx.decodeAudioData(data, b => { files[name] = b; ok() }, no)),
	}
})()
