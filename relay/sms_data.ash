// Everything the page knows, gathered before a single row is drawn.
//
// The page itself (relay_Summon_my_Summoner.ash) only arranges what this file
// returns, so that every fact has one source and the tests can reach all of it
// without rendering anything.
//
// Three sources, in order of how much they can be trusted:
//
//   1. KoLmafia's own monster data, through the `monster` proxy. Always there,
//      never stale, and the only source for what a monster IS.
//   2. The fax bots' downloaded lists in data/<bot>.xml. Present only for a bot
//      KoLmafia has configured; a bot it has not is reported as carrying
//      nothing rather than as an error, because that is what it carries until
//      KoLmafia fetches the list.
//   3. The DNA Bank, which exists nowhere on disk until the page's Refresh
//      button reads it. Absent until then, and the page says so rather than
//      pretending the bank is empty.

string SMS_BANK_FILE = "sms_bank.txt";

record smsDrop {
	item thing;
	float rate;
	string flag;
};

record smsMon {
	monster mon;
	int id;
	string name;
	string image;
	string phylum;
	string element;
	boolean boss;
	boolean wishable;
	boolean instakill;
	int atk;
	int def;
	int hp;
	int meatLow;
	int meatHigh;
	string fact;
	string factKind;
	string [int] subTypes;
	string [int] zones;
	string [int] groups;
	smsDrop [int] drops;
	boolean canFax;
	string [int] bots;
	string [int] botCats;
	boolean canMimic;
	int samples;      // 0 unlocked, >0 still needed, -1 the bank has never been read
};

// --- text -------------------------------------------------------------------------------------

// Decoded until it settles.
//
// One pass is not enough on a doubly-escaped name and KoLmafia's entity_decode
// does not know &apos;, which leaves names like "Camel&apos;s Toe" written out
// as markup on the page. Looping until nothing changes handles both, and a
// name that was never escaped goes round once and leaves unchanged.
string smsPlain(string raw) {
	string was = raw;
	string now = was.replace_string("&apos;", "'").entity_decode();
	int guard = 0;
	while (now != was && guard < 5) {
		was = now;
		now = was.replace_string("&apos;", "'").entity_decode();
		guard = guard + 1;
	}
	return now;
}

// Safe inside a double-quoted HTML attribute.
string smsAttr(string raw) {
	return raw.replace_string("&", "&amp;")
		.replace_string("<", "&lt;")
		.replace_string(">", "&gt;")
		.replace_string("\"", "&quot;")
		.replace_string("'", "&#39;");
}

// What a drop's flag means, in words rather than in KoLmafia's letter.
//
// The letters are from MonsterDrop.DropFlag; "" is an ordinary drop and needs
// no word at all, which is why most rows say nothing here.
string smsDropWords(string flag) {
	switch (flag) {
	case "p":  return "pickpocket only";
	case "n":  return "no pickpocket";
	case "c":  return "conditional";
	case "f":  return "always";
	case "a":  return "stealable accordion";
	case "m":  return "multiple";
	case "0":  return "rate unknown";
	}
	return "";
}

// --- where a monster is found -----------------------------------------------------------------

// monster -> the zones it appears in, and the wider areas those sit in.
//
// Built by asking all of KoLmafia's locations rather than by reading
// combats.txt, so a zone KoLmafia knows about through any route is included.
// Measured at 5ms for all 601 locations, which is why the page builds it afresh
// on every draw instead of caching it and having to decide when it went stale.
void smsZoneMap(boolean [monster, string] zones, boolean [monster, string] groups) {
	foreach place in $locations[] {
		foreach mon, rate in appearance_rates(place) {
			if (rate <= 0.0) continue;
			if (mon == $monster[none]) continue;
			zones[mon, place.to_string()] = true;
			if (place.zone != "") groups[mon, place.zone] = true;
		}
	}
}

// --- the fax bots -----------------------------------------------------------------------------

record smsBot {
	string id;
	string name;
};

// The bots KoLmafia is set up to talk to.
//
// Two tab-separated columns after a version number on the first line, with "#"
// marking one switched off. file_to_map cannot read it, because that first line
// is not a row -- it returns true and no entries, which looks like an empty
// file rather than a failure. So it is read as text.
smsBot [int] smsBots() {
	smsBot [int] bots;
	string raw = file_to_buffer("data/faxbots.txt").to_string();
	foreach i, line in raw.split_string("\n") {
		string trimmed = line.replace_string("\r", "");
		if (trimmed == "" || trimmed.starts_with("#")) continue;
		string [int] cols = trimmed.split_string("\t");
		if (count(cols) < 2) continue;
		bots[count(bots)] = new smsBot(cols[0], cols[1]);
	}
	return bots;
}

