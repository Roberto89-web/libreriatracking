-- LibreriaTracker / MapIDs.lua
-- ---------------------------------------------------------------------------
-- Zone -> UiMapID (dati statici, uso one-off).
-- SORGENTE: dump "MapDumper - Forever" (CurseForge) eseguito in gioco il
-- 25-11-2026: gli UiMapIDs sono stati STRILCIATI DAL CLIENT, quindi stanno
-- nello STESSO spazio di ID usato da UiMapPoint.CreateFromCoordinates
-- (il set di API di WaypointsNative, /way x y). MapDumper NON e' una
-- dipendenza a runtime: e' solo la fonte one-off di questa tabella.
-- I nomi zona sono IN INGLESE (come il client) e i campi chiavi sono
-- gia' normalizzati (minuscoli, senza spazi/segno): corrispondono
-- all'output di Core.normalize().
-- ---------------------------------------------------------------------------

LibreriaTracker_MapIDs = {
  -- Zone dei 40 libri (Data.lua) — TUTTE presenti nel dump:
  elwynnforest = 1429,           -- Elwynn Forest
  tirisfalglades = 1420,         -- Tirisfal Glades
  ironforge = 1455,              -- Ironforge
  westfall = 1436,               -- Westfall
  lochmodan = 1432,              -- Loch Modan
  silverpineforest = 1421,       -- Silverpine Forest
  duskwood = 1431,               -- Duskwood
  wetlands = 1437,               -- Wetlands
  orgrimmar = 1454,              -- Orgrimmar
  darkshore = 1439,              -- Darkshore
  thebarrens = 1413,             -- The Barrens
  stonetalonmountains = 1442,    -- Stonetalon Mountains
  thousandneedles = 1441,        -- Thousand Needles
  stranglethornvale = 1434,      -- Stranglethorn Vale
  alteracmountains = 1416,       -- Alterac Mountains
  arathihighlands = 1417,        -- Arathi Highlands
  desolace = 1443,               -- Desolace
  dustwallowmarsh = 1445,        -- Dustwallow Marsh
  badlands = 1418,               -- Badlands
  swampofsorrows = 1435,         -- Swamp of Sorrows
  thehinterlands = 1425,         -- The Hinterlands
  tanaris = 1446,                -- Tanaris
  searinggorge = 1427,           -- Searing Gorge
  azshara = 1447,                -- Azshara
  ashenvale = 1440,              -- Ashenvale
  felwood = 1448,                -- Felwood
  westernplaguelands = 1422,     -- Western Plaguelands
  burningsteppes = 1428,         -- Burning Steppes
  easternplaguelands = 1423,     -- Eastern Plaguelands
  winterspring = 1452,           -- Winterspring
  feralas = 1444,                -- Feralas

  -- Altre zone classic dello stesso dump (margine di copertura):
  dunmorogh = 1426,              -- Dun Morogh
  redridgemountains = 1433,      -- Redridge Mountains
  deadwindpass = 1430,           -- Deadwind Pass
  blastedlands = 1419,           -- Blasted Lands
  mulgore = 1412,                -- Mulgore
  teldrassil = 1438,             -- Teldrassil
  hillsbradfoothills = 1424,     -- Hillsbrad Foothills
  riverglades = 2548,            -- Riverglades
  ungorocrater = 1449,           -- Un'Goro Crater
  silithus = 1451,               -- Silithus
  mounthyjal = 2482,             -- Mount Hyjal
  stormwindcity = 1453,          -- Stormwind City
  undercity = 1458,              -- Undercity
  darnassus = 1457,              -- Darnassus
  thunderbluff = 1456,           -- Thunder Bluff
  moonglade = 1450,              -- Moonglade

  -- Continenti (fallback di catena):
  kalimdor = 1414,               -- Kalimdor
  easternkingdoms = 1415,        -- Eastern Kingdoms
  zeroth = 947,                  -- Azeroth
}
