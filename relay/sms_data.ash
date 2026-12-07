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
string SMS_GIT_PROJECT = "cowl-mafia-summoner";

// --- the page's own files ---------------------------------------------------------------------

// A version for one of our files, so a browser fetches it again after an update.
//
// A browser will hold a .css or .js served by KoLmafia's relay across an update
// and go on running the old one, which looks like a page that half-works. The
// commit moves with every `git update`; the file's length catches a copy put in
// place by hand, which is what tools/dev-install.sh does.
string smsAssetVersion(string file) {
	string commit = git_info(SMS_GIT_PROJECT).commit;
	string at = commit.length() > 12 ? commit.substring(0, 12) : commit;
	return (at == "" ? "n" : at + "-") + file_to_buffer(file).length();
}

string smsAsset(string file) {
	return "/" + file + "?v=" + smsAssetVersion(file);
}

string smsStyleLink(string file) {
	return "<link rel='stylesheet' type='text/css' href='" + smsAsset(file) + "'>";
}

string smsScriptTag(string file) {
	return "<script type='text/javascript' src='" + smsAsset(file) + "'></script>";
}

record smsDrop {
	item thing;
	float rate;
	string flag;
	int price;        // Meat each, 0 when it has no Meat value at all
	string priceFrom; // "mall", "autosell", or "" when there is no price
};

record smsMon {
	monster mon;
	int id;
	string name;
	string image;
	string phylum;
	string element;
	boolean boss;
	boolean copyable;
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
	boolean canSword;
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

// Safe inside a double-quoted JSON string, which then goes inside an HTML
// attribute via smsAttr(). Both passes are needed and in this order: a monster
// name holds a backslash nowhere, but an item name holds a double quote
// ("""Dr."" Gordon Stuart..."), and a drop's own words hold anything.
//
// The control characters are escaped by their number rather than skipped,
// because a raw newline inside a JSON string is a parse error in the browser
// and would silently empty the whole table.
string smsJson(string raw) {
	// Chained, not walked character by character: this runs on every name, every
	// item name and every drop's words on the page, and a per-character loop over
	// all of that is a second of nothing happening. to_string() at the end because
	// replace_string answers a buffer.
	return raw.replace_string("\\", "\\\\")
		.replace_string("\"", "\\\"")
		.replace_string("\n", "\\n")
		.replace_string("\r", "\\r")
		.replace_string("\t", "\\t")
		// The catalogue's JSON is written inside a <script> element, where the only
		// sequence that can end it early is a literal "</". No name holds one today;
		// escaping every "<" by its number costs nothing, is still valid JSON, and
		// means no future name can end the block and empty the whole table.
		.replace_string("<", "\\u003c")
		.to_string();
}

// A name fit for a CSS class or a filter's value: lower case, with everything
// that is not a letter or a digit collapsed to a dash.
//
// Called on the handful of distinct phyla, elements, zone groups and bot
// categories rather than per row, so the matcher cost is paid a few dozen
// times. The real text is carried beside the slug everywhere it is shown, so
// two names slugging the same would merge two filters rather than lose a row.
string smsSlug(string raw) {
	matcher m = create_matcher("[^a-z0-9]+", raw.to_lower_case());
	string out = m.replace_all("-");
	// A leading or trailing dash reads badly in an attribute and means nothing.
	while (out.starts_with("-")) out = out.substring(1, out.length());
	while (out.length() > 0 && out.char_at(out.length() - 1) == "-") {
		out = out.substring(0, out.length() - 1);
	}
	return out == "" ? "none" : out;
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
	// NOT "always": mafia prints "(no modifiers)" for this one, and almost every f drop on the
	// page is a 0.33% boss gear drop. The flag says the rate ignores +item, not that the item
	// falls every time -- and "always" beside a Value column that correctly leaves +item out of
	// it would read as the page contradicting itself.
	case "f":  return "fixed rate, no +item";
	case "a":  return "stealable accordion";
	case "m":  return "multiple";
	case "0":  return "rate unknown";
	}
	return "";
}

// --- what a drop is worth ---------------------------------------------------------------------

// One item's price in Meat, and where that price came from.
//
// The mall price is KoLmafia's own stored one (historical_price), NOT a mall
// search: a search is a request to the game, and the Value column asks after
// 3,861 items every time the page is drawn. Measured at 13ms for all of them
// against several minutes of requests, and the stored prices here are a day
// old, so the trade is not even a trade.
//
// Mall first, then autosell. An untradeable item has no mall price by
// definition and its autosell is the only Meat anybody can get for it; a
// tradeable one's autosell is a small fraction of its mall price and would
// understate the row badly, which is why the order is this way round and not
// "whichever is larger". 299 drops have neither and are worth nothing in Meat,
// which is a true answer rather than a missing one.
record smsPrice {
	int price;
	string from;
};

smsPrice smsPriceOf(item thing) {
	int mall = historical_price(thing);
	if (mall > 0) return new smsPrice(mall, "mall");
	int auto = autosell_price(thing);
	if (auto > 0) return new smsPrice(auto, "autosell");
	return new smsPrice(0, "");
}

// A row's drops as the Value column needs them, and nothing else: one record
// per drop as flag:rate:price, joined by a pipe.
//
// The same drops are also in the page's big JSON block, which the detail panel
// reads. This exists anyway because that block is parsed LAZILY -- it is two
// megabytes and most readers never open a row -- and a column that is drawn for
// every row at load would force the parse on everybody. Twenty characters a
// drop in an attribute instead, which is 77KB over the whole page and needs no
// parse at all.
//
// Both halves feed the same arithmetic in smsPure, so the column and the panel
// cannot come to different answers about the same drop. The rate is written to
// two decimals, which is exact: no drop in KoLmafia's data has a third.
string smsDropPack(smsDrop [int] drops) {
	buffer p;
	foreach i, d in drops {
		if (i > 0) p.append("|");
		p.append(d.flag + ":" + to_string(d.rate, "%.2f") + ":" + d.price);
	}
	return p.to_string();
}

