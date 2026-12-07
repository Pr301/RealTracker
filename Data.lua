-- Dungeon bosses that award Tarnished Undermine Real in WoW Forever, once per boss per day.
-- Source: method.gg WoW Forever Reals guide (Dec 2026). Bosses listed there as dropping none are left out.
-- Each entry: { boss name, Reals awarded }.
local _, ns = ...

ns.REAL_CURRENCY_ID = 3469

ns.DUNGEONS = {
  { name = "Blackrock Depths", bosses = {
    { "Fineous Darkvire", 1 }, { "Lord Incendius", 1 }, { "Bael'Gar", 1 }, { "General Angerforge", 1 },
    { "Golem Lord Argelmach", 1 }, { "Hurley Blackbreath", 1 }, { "Phalanx", 1 },
    { "Ambassador Flamelash", 1 }, { "Magmus", 1 }, { "Emperor Dagran Thaurissan", 2 },
  } },
  { name = "Lower Blackrock Spire", bosses = {
    { "Highlord Omokk", 1 }, { "Shadow Hunter Vosh'gajin", 1 }, { "War Master Voone", 1 },
    { "Mother Smolderweb", 1 }, { "Urok Doomhowl", 1 }, { "Halycon", 1 }, { "Gizrul the Slavener", 1 },
    { "Overlord Wyrmthalak", 3 },
  } },
  { name = "Upper Blackrock Spire", bosses = {
    { "Pyroguard Emberseer", 1 }, { "Warchief Rend Blackhand", 1 }, { "The Beast", 1 },
    { "General Drakkisath", 3 },
  } },
  { name = "Dire Maul (East)", bosses = {
    { "Pusillin", 1 }, { "Zevrim Thornhoof", 1 }, { "Hydrospawn", 1 }, { "Lethtendris", 1 },
    { "Alzzin the Wildshaper", 1 },
  } },
  { name = "Dire Maul (West)", bosses = {
    { "Tendris Warpwood", 1 }, { "Magister Kalendris", 1 }, { "Illyana Ravenoak", 1 }, { "Immol'thar", 1 },
    { "Prince Tortheldrin", 1 },
  } },
  { name = "Dire Maul (North)", bosses = {
    { "King Gordok", 3 },
  } },
  { name = "Scholomance", bosses = {
    { "Kirtonos the Herald", 1 }, { "Jandice Barov", 1 }, { "Rattlegore", 1 }, { "Marduk Blackpool", 1 },
    { "Vectus", 1 }, { "Ras Frostwhisper", 1 }, { "Instructor Malicia", 1 }, { "Doctor Theolen Krastinov", 1 },
    { "Lorekeeper Polkelt", 1 }, { "The Ravenian", 1 }, { "Lord Alexei Barov", 1 }, { "Lady Illucia Barov", 1 },
    { "Darkmaster Gandling", 1 },
  } },
  { name = "Stratholme (Living)", bosses = {
    { "The Unforgiven", 1 }, { "Timmy the Cruel", 1 }, { "Malor the Zealous", 1 }, { "Postmaster Malown", 1 },
    { "Ezra Grimm", 1 }, { "Cannon Master Willey", 1 }, { "Archivist Galford", 1 }, { "Balnazzar", 1 },
  } },
  { name = "Stratholme (Undead)", bosses = {
    { "Nerub'enkan", 1 }, { "Baroness Anastari", 1 }, { "Maleki the Pallid", 1 }, { "Magistrate Barthilas", 1 },
    { "Ramstein the Gorger", 1 }, { "Baron Rivendare", 2 },
  } },
  { name = "Sunken Temple", bosses = {
    { "Atal'alarion", 1 }, { "Morphaz & Hazzas", 1 }, { "Jammal'an & Ogom", 1 }, { "Dreamscythe & Weaver", 1 },
    { "Shade of Eranikus", 1 }, { "Avatar of Hakkar", 1 },
  } },
  { name = "Blackmaw Hold", bosses = {
    { "Impaan the Imprisoner", 1 }, { "Bonesnout the Unbroken", 1 }, { "Withermaw", 1 },
    { "Elder Shaman Bloodmane", 1 }, { "Blackmaw Behemoth", 1 }, { "Unbound Spirit", 1 }, { "Varrox Bleakhoof", 1 },
  } },
  { name = "Shaper's Terrace", bosses = {
    { "Titanosaur", 1 }, { "Venomridge", 1 }, { "Thunderhoof", 1 }, { "Direhorn Matriarch", 1 },
    { "Izha'Rel & Tor'Rel", 1 }, { "Nanaya", 1 },
  } },
}
