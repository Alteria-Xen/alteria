// Alternate art. Card id -> alt name and image. Mechanics are the same as the standard card.
const SKINS = {
  "a2": {"name": "Ayla", "img": "alt-a2"},
  "acnologia": {"name": "Ouroboros", "img": "alt-acnologia"},
  "akaza": {"name": "Azarex", "img": "alt-akaza"},
  "alatreon": {"name": "Nexus", "img": "alt-alatreon"},
  "alfaune": {"name": "Alfaune", "img": "alt-alfaune"},
  "amaterasu": {"name": "Terasol", "img": "alt-amaterasu"},
  "asta": {"name": "Astaroth", "img": "alt-asta"},
  "asta_demon": {"name": "Astaroth Demon Form", "img": "alt-asta_demon"},
  "axuris": {"name": "Axuris", "img": "alt-axuris"},
  "azen3": {"name": "Azen-3", "img": "alt-azen3"},
  "ban": {"name": "Sephira", "img": "alt-ban"},
  "chronos": {"name": "Chronos", "img": "alt-chronos"},
  "codescar": {"name": "Code Scar", "img": "alt-codescar"},
  "darkrai": {"name": "Weeping Blight", "img": "alt-darkrai"},
  "defect": {"name": "Artifact D-21", "img": "alt-defect"},
  "destroyah": {"name": "Destroyah", "img": "alt-destroyah"},
  "diabolos": {"name": "Abyzoth", "img": "alt-diabolos"},
  "rathalos": {"name": "Wrathan", "img": "alt-rathalos"},
  "erza": {"name": "Evelyne", "img": "alt-erza"},
  "erza_wheel": {"name": "Evelyne: Speed", "img": "alt-erza_wheel"},
  "erza_ataraxia": {"name": "Evelyne: Shield", "img": "alt-erza_ataraxia"},
  "erza_clearheart": {"name": "Evelyne: Desire", "img": "alt-erza_clearheart"},
  "frey_sword": {"name": "Frey (Sword)", "img": "alt-frey_sword"},
  "frey_shield": {"name": "Frey (Shield)", "img": "alt-frey_shield"},
  "frey_whip": {"name": "Frey (Whip)", "img": "alt-frey_whip"},
  "jack": {"name": "CN-47", "img": "alt-jack"},
  "godcat_creator": {"name": "Lux", "img": "alt-godcat_creator"},
  "godcat_destroyer": {"name": "Nox", "img": "alt-godcat_destroyer"},
  "goku": {"name": "Gzarnok", "img": "alt-goku"},
  "goku_ssj": {"name": "Dark Gzarnok", "img": "alt-goku_ssj"},
  "grezhul": {"name": "Grezhul", "img": "alt-grezhul"},
  "grezhul_skel": {"name": "Grezhul: Skeleton", "img": "alt-grezhul_skel"},
  "grezhul_demon": {"name": "Grezhul: Demon", "img": "alt-grezhul_demon"},
  "hantengu": {"name": "Tengu", "img": "alt-hantengu"},
  "iris": {"name": "Iris", "img": "alt-iris"},
  "kena": {"name": "Elena", "img": "alt-kena"},
  "kirby": {"name": "Alluring Slime", "img": "alt-kirby"},
  "lara": {"name": "Lara", "img": "alt-lara"},
  "legard": {"name": "Lagoon", "img": "alt-legard"},
  "link": {"name": "Lesther", "img": "alt-link"},
  "lucy": {"name": "Evana", "img": "alt-lucy"},
  "lucy_aquarius": {"name": "Evana: Mermaid", "img": "alt-lucy_aquarius"},
  "lucy_aries": {"name": "Evana: Satyr", "img": "alt-lucy_aries"},
  "lucy_cancer": {"name": "Evana: Giant Crab", "img": "alt-lucy_cancer"},
  "lucy_loke": {"name": "Evana: Lion", "img": "alt-lucy_loke"},
  "lucy_taurus": {"name": "Evana: Minotaur", "img": "alt-lucy_taurus"},
  "lyra": {"name": "Lyra", "img": "alt-lyra"},
  "magala": {"name": "Ina Tiamat", "img": "alt-magala"},
  "magala_frenzied": {"name": "Evolving Ina", "img": "alt-magala_frenzied"},
  "magala_chaotic": {"name": "Corrupted Ina Tiamat", "img": "alt-magala_chaotic"},
  "magala_shagaru": {"name": "Jin Tiamat", "img": "alt-magala_shagaru"},
  "malygos": {"name": "Malygos", "img": "alt-malygos"},
  "megaman": {"name": "Mirror Mimic", "img": "alt-megaman"},
  "mercy": {"name": "Celeste", "img": "alt-mercy"},
  "nemesis": {"name": "Nemesis", "img": "alt-nemesis"},
  "osiris": {"name": "Osiris", "img": "alt-osiris"},
  "pikachu": {"name": "Kira", "img": "alt-pikachu"},
  "piranha": {"name": "Venomous Malice", "img": "alt-piranha"},
  "sephiroth": {"name": "Seth", "img": "alt-sephiroth"},
  "serh": {"name": "Selthia", "img": "alt-serh"},
  "severah": {"name": "Severah", "img": "alt-severah"},
  "sora": {"name": "Sora", "img": "alt-sora"},
  "splitter": {"name": "Splitter", "img": "alt-splitter"},
  "spyro": {"name": "Sapphirix", "img": "alt-spyro"},
  "subzero": {"name": "Zero", "img": "alt-subzero"},
  "sung_monarch": {"name": "Empyr", "img": "alt-sung_monarch"},
  "hunter": {"name": "Nameless Dragonslayer", "img": "alt-hunter"},
  "thevarius": {"name": "Thevarius", "img": "alt-thevarius"},
  "tifa": {"name": "Tiffany", "img": "alt-tifa"},
  "tracer": {"name": "Tracy Paradox", "img": "alt-tracer"},
  "reiju": {"name": "Code Blossom", "img": "alt-reiju"},
  "wiifit": {"name": "Vixen", "img": "alt-wiifit"},
  "x5r": {"name": "X-5R", "img": "alt-x5r"},
  "yoshi": {"name": "Gron", "img": "alt-yoshi"},
  "zelda": {"name": "Zaerya", "img": "alt-zelda"},
  "zenitsu": {"name": "Code Thunderclap", "img": "alt-zenitsu"},
  "nyxara": {"name": "Nyxara", "img": "alt-nyxara"},
  "toga": {"name": "Morwenna", "img": "alt-toga"},
};

