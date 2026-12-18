-- pat_test.lua — verifica DEFINITIVA del pattern "(...)? " su Lua reale.
-- Eseguito con: lua.exe (5.4.6) e luajit.exe (2.1, semantica 5.1).
local function show(label, s, pat)
  local r1, r2, r3, r4 = s:match(pat)
  local out
  if r1 then
    out = "MATCH: '" .. tostring(r1) .. "' | " .. tostring(r2) .. " | " .. tostring(r3) .. " | " .. tostring(r4)
  else
    out = "NESSUNA MATCH (nil)"
  end
  print(("[%-46s]  pat=%-46s => %s"):format(label, pat, out))
end

print("== Lua reale: test del pattern con capture opzionale ( ... )? ==")
-- Il pattern ESATTO dell'addon (Parse)
show("addon Parse, 'fatto 3'", "fatto 3", "^%s*(%S+)%s*(%S+)?%s*(%S+)?%s*(%S+)?%s*$")
show("addon Parse, 'stato'", "stato", "^%s*(%S+)%s*(%S+)?%s*(%S+)?%s*(%S+)?%s*$")
show("addon Parse, 'reset conferma'", "reset conferma", "^%s*(%S+)%s*(%S+)?%s*(%S+)?%s*(%S+)?%s*$")
-- minimo
show("minimo, 'abc' ~ (%a+)?$", "abc", "(%a+)?$")
show("2 token, 'a b' ~ (%S+)?", "a b", "^(%S+)%s*(%S+)?%s*$")
-- controllo: '?' dopo carattere NORMALE (funziona in ogni Lua)
show("controllo, 'bxc' ~ a?b", "bxc", "a?b")
-- pattern che NON usa ( ... )? : dovrebbe funzionare
show("senza ?, 'fatto 3' ~ ^(%S+)%s+$", "fatto 3", "^(%S+)%s+(%S+)$")

print("")
print("== La SOLUZIONE robusta: split con gmatch(%S+) ==")
local function parse_gmatch(argstr)
  argstr = argstr or ""
  local parts = {}
  for tok in argstr:gmatch("%S+") do parts[#parts + 1] = tok end
  return (parts[1] or ""), parts[2], parts[3], parts[4]
end
for _, t in ipairs({ "fatto 3", "stato", "reset conferma", "3", "", "vai  x  5" }) do
  local sub, a, b, c = parse_gmatch(t)
  print(("%-22q => sub=%-10q a=%-10q b=%-10q c=%q"):format(t, sub, tostring(a), tostring(b), tostring(c)))
end