// One bot's list, as monster id -> the bot's own category for it.
//
// Which string names a monster depends on the bot and neither form works for
// both. onlyfax writes the id in the command, "[1650]ambulatory robo-minecart".
// easyfax hides it in an HTML comment inside the name itself, "Adventurer
// echo<!-- monsterid: 1595 -->", and escapes its XML twice, so the comment
// arrives as "&amp;lt;!--" and one decode still leaves "&lt;!--" -- anything
// looking for "<!--" finds nothing. smsPlain() decodes until it settles, which
// is why the comment is readable here at all.
//
// An id is taken from the command first, then from the comment, and only then
// is the plain name resolved. Every monster both bots carry resolves this way.
string [int] smsBotList(string bot) {
	string [int] found;
	buffer xml = file_to_buffer("data/" + bot + ".xml");
	if (xml.length() == 0) return found;

	matcher m = create_matcher(
		"<name>([^<]*)</name>\\s*<actual_name>[^<]*</actual_name>"
		+ "\\s*<command>([^<]*)</command>\\s*<category>([^<]*)</category>", xml);
	while (m.find()) {
		string shown = smsPlain(group(m, 1));
		string cmd = smsPlain(group(m, 2));
		// The category is escaped like the rest of the file, so "LT&amp;T Office"
		// would otherwise be shown and searched with its entity still in it.
		string cat = smsPlain(group(m, 3));

		int id = 0;
		matcher bracket = create_matcher("^\\[(\\d+)\\]", cmd);
		if (bracket.find()) {
			id = group(bracket, 1).to_int();
		} else {
			matcher hidden = create_matcher("monsterid:\\s*(\\d+)", shown);
			if (hidden.find()) {
				id = group(hidden, 1).to_int();
			} else {
				monster guess = shown.to_monster();
				if (guess != $monster[none]) id = guess.id;
			}
		}
		if (id <= 0) continue;
		// easyfax files its whole list under the literal category "None", which
		// says nothing; it is dropped rather than shown as a category of its own.
		found[id] = (cat == "None") ? "" : cat;
	}
	return found;
}

// --- the DNA Bank -----------------------------------------------------------------------------

// monster id -> samples still needed, 0 meaning it can be extracted now.
//
// Empty until the page's Refresh button has read the bank once. An empty map
// means "not known", never "nothing is unlocked" -- the two look the same in a
// map and the page has to tell them apart, so it checks smsBankRead() instead
// of the count.
int [int] smsBank() {
	int [int] bank;
	buffer raw = file_to_buffer("data/" + SMS_BANK_FILE);
	if (raw.length() == 0) return bank;
	foreach i, line in raw.to_string().split_string("\n") {
		string trimmed = line.replace_string("\r", "");
		if (trimmed == "" || trimmed.starts_with("#")) continue;
		string [int] cols = trimmed.split_string("\t");
		if (count(cols) < 2) continue;
		// to_string() between the two is load-bearing: replace_string answers a
		// buffer and to_int(buffer) is 0, with no error of any kind.
		string left = cols[0].to_string();
		string right = cols[1].to_string();
		int id = left.to_int();
		if (id > 0) bank[id] = right.to_int();
	}
	return bank;
}

boolean smsBankRead() {
	return file_to_buffer("data/" + SMS_BANK_FILE).length() > 0;
}

// --- the catalogue ----------------------------------------------------------------------------