// How old the oldest mall price behind the Value column is, in days.
//
// The column is only as good as KoLmafia's price file, and a reader has no
// other way to tell whether that file was updated this morning or last spring.
// Reported once for the whole page rather than per drop, because staleness is a
// property of the file and not of an item.
int smsOldestPrice(smsMon [int] all) {
	float oldest;
	foreach i, row in all {
		foreach j, d in row.drops {
			if (d.priceFrom != "mall") continue;
			float age = historical_age(d.thing);
			if (age > oldest) oldest = age;
		}
	}
	return round(oldest);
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
	string id;     // "easyfax" -- also the name of its list in data/
	string url;    // where KoLmafia fetches that list from
};

// The bots KoLmafia is set up to talk to, from the text of data/faxbots.txt.
//
// Two tab-separated columns after a version number on the first line, with "#"
// marking one switched off. file_to_map cannot read it, because that first line
// is not a row -- it returns true and no entries, which looks like an empty file
// rather than a failure. So it is read as text.
//
// The second column is the URL the list is fetched from, NOT a name: a bot has
// no display name anywhere, and its key is what people call it. Read as a name
// it put "https://svn.code.sf.net/p/easyfax/code/Easyfax.xml" in the sentence
// telling a reader where their fax would come from.
//
// Split from the file reading so a fixture can be handed to it.
smsBot [int] smsParseBots(string raw) {
	smsBot [int] bots;
	foreach i, line in raw.split_string("\n") {
		string trimmed = line.replace_string("\r", "").to_string();
		if (trimmed == "" || trimmed.starts_with("#")) continue;
		string [int] cols = trimmed.split_string("\t");
		if (count(cols) < 2) continue;
		if (cols[0] == "" || cols[1] == "") continue;
		bots[count(bots)] = new smsBot(cols[0], cols[1]);
	}
	return bots;
}

smsBot [int] smsBots() {
	return smsParseBots(file_to_buffer("data/faxbots.txt").to_string());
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

// Whether the Sword of S Words can take this monster's drop table.
//
// The sword's combat skill ("%fn, kill a lot of these guys") marks the monster you are fighting,
// and every monster you fight afterwards drops that one's loot instead of its own -- up to 100
// times a day, from three casts. The skill is simply not offered in a fight against an uncopyable
// or a boss monster, so what a row needs is both: copyable, and not a boss.
//
// Both halves are stated even though neither alone would change an answer today -- mafia flags 410
// bosses and not one of them is copyable, so the boss half is currently subsumed. That is a fact
// about this week's monsters.txt, not a rule, and the rule is what belongs here.
//
// This is about the SWORD'S target, not about the fight the sword is used in. Those are the same
// two tests, but they are asked of different monsters, and conflating them is the easy mistake.
boolean smsCanSword(monster mon) {
	return mon.copyable && !mon.boss;
}

// --- the catalogue ----------------------------------------------------------------------------

// Every monster some route can reach, with everything the page shows about it.
//
// The gate is copyable OR wishable, because those are not the same set. A fax
// and the bank both need a copyable monster; a wish does not. Twenty-four
// monsters carry mafia's explicit WISH attribute while being NOCOPY -- the Deck
// of Every Card's lot, Vicious Easel, Beer Batter and the rest -- and gating on
// copyable alone left every one of them off a page about summoning, which is
// the one place somebody would look for them.
//
// The ~900 that are neither still get no row: no route here reaches them, and a
// row that says no three times explains nothing.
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
		if (!mon.copyable && !mon.wishable) continue;
		// Twelve of the 1,449 copyable monsters have no id of their own -- the four
		// Elfbot variants, the Slime Tube's five forms, the ancient protector
		// spirit, the intelligent alien, the darkness while you cannot see. They are
		// KoLmafia's names for a monster that is really several, and NEITHER route
		// can name one: a bot's command is an id and the bank's list is a <select>
		// of ids. A row for one would say no twice and explain nothing.
		if (mon.id <= 0) continue;

		smsMon row;
		row.mon = mon;
		row.id = mon.id;
		row.name = smsPlain(mon.to_string());
		row.image = mon.image;
		row.phylum = mon.phylum.to_string();
		row.element = mon.attack_element.to_string();
		row.boss = mon.boss;
		row.copyable = mon.copyable;
		row.canSword = smsCanSword(mon);
		// mafia's answer is "not flagged NOWISH", which is how the game states it
		// too: the wiki keeps a list of the exceptions, not a list of the allowed.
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
			smsPrice p = smsPriceOf(d.drop);
			row.drops[count(row.drops)] = new smsDrop(d.drop, d.rate, d.type, p.price, p.from);
		}

		foreach i, b in bots {
			if (!(botCats contains i)) continue;
			if (!(botCats[i] contains mon.id)) continue;
			row.canFax = true;
			row.bots[count(row.bots)] = b.id;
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
// Is this actually the bank's page?
//
// Lives here, beside the parser, because the first version of it lived in the
// Refresh and was never tested: it compared against "whichchoice value=1517"
// while the game writes name="whichchoice" value="1517", so it refused every
// real page and passed a fixture that had been written the same wrong way.
// A guard that has never seen the thing it guards against is not a guard.
boolean smsIsBankPage(string page) {
	matcher m = create_matcher("name=\"?whichchoice\"?\\s+value=\"?1517", page);
	return m.find();
}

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
