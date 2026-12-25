// What the game puts on the player's screen, drawn as page elements. The game says where everything goes; this only follows.
const list = x => Array.isArray(x) ? x : Object.values(x || {});
const rgba = (c, t) => `rgba(${c[0]},${c[1]},${c[2]},${Math.max(0, 1 - t)})`;
const WEIGHT = { Light: 300, Regular: 400, Medium: 500, SemiBold: 600, Bold: 700, Heavy: 900 };
const FACE = { SpecialElite: '"American Typewriter","Courier New",monospace', Merriweather: 'Georgia,serif', PermanentMarker: '"Marker Felt","Comic Sans MS",cursive', HighwayGothic: '"Arial Narrow","Helvetica Neue",Arial,sans-serif' };

export function createHud(root) {
  let W = 1280, H = 720, last = '', later = [], at = 0, next = null, timer = 0;
  const stage = document.createElement('div');
  stage.className = 'hudstage';
  root.appendChild(stage);

  function put(n, parent, inList) {
    const d = document.createElement('div'), S = d.style;
    parent.appendChild(d);
    const size = list(n.size), pos = list(n.pos), anchor = list(n.anchor);
    S.width = `calc(${size[0] * 100}% + ${size[1]}px)`;
    S.height = `calc(${size[2] * 100}% + ${size[3]}px)`;
    if (inList) { S.position = 'relative'; S.flex = 'none'; } else { S.left = `calc(${pos[0] * 100}% + ${pos[1]}px)`; S.top = `calc(${pos[2] * 100}% + ${pos[3]}px)`; }
    S.transform = `translate(${inList ? 0 : -anchor[0] * 100}%,${inList ? 0 : -anchor[1] * 100}%) rotate(${n.rot}deg)` + (n.scale ? ` scale(${n.scale})` : '');
    S.transformOrigin = n.scale ? `${anchor[0] * 100}% ${anchor[1] * 100}%` : '50% 50%';
    S.zIndex = n.z;
    if (n.bt < 1) S.background = rgba(list(n.bg), n.bt);
    if (n.clip) S.overflow = 'hidden';
    if (n.corner) S.borderRadius = n.corner[0] ? `${n.corner[0] * 100}%` : `${n.corner[1]}px`;
    if (n.stroke) S.boxShadow = `0 0 0 ${n.stroke.w}px ${rgba(list(n.stroke.col), n.stroke.t)}`;
    if (n.grad) {
      const g = `linear-gradient(${n.grad.rot + 90}deg,${list(n.grad.s).map(([t, v]) => `rgba(0,0,0,${1 - v}) ${t * 100}%`).join(',')})`;
      S.webkitMaskImage = g; S.maskImage = g;
      const c = list(n.grad.c);
      if (n.bt < 1 && c.some(k => k[1] < 1 || k[2] < 1 || k[3] < 1)) S.background = `linear-gradient(${n.grad.rot + 90}deg,${c.map(k => `rgba(${k[1] * n.bg[0]},${k[2] * n.bg[1]},${k[3] * n.bg[2]},${1 - n.bt}) ${k[0] * 100}%`).join(',')})`;
    }
    if (n.list) {
      S.display = 'flex'; S.gap = n.list.pad + 'px';
      const across = n.list.dir === 'Horizontal', key = { Center: 'center', Left: 'flex-start', Right: 'flex-end', Top: 'flex-start', Bottom: 'flex-end' };
      S.flexDirection = across ? 'row' : 'column';
      S.justifyContent = key[across ? n.list.h : n.list.v]; S.alignItems = key[across ? n.list.v : n.list.h];
    }
    if (n.text) {
      const t = document.createElement('div'), T = t.style;
      d.appendChild(t);
      t.textContent = n.text;
      const family = String(n.font).split('/').pop().replace('.json', '');
      T.fontFamily = FACE[family] || '"Helvetica Neue",Arial,sans-serif';
      T.fontWeight = WEIGHT[n.weight] || 400; T.color = rgba(list(n.tc), n.tt); T.whiteSpace = n.wrap || n.scaled ? 'normal' : 'nowrap';
      if (n.st < 1) { const c = rgba(list(n.sc), n.st); T.textShadow = `1px 0 ${c},-1px 0 ${c},0 1px ${c},0 -1px ${c}`; }
      T.lineHeight = 1.25; T.textAlign = { Left: 'left', Right: 'right', Center: 'center' }[n.ax]; T.width = n.wrap || n.scaled ? '100%' : 'max-content';
      T.fontSize = n.ts * 0.8 + 'px';
      const x = { Left: '0%', Center: '50%', Right: '100%' }[n.ax], y = { Top: '0%', Center: '50%', Bottom: '100%' }[n.ay];
      T.left = x; T.top = y; T.transform = `translate(-${x},-${y})`;
      if (n.scaled) later.push([n, d, t]);
    }
    for (const k of list(n.kids).sort((x, y) => x.order - y.order)) put(k, d, !!n.list);
  }

  function build(s) {
    const text = JSON.stringify(s);
    if (text === last) return;
    last = text; later = []; W = s.w; H = s.h;
    stage.textContent = '';
    stage.style.width = W + 'px'; stage.style.height = H + 'px';
    for (const g of list(s.guis).sort((x, y) => x.order - y.order)) {
      const d = document.createElement('div');
      stage.appendChild(d);
      d.style.cssText = `inset:0;z-index:${g.order};isolation:isolate`;
      for (const k of list(g.kids)) put(k, d, false);
    }
    // Roblox's scaled text: as big as goes in
    for (const [n, d, t] of later) {
      let v = Math.min(n.max || 100, d.clientHeight);
      const set = () => { t.style.fontSize = v * 0.8 + 'px'; };
      set();
      while (v > (n.min || 5) && (t.scrollHeight > d.clientHeight + 1 || t.scrollWidth > d.clientWidth + 1)) { v -= v > 40 ? 4 : 1; set(); }
    }
  }
  return {
    // six times a second is as often as anybody reads
    show(s) {
      next = s;
      if (timer) return;
      timer = setTimeout(() => { timer = 0; at = performance.now(); build(next); }, Math.max(0, 160 - (performance.now() - at)));
    },
    fit(w, h) { stage.style.transform = `scale(${w / W},${h / H})`; },
  };
}
