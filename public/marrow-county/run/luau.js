// A Luau machine, out of vendor/. Everything is one plain call: run(source, name) gives back a Luau function, and
// calling one gives a list of what it returned.
import { Module } from './vendor/luau-glue.js';

export async function openLuau(wasmBinary) {
  const L = { LUA_VALUE: Symbol('LuaValue'), JS_VALUE: Symbol('JsValue'), JS_MUTABLE: Symbol('JsMutable'), JS_INDEXABLE: Symbol('JsIndexable'),
    securityTransmitList: new Map(), options: new Map([['LUA_IMPLICIT_ARRAYS_TO_JS_ARRAYS', false]]), states: [] };
  const module = await WebAssembly.compile(wasmBinary);
  L.instantiateWasm = (imports, done) => { WebAssembly.instantiate(module, imports).then(done); };
  Object.assign(L, await Module(L));
  const idx = 1;
  const st = L.states[idx] = { luaValueCache: new Map(), jsValueCache: new Map(), jsValueReverse: new Map(), transactionData: {}, nextJSRef: -1, nextTXKey: 0 };
  const state = L._makeLuaState(idx);
  const env = st.env;
  const tx = v => { const k = st.nextTXKey++; st.transactionData[k] = v; return k; };
  const top = () => {
    const k = L._getLuaValue(state, -1);
    const v = JSON.parse(st.transactionData[k]);
    delete st.transactionData[k];
    return L.luauToJsValue(idx, state, v);
  };
  function call(f, ...args) {
    const d = f[L.LUA_VALUE];
    const k = tx(args);
    const status = L._luaPcall(d.state, d.ref, k);
    const ret = st.transactionData[k];
    delete st.transactionData[k];
    if (status !== 0) throw new Error(ret && ret[0] ? String(ret[0].error ?? ret[0].value) : 'Luau gave up without saying why');
    return ret.map(v => L.luauToJsValue(idx, state, v));
  }
  function run(source, name) {
    const status = L._luauLoad(state, tx(source), tx(name));
    const got = top();
    if (status !== 0) throw new Error(String(got));
    return got;
  }
  // gives a value (and so every vector, if it's one) a metatable. The call takes one more off Luau's stack than it put on,
  // so the top of the stack goes back to where it was: the third word of a lua_State
  function setMeta(value, meta) {
    const top_ = new Uint32Array(L.heap().buffer, state, 4)[2];
    L.ccall('setrawmetatable', 'void', ['number', 'number', 'number'], [state, value[L.LUA_VALUE].ref, meta[L.LUA_VALUE].ref]);
    new Uint32Array(L.heap().buffer, state, 4)[2] = top_;
  }
  return { setMeta, L, state, env, call, run, heap: () => L.heap() };
}