// More art choices on top of the alt art. Card id -> list; the first entry is art choice 2, the next 3, and so on.
// label is the button text on the select screen. Like SKINS, they change only the name and picture.
// A form with no entry of its own at that number shows its alt art (Ina Tiamat's forms, for example).
const EXTRA_SKINS = {
  "alfaune": [{"name": "Alfaune", "img": "fa-alfaune", "label": "Autumn"}, {"name": "Alfaune", "img": "fa2-alfaune", "label": "Blossom (full art)"}],
  "axuris": [{"name": "Axuris", "img": "fa-axuris", "label": "Full art"}],
  "chronos": [{"name": "Chronos", "img": "fa-chronos", "label": "Full art"}],
  "diabolos": [{"name": "Abyzoth", "img": "fa-diabolos", "label": "Abyzoth full art"}],
  "godcat_creator": [{"name": "Lux", "img": "fa-godcat_creator", "label": "Lux full art"}],
  "godcat_destroyer": [{"name": "Nox", "img": "fa-godcat_destroyer", "label": "Nox full art"}],
  "legard": [{"name": "Lagoon", "img": "fa-legard", "label": "Lagoon full art"}],
  "magala": [{"name": "Ina Tiamat", "img": "alt-magala", "label": "Ina Tiamat, Jin full art"}],
  "magala_shagaru": [{"name": "Jin Tiamat", "img": "fa-magala_shagaru", "label": "Full art"}],
  "malygos": [{"name": "Malygos", "img": "fa-malygos", "label": "Full art"}],
  "nyxara": [{"name": "Nyxara", "img": "fa-nyxara", "label": "Full art"}],
  "rathalos": [{"name": "Wrathan", "img": "fa-rathalos", "label": "Wrathan full art"}],
};
// skin: 0 / false = standard art, 1 / true = SKINS, 2+ = EXTRA_SKINS. Returns {name, img} or null for standard.
function skinArt(id, skin) {
  const k = skin === true ? 1 : (+skin || 0);
  if (k <= 0) return null;
  if (k >= 2) { const x = EXTRA_SKINS[id]; if (x && x[k - 2]) return x[k - 2]; }
  return SKINS[id] || null;
}
// The art choices a card offers on the select screen: [{k, label, art}], k = skin number.
function skinChoices(id) {
  if (!SKINS[id]) return [];
  return [{ k: 0, label: 'Standard art', art: null }, { k: 1, label: 'Alt art: ' + SKINS[id].name, art: SKINS[id] }]
    .concat((EXTRA_SKINS[id] || []).map((a, i) => ({ k: i + 2, label: a.label || a.name, art: a })));
}
// Clamp a skin number from the network or a phone to one this card has.
function skinNum(id, skin) {
  const k = skin === true ? 1 : (+skin || 0);
  if (k <= 0 || !SKINS[id]) return 0;
  return k === 1 || (EXTRA_SKINS[id] && EXTRA_SKINS[id][k - 2]) ? k : 0;
}
