// run_check.js — driver di test locale per LibreriaTracker
// ---------------------------------------------------------------------------
// FASE 1: controllo SINTATTI dei 5 file dell'addon (fengari, Lua 5.3;
//         l'addon e' scritto in Lua 5.1-wow, compatibile).
// FASE 2: esecuzione dei file in uno stato Lua unico con il MOCK del client
//         (wow_mock.lua), poi la suite di simulazione (check_suite.lua).
//
// Uscita: righe "PASS ..." / "FAIL ..." / "UNCONFIRMED ...", riepilogo,
//         exit code 0 se tutto verde (altrimenti 1).
//
// Uso:  node run_check.js [cartella-addon]
//       (default: cartella AddOns del client Forever)
// ---------------------------------------------------------------------------

const fs = require("fs");
const path = require("path");
const fengari = require("fengari");
const { lauxlib, lua, lualib, to_jsstring, to_luastring } = fengari;

const ADDON_DIR = process.argv[2] ||
  "C:\\Program Files (x86)\\World of Warcraft\\_forever_\\Interface\\AddOns\\LibreriaTracker";
const TEST_DIR = __dirname;
const ADDON_FILES = ["Data.lua", "MapIDs.lua", "Lang.lua", "Core.lua", "UI.lua", "MapButton.lua", "ZoneNotice.lua", "Commands.lua"];

// --------------------------------------------------------- capture stdout
// fengari (Node) scrive con process.stdout.write -> intercettiamo e
// catturiamo le righe per il report finale (le facciamo anche passare
// al terminale).
const captured = [];
const realWrite = process.stdout.write;
process.stdout.write = function (chunk, enc, cb) {
  try {
    captured.push(typeof chunk === "string" ? chunk : Buffer.from(chunk).toString("utf8"));
  } catch (e) { /* ignore */ }
  return realWrite.call(process.stdout, chunk, enc, cb);
};
const line = (s) => { realWrite.call(process.stdout, s + "\n"); };

function newstate() {
  const L = lauxlib.luaL_newstate();
  // In fengari le chiamate dirette a luaopen_* NON registrano le
  // librerie (math/string/table restano nil). Devono essere aperte con
  // luaL_requiref, che e' esattamente cio' che fa il luaL_openlibs di
  // fengari (src/linit.js). Verificato in dbg6.js.
  const open = (name, fn) => {
    lauxlib.luaL_requiref(L, to_luastring(name), fn, 1);
    lua.lua_pop(L, 1);
  };
  // Apri solo le librerie che esistono in WoW (base, string, table,
  // math, utf8). io/os/coroutine/package NON esistono in WoW -> restano
  // chiuse per fedelta' al client.
  open("_G", lualib.luaopen_base);
  open("string", lualib.luaopen_string);
  open("table", lualib.luaopen_table);
  open("math", lualib.luaopen_math);
  open("utf8", lualib.luaopen_utf8);
  return L;
}

function errText(L) {
  let msg = "<errore sconosciuto>";
  try {
    const t = lua.lua_tostring(L, -1);
    lua.lua_pop(L, 1);
    if (t) msg = to_jsstring(t);
  } catch (e) { /* ignore */ }
  return msg;
}

// Carica il sorgente nello stato L: se rc!=0 -> FAIL di caricamento;
// altrimenti esegue il chunk con pcall.
// Nota: SENZA message handler — fengari restituisce rc=-1 e mangia il
// messaggio se l'handler e' una funzione JS (verificato in dbg4.js).
// Senza handler gli errori si leggono normalmente (rc=2, msg sulla pila).
function exec(L, src, label) {
  const rc = lauxlib.luaL_loadstring(L, to_luastring(src));
  if (rc !== 0) {
    return { ok: false, stage: "load", msg: errText(L), rc };
  }
  const rc2 = lua.lua_pcall(L, 0, -1, 0);
  if (rc2 !== 0) {
    const msg = errText(L);
    lua.lua_settop(L, 0);
    return { ok: false, stage: "run", msg, rc: rc2 };
  }
  lua.lua_settop(L, 0);
  return { ok: true };
}

let hardFail = 0;

line("LibreriaTracker — test locale (fengari Lua " + fengari.FENGARI_VERSION + ")");
line("Addon: " + ADDON_DIR);

// ------------------------------------------------------------ FASE 1
line("");
line("== FASE 1: sintassi ==");
let syntaxOk = true;
for (const f of ADDON_FILES) {
  const p = path.join(ADDON_DIR, f);
  let src;
  try {
    src = fs.readFileSync(p, "utf8");
  } catch (e) {
    line("FAIL  sintassi " + f + "  (file non leggibile: " + e.message + ")");
    hardFail++;
    syntaxOk = false;
    continue;
  }
  const L = newstate();
  const rc = lauxlib.luaL_loadstring(L, to_luastring(src));
  if (rc === 0) {
    line("PASS  sintassi " + f);
  } else {
    const msg = errText(L);
    line("FAIL  sintassi " + f + "  (rc=" + rc + ") " + msg);
    hardFail++;
    syntaxOk = false;
  }
}

// ------------------------------------------------------------ FASE 2
line("");
line("== FASE 2: esecuzione con mock del client ==");

const L2 = newstate();
let r = exec(L2, fs.readFileSync(path.join(TEST_DIR, "wow_mock.lua"), "utf8"), "mock");
if (!r.ok) {
  line("FAIL  caricamento mock: " + r.msg);
  hardFail++;
} else {
  line("PASS  caricamento mock");
  let aborted = false;
  for (const f of ADDON_FILES) {
    if (aborted) break;
    const src = fs.readFileSync(path.join(ADDON_DIR, f), "utf8");
    r = exec(L2, src, f);
    if (r.ok) {
      line("PASS  caricamento " + f);
    } else {
      line("FAIL  caricamento " + f + "  [" + r.stage + "] " + r.msg);
      hardFail++;
      aborted = true;
    }
  }

  if (!aborted) {
    r = exec(L2, fs.readFileSync(path.join(TEST_DIR, "check_suite.lua"), "utf8"), "suite");
    if (!r.ok) {
      line("FAIL  esecuzione check suite: " + r.msg);
      hardFail++;
    }
  }
}

// ------------------------------------------------------------- report
const text = captured.join("");
const outLines = text.split("\n");
let pass = 0, fail = 0, unconf = 0;
const unconfLines = [];
for (const l of outLines) {
  if (/^PASS\s/.test(l)) pass++;
  else if (/^FAIL\s/.test(l)) fail++;
  else if (/^UNCONFIRMED\s/.test(l)) {
    unconf++;
    unconfLines.push(l.replace(/^UNCONFIRMED\s+/, ""));
  }
}

line("");
line("== RIEPILOGO ==");
line("PASS: " + pass + "    FAIL: " + fail + "    UNCONFIRMED: " + unconf);

if (unconf > 0) {
  line("");
  line("API non verificate nel client 12.x ma USATE dall'addon (da testare in gioco,");
  line("poi aggiornare CONFIRMED/MISSING in test/wow_mock.lua):");
  for (const u of unconfLines) line("  - " + u);
}

const code = (fail > 0 || hardFail > 0) ? 1 : 0;
line("");
if (code === 0) {
  line("OK: tutto verde in locale. Prossimo passo: /reload + /libri test in gioco.");
} else {
  line("K.O.: correggere i FAIL sopra (se e' un limite del mock, aggiornarlo");
  line("     aggiornando CONFIRMED/MISSING in wow_mock.lua con le evidenze in gioco).");
}
process.exitCode = code;