// Every copyable monster, with everything the page shows about it.
//
// Copyable is the gate because an uncopyable monster can be reached by no route
// this page knows: a fax of one is refused and the bank lists some of them but
// will not extract them. Including them would be a thousand rows that say "no"
// twice.
smsMon [int] smsCatalogue() {
	smsMon [int] all;

	boolean [monster, string] zones;
	boolean [monster, string] groups;
	smsZoneMap(zones, groups);

	string [int, int] botCats;     // bot index -> monster id -> category
	smsBot [int] bots = smsBots();
	foreach i, b in bots {
		foreach id, cat in smsBotList(b.id) {
			botCats[i, id] = cat;
		}
	}

	int [int] bank = smsBank();
	boolean haveBank = smsBankRead();

	foreach mon in $monsters[] {
		if (!mon.copyable) continue;
		if (mon.id <= 0) continue;

		smsMon row;
		row.mon = mon;
		row.id = mon.id;
		row.name = smsPlain(mon.to_string());
		row.image = mon.image;
		row.phylum = mon.phylum.to_string();
		row.element = mon.attack_element.to_string();
		row.boss = mon.boss;
		row.wishable = mon.wishable;
		row.instakill = mon.instakillable;
		row.atk = mon.base_attack;
		row.def = mon.base_defense;
		row.hp = mon.base_hp;
		row.meatLow = mon.min_meat;
		row.meatHigh = mon.max_meat;
		row.fact = mon.fact;
		row.factKind = mon.fact_type;

		foreach sub in mon.sub_types {
			row.subTypes[count(row.subTypes)] = sub;
		}
		// Sliced by monster rather than walked whole: the map holds 1,847 pairs
		// and there are ~1,450 rows, so walking it per row is 2.7 million
		// comparisons twice over, which turns a 5ms map into a visible pause.
		if (zones contains mon) {
			foreach z in zones[mon] {
				row.zones[count(row.zones)] = z;
			}
		}
		if (groups contains mon) {
			foreach g in groups[mon] {
				row.groups[count(row.groups)] = g;
			}
		}

		foreach i, d in item_drops_array(mon) {
			row.drops[count(row.drops)] = new smsDrop(d.drop, d.rate, d.type);
		}

		foreach i, b in bots {
			if (!(botCats contains i)) continue;
			if (!(botCats[i] contains mon.id)) continue;
			row.canFax = true;
			row.bots[count(row.bots)] = b.name;
			string cat = botCats[i, mon.id];
			if (cat != "") row.botCats[count(row.botCats)] = cat;
		}

		row.samples = -1;
		if (haveBank) {
			row.samples = (bank contains mon.id) ? bank[mon.id] : -1;
			row.canMimic = (row.samples == 0);
		}

		all[count(all)] = row;
	}
	return all;
}

// --- reading the bank's own page --------------------------------------------------------------

// The extract list, as monster id -> samples still needed (0 meaning unlocked).
//
// Kept here, apart from the Refresh that fetches the page, so it can be tested
// against a fixture without a familiar swap or a request.
//
// The page carries TWO <select name="mid"> lists and picking the wrong one is
// the whole risk in this function. The one inside the form whose option value
// is "2" is the bank's own list; the form with option "1" is the DONATE list,
// which is the contents of your own egg -- player state that has no business
// being cached or shown here. Everything outside form 2 is ignored.
//
// A locked monster reads "a wombat (87 samples required)"; an unlocked one has
// no note at all. Uncopyable monsters appear in the list and can never be
// extracted, but they are filtered by the catalogue rather than here, so that
// this function answers only "what does the page say".
int [int] smsParseBank(string page) {
	int [int] bank;

	// Each form, with the option number it submits.
	matcher form = create_matcher("<form[^>]*>(.*?)</form>", page);
	while (form.find()) {
		string body = group(form, 1);
		matcher which = create_matcher("name=\"?option\"?\\s+value=\"?(\\d+)\"?", body);
		if (!which.find()) continue;
		if (group(which, 1) != "2") continue;

		matcher opt = create_matcher("<option[^>]*value=\"(\\d+)\"[^>]*>(.*?)</option>", body);
		while (opt.find()) {
			int id = group(opt, 1).to_int();
			if (id <= 0) continue;
			string label = group(opt, 2);
			matcher need = create_matcher("\\((\\d+) samples? required\\)", label);
			// to_string() before to_int(): group() answers a string here, but
			// anything that has been through replace_string answers a buffer,
			// and to_int(buffer) is 0 with no error. Saying it once, plainly,
			// is cheaper than finding out later which of these it was.
			bank[id] = need.find() ? group(need, 1).to_string().to_int() : 0;
		}
	}
	return bank;
}

// What the page is written as, so the Refresh can store it and smsBank() can
// read it back. Tab separated, id then samples needed.
string smsBankFileText(int [int] bank) {
	buffer out;
	out.append("# the DNA Bank's extract list: monster id, samples still needed (0 = unlocked)\n");
	foreach id, need in bank {
		out.append(id + "\t" + need + "\n");
	}
	return out.to_string();
}
