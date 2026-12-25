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

// --- what the page remembers ------------------------------------------------------------------
//
// KoLmafia preferences, which is what the browser's own localStorage used to be. Both reasons
// are the reader's rather than the code's: a preference follows the CHARACTER, so the page opens
// the same way in a second window, in another browser and in KoLmafia's own, where three
// localStorages are three different memories of one page; and a preference is a thing a person
// can read and change in KoLmafia itself, which a blob of JSON in a browser is not.
//
// Named preferences for that second reason too. One JSON preference holding all of them would
// save seven lines here and cost the only thing this is for.
string SMS_PREF_OPEN = "smsFiltersOpen";
string SMS_PREF_HEAD = "smsHeaderOpen";
string SMS_PREF_MONSTERS = "smsMonstersOpen";
string SMS_PREF_TICKS = "smsFilterTicks";
string SMS_PREF_ITEM = "smsItemBonus";
string SMS_PREF_KILLS = "smsKills";
string SMS_PREF_COND = "smsConditional";
string SMS_PREF_SOURCE = "smsPriceSource";
// Sweet Synthesis's two. Its own names rather than the ones above, because the pages remember
// different things: a tick on Summon my Summoner names a place or a flag, and a tick here names a
// kind of candy or a property its effect carries, so one shared preference would have each page
// opening under the other's ticks.
string SYN_PREF_TICKS = "synFilterTicks";
string SYN_PREF_SORT = "synSort";

// Summon Clip Art's two, for the same reason again: a tick here names one of the ten pictures or a
// kind of item, which means nothing on either page above.
string CLP_PREF_TICKS = "clpFilterTicks";
string CLP_PREF_SORT = "clpSort";

// The ticked filters as the preference holds them: the tokens, separated by single spaces, which
// is the shape a row's own data-f already carries. Parsed here rather than where it is used, so
// the page that reads the preference and the endpoint that writes it cannot come to disagree
// about the separator.
boolean [string] smsPickedTicks(string raw) {
	boolean [string] picked;
	foreach i, word in raw.split_string(" ") {
		if (word != "") picked[word] = true;
	}
	return picked;
}

// A tick's own attribute, so the page draws itself already filtered rather than drawing clean
// and having the script re-tick it a moment later.
string smsTicked(boolean [string] picked, string token) {
	return (picked contains token) ? " checked" : "";
}

// The ticks on their way IN, from a request. Tokens and single spaces, which is the alphabet
// smsSlug builds a token from and nothing else: anything outside it did not come from the page,
// and the right answer to that is to save nothing rather than to save part of it. It is also
// what keeps a newline out of the settings file, where a preference is one line.
//
// Capped as well as checked. There are 1,461 rows but only ~120 ticks, so a string this long is
// not a list of filters whatever it is made of.
string smsCleanTicks(string raw) {
	if (raw == "" || raw.length() > 2000) return "";
	matcher m = create_matcher("^[a-z0-9 -]+$", raw);
	return m.find() ? raw : "";
}

// Which column a table is sorted by, as the preference holds it: a column's own name, or "cat-"
// and a property key, then ":asc" or ":desc".
//
// ONE ALPHABET WITH THE TICKS ABOVE, hyphens and no dots, which is why the page writing this had
// its tokens rewritten rather than carried across as they were. smsCleanTicks allows [a-z0-9 -]
// because the ticks are space-joined into one preference; a token spelled "c.item" would have been
// refused by that function and silently stored as nothing, and a reader would have seen a page that
// forgets its filters with no error anywhere to explain it.
//
// CHECKED BY SHAPE, NOT BY VOCABULARY, and that is the deliberate half of it. Listing the valid
// column and property names here would mean this file knowing Sweet Synthesis's categories, and a
// page that gained a thirteenth property would be writing a token its own settings endpoint
// refused. The shape is what a preference actually needs guarding against -- a newline would be a
// second line in a one-line-per-preference file, and a space would read as a tick separator -- and
// a token naming a column that has since gone simply matches nothing, so the page opens under its
// default sort. That is a harmless wrong answer where a corrupt settings file is not.
string smsCleanSort(string raw) {
	if (raw == "" || raw.length() > 100) return "";
	matcher m = create_matcher("^(cat-)?[a-z]+:(asc|desc)$", raw);
	return m.find() ? raw : "";
}

// A number the reader typed, held to the range its own input offers. to_int of something that is
// not a number is 0 in ASH, which is a fine answer for both of the numbers this guards.
int smsClamp(string raw, int low, int high) {
	int n = raw.to_int();
	if (n < low) return low;
	if (n > high) return high;
	return n;
}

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
	// Both sources, on every drop, because the reader switches between them with a tick and the
	// columns are re-worked in the browser rather than re-drawn here. "price" is the page's
	// DEFAULT -- Irrat's file -- so that the field with the plain name is the number on screen.
	int price;             // Meat each from Irrat's file, 0 when it has no Meat value at all
	string priceFrom;      // "irrat", "mall", "autosell", or "" when there is no price
	int priceMafia;        // the same drop at KoLmafia's own stored price
	string priceMafiaFrom; // "mall", "autosell", or ""
	// Irrat's two extra columns, and whether its file names this item at all. A price with no
	// sales behind it is the thing KoLmafia's feed cannot tell you, so "sold" is worth carrying
	// even when it is 0 -- especially then, since 46% of priced items sold nothing last week.
	int sold;              // copies sold in the last week
	int lastSold;          // what the last one went for
	boolean inFeed;        // false means Irrat's file has no row for it, so sold/lastSold say nothing
	// How many of the item one dropping kill gives. 1 for all but the 79 multidrops here; see
	// "how many a multidrop gives" below for where the other number comes from and why it
	// cannot come from item_drops_array.
	float each;
	string eachSpec;  // as KoLmafia's data writes it, "3" or "8-12"; "" when it is the plain 1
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
	// The Manuel's third flavour icon (see the panel's badge grid): a monster at 10000 always
	// wins initiative, one at -10000 never does, and anything between is the percentage.
	int init;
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
	// Its zone is retired content: reachable by summoning and by nothing else. A place group of
	// its own would be "Removed Areas", a root, and 264 rows wide -- exactly the coarseness
	// smsZonePlaces exists to avoid -- so it is a flag instead.
	boolean retired;
	// One of the 14 the game marks ULTRARARE. No route reaches one -- every one of them is
	// NOCOPY, and mafia reads NOCOPY as NOWISH too (MonsterData's noWish is
	// "NOWISH || boss || noCopy" unless an explicit WISH overrides) -- so Summon my Summoner
	// carries none of them and never reads this field. Meowster Thief does: a cat burglar
	// robs whatever you walked into, and whether it can rob THESE is the page's least
	// believable claim, so it needs to be a tick of its own there.
	boolean ultraRare;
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

// The wiki's own search, which is how every name on every one of these pages is linked.
//
// Searched rather than linked straight at a page: a monster whose wiki page is named for a
// disambiguation ("Knob Goblin Elite Guard (monster)") still lands, and a name we have
// slightly wrong lands on a search instead of a red link.
//
// A PLAIN AMPERSAND, not &amp;. This is a URL, not markup: whoever writes it into HTML
// escapes it there, once. Baking the entity in looked right in a row -- which puts it
// straight into an href -- and was wrong in a popup, where the script escapes what it is
// given and the browser then read the parameter as "amp;search". The wiki got go=Go and no
// search term at all, which looks like a working link right up until you follow one.
//
// Decoded first, because a KoL name arrives carrying its own entities and the wiki is being
// asked for the real characters.
string smsWikiSearch(string looking) {
	return "https://wiki.kingdomofloathing.com/index.php?go=Go&search="
		+ smsPlain(looking).url_encode();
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

// smsJson() escapes the contents and NOTHING ELSE, which has now caught two pages out -- a field
// written as `"name":` + smsJson(x) is valid-looking JSON that parses as far as the first string
// and then stops, and the page says only that it could not read its own data. So the quoted form
// is its own function, and a caller that wants a JSON string wants this one.
string smsJsonText(string value) {
	return "\"" + smsJson(value) + "\"";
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

// A NAME FROM KoLMAFIA, READY TO PUT ON A PAGE. Decoded, then escaped.
//
// This is the repository's way and it is worth having in one place, because the
// obvious alternative is a trap in both directions. A KoL name arrives from
// KoLmafia carrying its own entities -- the Jalapeno Saucesphere comes out with
// an &ntilde; in it, and 371 of KoLmafia's items, effects, monsters, skills,
// zones, familiars and outfits are written the same way -- so a reader that only
// escapes turns the ampersand into "Jalape&ntilde;o" on screen, and a reader that
// only decodes has an apostrophe ending the next attribute it is written into.
//
// smsPlain() decodes to the real character and smsAttr() escapes the five that
// markup cannot hold, which works in an attribute whichever quote it used and
// needs the page to declare a charset, which every page here does.
//
// WHAT THIS IS NOT FOR: a value going back to KoLmafia. A form field, an option's
// value, a data- attribute an endpoint reads -- those carry KoLmafia's own
// spelling, because that is what KoLmafia will be asked to look up. Moods has
// both on one line and is the example: the option displays the decoded name and
// carries the encoded one.
//
// It also does not make markup out of a name that IS markup. A few of KoLmafia's
// items are ("ectoplasm <i>au jus</i>"), and this shows the tags rather than
// rendering them; Sweet Synthesis, where those land, says so and uses innerHTML.
string smsName(string raw) {
	return smsAttr(smsPlain(raw));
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
	// falls every time -- and "always" beside Meat columns that correctly leave +item out of
	// it would read as the page contradicting itself.
	case "f":  return "fixed rate, no +item";
	case "a":  return "stealable accordion";
	case "m":  return "multiple";
	case "0":  return "rate unknown";
	}
	return "";
}

// --- how many a multidrop gives ---------------------------------------------------------------

// A drop flagged `m` gives SEVERAL of the item per kill -- Krakrox the Barbarian's row in
// KoLmafia's data reads "3 time residue (m100)" -- and no ASH function will tell a script that 3.
//
// The record item_drops_array answers with is "{item drop; float rate; string type;}", three
// fields, and the Java that fills it never reads the count. MonsterDrop.itemCount() has exactly
// three references in all of KoLmafia: the zone display's HTML, the annotation it injects into the
// fight page, and the interface declaration. The monster proxy's 45 fields have no count, nor does
// any of the 32 library functions that take a monster. monster_manuel_text carries no drop list at
// all. The two CLI commands that do print the count take a LOCATION, which is no use to a page
// about monsters you summon rather than walk into -- Krakrox has no location.
//
// So the count is read from KoLmafia's own data file instead, over the one route a script has to
// it: file_to_array hands an http or https name straight to DataUtilities.getReader, so it can
// fetch a URL rather than a local file. The figures are therefore KoLmafia's own, not this page's
// guesses, and nothing about the game is committed to this repository.
//
// Cached for a week in data/, because the file is 429KB and the page would otherwise fetch it on
// every draw. A failed fetch is never fatal: the previous cache stands however old it is, and with
// no cache at all every count falls back to 1 and the row keeps the marker saying it gives
// several. That is what the page did before this existed, so the worst case is the old behaviour
// rather than a new wrong number.
string SMS_MULTI_FILE = "sms_multidrop.txt";
string SMS_MULTI_URL =
	"https://raw.githubusercontent.com/kolmafia/kolmafia/main/src/main/resources/data/monsters.txt";
int SMS_MULTI_MS = 7 * 24 * 60 * 60 * 1000;

record smsMulti {
	float mean;   // items per dropping kill: 3, or 10 for a range written 8-12
	string spec;  // that range as the data writes it, so the panel can show it rather than its mean
};

// A count as KoLmafia writes it -- "3", or "8-12" -- as a number the arithmetic can use.
//
// The mean of the range, not its low end: a reader planning 25 kills of something that gives 8-12
// wants the 250 they will get, and the low end would understate every one of the 36 drops here
// written as a range. The spec is carried alongside so the panel can still say 8-12 and not
// pretend the data was more precise than it is.
smsMulti smsMultiFromSpec(string spec) {
	string [int] ends = spec.split_string("-");
	int low = ends[0].to_string().to_int();
	int high = count(ends) > 1 ? ends[1].to_string().to_int() : low;
	return new smsMulti((low + high).to_float() / 2.0, spec);
}

// monster id -> item id -> how many, read out of KoLmafia's monsters.txt.
//
// Split from the fetch so a fixture can be handed to it. The format is tab separated: name, id,
// image, attributes, then one field per drop, each "<name> (<flag><rate>)" with the count written
// into the name itself.
//
// The contains_text gate before the matcher is not decoration: there are 2,397 lines with three
// drops each, and building a matcher for all of them to find 180 takes twenty times as long as
// this does.
smsMulti [int, int] smsParseMonsterData(string raw) {
	smsMulti [int, int] found;
	foreach i, line in raw.split_string("\n") {
		string trimmed = line.replace_string("\r", "").to_string();
		if (trimmed == "" || trimmed.starts_with("#")) continue;
		string [int] f = trimmed.split_string("\t");
		if (count(f) < 5) continue;
		int monId = f[1].to_string().to_int();
		if (monId <= 0) continue;
		for j from 4 to count(f) - 1 {
			if (!f[j].contains_text("(m")) continue;
			matcher drop = create_matcher("^(.+) \\(([pncfam0])?([0-9.]+)\\)$", f[j]);
			if (!drop.find()) continue;
			if (group(drop, 2) != "m") continue;
			// The count and the name, in one matcher with no optional group: group() on a
			// group that did not take part is its own trap, and a range is just as easily
			// split afterwards.
			matcher many = create_matcher("^([0-9]+(?:-[0-9]+)?) (.+)$", group(drop, 1));
			if (!many.find()) continue;
			// The name as the data writes it, entities and all: KoLmafia's own item name
			// holds "Rubee&trade;" too, so to_item takes it directly and decoding it first
			// would be looking up a name that exists nowhere. All 180 resolve this way.
			item thing = group(many, 2).to_item();
			if (thing == $item[none]) continue;
			found[monId, thing.to_int()] = smsMultiFromSpec(group(many, 1));
		}
	}
	return found;
}

// Our own cache, which is the same thing in three columns of numbers and one count.
string smsMultidropFileText(smsMulti [int, int] multi, int when) {
	buffer out;
	out.append("# how many a multidrop gives, from KoLmafia's own monster data:\n");
	out.append("# " + SMS_MULTI_URL + "\n");
	out.append("# fetched\t" + when + "\n");
	out.append("# monster id, item id, count\n");
	foreach monId, itemId, several in multi {
		out.append(monId + "\t" + itemId + "\t" + several.spec + "\n");
	}
	return out.to_string();
}

smsMulti [int, int] smsParseMultidropFile(string raw) {
	smsMulti [int, int] found;
	foreach i, line in raw.split_string("\n") {
		string trimmed = line.replace_string("\r", "").to_string();
		if (trimmed == "" || trimmed.starts_with("#")) continue;
		string [int] cols = trimmed.split_string("\t");
		if (count(cols) < 3) continue;
		int monId = cols[0].to_string().to_int();
		int itemId = cols[1].to_string().to_int();
		if (monId <= 0 || itemId <= 0) continue;
		found[monId, itemId] = smsMultiFromSpec(cols[2].to_string());
	}
	return found;
}

// When the cache was written, in epoch milliseconds, or 0 if it does not say.
//
// Written into the file rather than taken from its modification time, because ASH has no way to
// ask a file how old it is -- and a cache whose age cannot be read is a cache that is either
// fetched every draw or never refreshed again.
int smsMultidropFetched(string raw) {
	// Both escapes doubled, so the regex sees them and not ASH: a bare "\\d" in an ASH string
	// literal is not a digit class by the time the matcher is built.
	matcher m = create_matcher("(?m)^# fetched\\t(\\d+)", raw);
	return m.find() ? group(m, 1).to_string().to_int() : 0;
}

smsMulti [int, int] smsMultidrops() {
	// Not `path`: that is one of ASH's reserved words, and a declaration using it does not
	// compile at all -- which a relay script serves as a one-byte 404 with the reason only in
	// KoLmafia's log.
	string cacheFile = "data/" + SMS_MULTI_FILE;
	string have = file_to_buffer(cacheFile).to_string();
	if (have != "" && now_to_int() - smsMultidropFetched(have) < SMS_MULTI_MS) {
		return smsParseMultidropFile(have);
	}

	string [int] lines = file_to_array(SMS_MULTI_URL);
	buffer whole;
	foreach i, line in lines {
		whole.append(line);
		whole.append("\n");
	}
	smsMulti [int, int] fresh = smsParseMonsterData(whole.to_string());
	// Nothing came back, or something came back that parsed to nothing: either way the cache we
	// already have is better than the empty answer, even a year old. A count that is one week
	// stale is right about every monster that existed last week; an empty map is wrong about 79
	// rows at once.
	if (count(fresh) == 0) return smsParseMultidropFile(have);

	buffer_to_file(smsMultidropFileText(fresh, now_to_int()).to_buffer(), cacheFile);
	return fresh;
}

// --- what a drop is worth ---------------------------------------------------------------------

// Two sources price this page, and they disagree where it matters most.
//
// KoLmafia's own stored price (historical_price) is the ASK price of the 5th cheapest copy, as
// recorded by whoever last searched the mall for it -- MallPriceManager.NTH_CHEAPEST_COUNT. It is
// free to read and a day old, and it is wrong in one way this page is unusually exposed to: it
// reports a PARKED price as a market price. 36 items in that feed sit above a hundred billion
// Meat, one of them at 999,999,999,949 against Irrat's 110,000,000 -- with nothing sold all week.
// The Long run column multiplies a drop rate by that, so one parked item can carry a whole row.
//
// Irrat's file is the other, and it is not a re-pricing: it covers every item KoLmafia's feed does
// plus eleven, the median ratio between them is exactly 1.000 and 36% of the prices are identical.
// The disagreement is concentrated -- a third cheaper at the tenth percentile, which is the
// selling-at-a-loss and parked-price correction -- and it carries the one thing KoLmafia's feed has
// no column for: how many sold in the last week.
//
// Neither is a mall search. A search is a request to the game and the Meat columns ask after 3,861
// items on every draw: measured at 13ms for all of them against several minutes of requests.
//
// Irrat's own header is clear about its scope, and it is worth repeating rather than implying: the
// prices are for saying what an item is worth, not what you can sell it for. They ignore
// well_stocked, ignore limits, and do not notice somebody selling at a loss. That is the right
// trade for a page answering "is this monster worth killing".
string SMS_PRICE_FILE = "data/irrats_item_prices.txt";

record smsItemPrice {
	int price;     // Irrat's estimate, 0 when the file has no usable one
	int sold;      // copies sold in the last week; 0 is an answer, not a gap
	int lastSold;  // what the last one went for
};

// item id -> Irrat's row for it, read out of the file libraryaddict/KolItemPrices installs.
//
// Split from the reader below for the same reason smsParseZoneList is split from smsZones: the
// reader needs the real file and a test needs a fixture. Five tab separated columns, with a
// "Last Updated:" line first and a block of "#" comments after it -- both fall out of the column
// count and the id check without being named.
//
// A price of -1 means Irrat has none, exactly as KoLmafia's own feed writes -1 for the same thing.
// It is stored as 0 so that every reader asks "> 0" and nobody has to remember the sentinel;
// sold and lastSold are kept regardless, since the row still existing is itself information.
smsItemPrice [int] smsParseItemPrices(string raw) {
	smsItemPrice [int] found;
	foreach i, line in raw.split_string("\n") {
		string trimmed = line.replace_string("\r", "").to_string();
		if (trimmed == "" || trimmed.starts_with("#")) continue;
		string [int] f = trimmed.split_string("\t");
		if (count(f) < 5) continue;
		int id = f[0].to_string().to_int();
		if (id <= 0) continue;
		int price = f[2].to_string().to_int();
		found[id] = new smsItemPrice(price > 0 ? price : 0,
			f[3].to_string().to_int(), f[4].to_string().to_int());
	}
	return found;
}

// No cache file and no fetch, unlike the multidrop counts and the zone tree: this one is already
// on disk, installed by the dependency in dependencies.txt and refreshed by the "git update" the
// reader already runs. Fetching our own copy would be a second download of a file they have.
//
// An absent or unreadable file gives an empty map, which is the whole not-installed story: every
// price then falls through to KoLmafia's, the page says so once, and the tick that chooses between
// them is disabled. The worst case is the answer this page gave before Irrat's file existed.
smsItemPrice [int] smsItemPrices() {
	smsItemPrice [int] none;
	buffer raw = file_to_buffer(SMS_PRICE_FILE);
	if (raw.length() == 0) return none;
	return smsParseItemPrices(raw.to_string());
}

// Reads the file again rather than being handed the map, the same way smsBankRead sits beside
// smsBank: an empty map and a missing file look identical to a caller counting entries, and the
// page has to tell "not installed" from "installed and empty" to know what to say.
boolean smsItemPricesRead() {
	return file_to_buffer(SMS_PRICE_FILE).length() > 0;
}

// One item's price in Meat, and where that price came from.
record smsPrice {
	int price;
	string from;
};

// KoLmafia's stored price, then autosell. An untradeable item has no mall price by definition and
// its autosell is the only Meat anybody can get for it; a tradeable one's autosell is a small
// fraction of its mall price and would understate the row badly, which is why the order is this
// way round and not "whichever is larger". 299 drops have neither and are worth nothing in Meat,
// which is a true answer rather than a missing one.
smsPrice smsPriceMafia(item thing) {
	int mall = historical_price(thing);
	if (mall > 0) return new smsPrice(mall, "mall");
	int auto = autosell_price(thing);
	if (auto > 0) return new smsPrice(auto, "autosell");
	return new smsPrice(0, "");
}

// The same answer from Irrat's file, falling through to the chain above when it has no price for
// the item -- which is the 87 rows it writes as -1, anything it has never listed, and every item
// at all when the file is not installed. So this source can never be worse covered than the other
// one: at worst it IS the other one, and says "mall" or "autosell" when it is.
smsPrice smsPriceIrrat(item thing, smsItemPrice [int] feed) {
	int id = thing.to_int();
	if (feed contains id && feed[id].price > 0) {
		return new smsPrice(feed[id].price, "irrat");
	}
	return smsPriceMafia(thing);
}

// --- what one would COST, which is a different question -----------------------------------------
//
// Everything above answers what a drop is WORTH, and prefers Irrat's file for it because the ask
// price reports a PARKED listing as a market price -- 36 items in KoLmafia's feed sit above a
// hundred billion Meat, and a column that totals a page of drops can be carried entirely by one of
// them.
//
// A page about BUYING has the opposite need, and the objection does not apply to it: the ask is
// the fifth cheapest listing as recorded by whoever last searched the mall
// (MallPriceManager.NTH_CHEAPEST_COUNT), which is what you would actually pay. Irrat's prices are
// explicitly not that -- his own header says they are meant to say what an item is worth, not what
// you can sell it for, and they "do not respect well_stocked, do not respect limits and do not
// understand when someone is selling at a loss".
//
// So a caller names the question it is asking, and there are two functions rather than one with a
// flag.
//
// THE SAME NUMBER THE MAXIMIZER SCREENS WITH. historical_price() is MallPriceDatabase.getPrice(),
// which is what CheckedItem.potentialMallQuantity reads when the maximizer decides whether to
// offer you something you do not own. Two differences worth knowing rather than discovering: the
// maximizer includes anything priced under TWICE your limit, on the reasoning that the current
// price may be lower than the record; and when it validates an actual purchase it calls
// MallPriceManager.getMallPrice(), which runs a LIVE mall search. This never does -- a search is
// one request to KoL per item, and these pages ask after hundreds at a time -- so what you would
// pay can differ from what is shown. The figure is the record, not a quote.
record smsAsk {
	int price;   // Meat for one, 0 when nothing in KoLmafia's record prices it
	float age;   // days since that figure was recorded, -1 where there is none
};

// NO AUTOSELL FALLBACK, where the worth chain has one: the autosell counter is what KoL pays YOU,
// and there is no shop anywhere that sells an item for it. A price of 0 here means nobody has
// recorded a listing, which is the honest answer for a page about buying.
smsAsk smsPriceAsk(item thing) {
	if (thing == $item[none]) return new smsAsk(0, -1.0);

	int asked = historical_price(thing);
	if (asked <= 0) return new smsAsk(0, historical_age(thing));
	return new smsAsk(asked, historical_age(thing));
}

// A row's drops as the Meat columns need them, and nothing else: one record
// per drop as flag:rate:price[:mafiaPrice][:count][:sold], joined by a pipe.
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
//
// A fifth field for the count, and ONLY when it is not 1: 3,782 of the 3,861
// drops here give one of the item, and writing ":1.0" on every one of them is
// 15KB of attribute saying nothing. The script reads a missing field as 1.
// It stays LAST because it is the optional one, and an optional field anywhere
// else makes every field after it ambiguous to a positional reader.
//
// The fourth field, KoLmafia's price, is left EMPTY when the two sources agree
// about the drop -- which they do for 36% of items, and for every item at all
// when Irrat's file is not installed. The script reads an empty fourth field as
// "the same as the third", so the usual drop packs ":25.00:100:" rather than
// saying 100 twice.
//
// A SIXTH field, how many sold in the last week, for the sales-volume
// highlight -- which asks of every row on every keystroke whether the Meat it
// claims is in drops that actually move. That is the same per-row, per-draw
// question the Meat columns ask, so it is answered from the same attribute
// rather than from the lazily-parsed JSON block: forcing a two-megabyte parse
// on everybody to colour a row would undo the reason this pack exists.
//
// EMPTY MEANS NOBODY COUNTED, which is not nobody bought. Irrat's file has no
// row at all for some items and a row saying 0 for a great many -- 46% of
// priced items sold nothing last week -- and the highlight treats those two
// very differently, so a 0 has to arrive as a 0 and an absence as an absence.
// It is the only field here whose zero is written out rather than omitted.
//
// It costs about 20KB over the whole page, most of it in the empty fourth and
// fifth fields it now has to hold a place for. That is the price of not
// parsing two megabytes, and it is the right way round.
string smsDropPack(smsDrop [int] drops) {
	buffer p;
	foreach i, d in drops {
		if (i > 0) p.append("|");
		p.append(d.flag + ":" + to_string(d.rate, "%.2f") + ":" + d.price);
		// Greater than 1, not "not 1": an smsDrop built without the field at all leaves it at
		// ASH's 0.0, and a count of nothing is not a count. Both cases mean the same thing to
		// the reader and should write the same nothing.
		boolean needEach = d.each > 1.0;
		string mafia = d.priceMafia == d.price ? "" : d.priceMafia.to_string();
		// "" when Irrat's file has never listed the item, which the reader must be able to tell
		// from the 0 that means it listed it and nothing moved.
		string sold = d.inFeed ? d.sold.to_string() : "";
		// Every optional field holds a place for the ones after it, because they are read by
		// position: a count with no empty price before it would be read as KoLmafia's price,
		// and a sold figure with no empty count before it as a count.
		if (mafia != "" || needEach || sold != "") p.append(":" + mafia);
		if (needEach || sold != "") {
			p.append(":" + (needEach ? to_string(d.each, "%.1f") : ""));
		}
		if (sold != "") p.append(":" + sold);
	}
	return p.to_string();
}

// --- what a zone is called, and what it sits inside -------------------------------------------

// ASH cannot name a zone, which is why this page used to label the Time-Twitching Tower "Twitch".
//
// The location proxy offers four fields and not one of them is the zone's own name: `zone` is
// KoLmafia's internal code ("Twitch", "Manor0"), `parent` the code above it, `parentdesc` the
// description of THAT parent -- so a Twitch location reports "Seaside Town" and the tower
// disappears -- and `root` the top of the chain. "Time-Twitching Tower" is the description of the
// location's own zone, which lives in AdventureDatabase.ZONE_DESCRIPTIONS and is exposed to no
// script. file_to_array("zonelist.txt") returns nothing, the same jar-not-on-disk problem
// monsters.txt has.
//
// So the tree is read from KoLmafia's own zonelist.txt over the same route, and for the same
// reasons, as the multidrop counts above: see that section for why fetching a data file is the
// only way and why a week-old cache beats an empty answer. 148 zones of
// "zone / parent / description / [item or path]".
string SMS_ZONE_FILE = "sms_zonelist.txt";
string SMS_ZONE_URL =
	"https://raw.githubusercontent.com/kolmafia/kolmafia/main/src/main/resources/data/zonelist.txt";
int SMS_ZONE_MS = 7 * 24 * 60 * 60 * 1000;

record smsZone {
	string parent;  // the code above it; a root is its own parent, which is how zonelist says root
	string desc;    // what a person calls it -- "Time-Twitching Tower"
	string gate;    // the item or path that opens it, for the 46 zones that have one; "" otherwise
};

// zone code -> that zone, from the text of KoLmafia's zonelist.txt.
//
// Split from the fetch so a fixture can be handed to it, the same shape as smsParseMonsterData.
// The leading line is a version number rather than data, and is dropped by the same rule that
// drops a short line: it has no tabs in it.
smsZone [string] smsParseZoneList(string raw) {
	smsZone [string] found;
	foreach i, line in raw.split_string("\n") {
		string trimmed = line.replace_string("\r", "").to_string();
		if (trimmed == "" || trimmed.starts_with("#")) continue;
		string [int] f = trimmed.split_string("\t");
		if (count(f) < 3) continue;
		string code = f[0].to_string();
		if (code == "") continue;
		found[code] = new smsZone(f[1].to_string(), f[2].to_string(),
			count(f) > 3 ? f[3].to_string() : "");
	}
	return found;
}

// Our own cache, which is the same four columns.
string smsZoneFileText(smsZone [string] tree, int when) {
	buffer out;
	out.append("# the zone tree, from KoLmafia's own zone list:\n");
	out.append("# " + SMS_ZONE_URL + "\n");
	out.append("# fetched\t" + when + "\n");
	out.append("# zone, parent, description, gate\n");
	foreach code, z in tree {
		out.append(code + "\t" + z.parent + "\t" + z.desc + "\t" + z.gate + "\n");
	}
	return out.to_string();
}

// Read back by the same parser, because the cache is written in the format it came in. A gate of
// "" writes an empty fourth column, which split_string keeps, so the row still has four fields.
smsZone [string] smsParseZoneFile(string raw) {
	return smsParseZoneList(raw);
}

// When the cache was written, in epoch milliseconds, or 0 if it does not say. Both escapes
// doubled for the same reason smsMultidropFetched doubles them -- a bare "\d" in an ASH string
// literal is not a digit class by the time the matcher is built.
int smsZoneFetched(string raw) {
	matcher m = create_matcher("(?m)^# fetched\\t(\\d+)", raw);
	return m.find() ? group(m, 1).to_string().to_int() : 0;
}

smsZone [string] smsZones() {
	// Not `path`, which is a reserved word; see smsMultidrops.
	string cacheFile = "data/" + SMS_ZONE_FILE;
	string have = file_to_buffer(cacheFile).to_string();
	if (have != "" && now_to_int() - smsZoneFetched(have) < SMS_ZONE_MS) {
		return smsParseZoneFile(have);
	}

	string [int] lines = file_to_array(SMS_ZONE_URL);
	buffer whole;
	foreach i, line in lines {
		whole.append(line);
		whole.append("\n");
	}
	smsZone [string] fresh = smsParseZoneList(whole.to_string());
	// The cache we already have beats an empty answer however old it is, exactly as with the
	// multidrop counts: a week-stale tree is right about every zone that existed last week.
	if (count(fresh) == 0) return smsParseZoneFile(have);

	buffer_to_file(smsZoneFileText(fresh, now_to_int()).to_buffer(), cacheFile);
	return fresh;
}

// A root is a zone with nothing above it. zonelist writes that as a zone whose parent is itself
// ("Town" under "Town"), and a code the tree has never heard of is treated as one too, since
// there is nothing above it to climb to either.
boolean smsZoneIsRoot(smsZone [string] tree, string code) {
	if (!(tree contains code)) return true;
	string up = tree[code].parent;
	return up == "" || up == code;
}

// The top of a code's chain, which is what says whether a zone is retired content.
string smsZoneRoot(smsZone [string] tree, string code) {
	string at = code;
	boolean [string] seen;
	while (!smsZoneIsRoot(tree, at) && !(seen contains at)) {
		seen[at] = true;
		at = tree[at].parent;
	}
	return at;
}

// What to call the places a zone belongs to: its own name, plus every name above it that is not a
// root's.
//
// Climbing all the way is what makes a filter useless -- every zone in town rolls up to "Seaside
// Town", which is 265 of the 1,449 copyable monsters and tells a reader nothing. Stopping at the
// zone's own name is what loses Spookyraven, whose four floors are four separate codes (Manor0 to
// Manor3) under a "Manor" that has no locations of its own: without the climb there is no
// Spookyraven Manor group at all, and with it there is one of 56.
//
// A root kept as a zone's OWN name is right and is not the same thing: the 22 monsters whose zone
// really is Town do live in town proper.
void smsZonePlaces(smsZone [string] tree, string code, boolean [string] into) {
	if (!(tree contains code)) {
		// No tree -- a failed fetch with no cache -- so the code itself stands in. That is
		// what the page showed before this existed, which is the right thing to fall back to.
		into[code] = true;
		return;
	}
	into[tree[code].desc] = true;
	string at = code;
	boolean [string] seen;
	while (!smsZoneIsRoot(tree, at) && !(seen contains at)) {
		seen[at] = true;
		at = tree[at].parent;
		if (!smsZoneIsRoot(tree, at)) into[tree[at].desc] = true;
	}
}

// Every place name smsZonePlaces can produce -> the name at the top of its chain.
//
// What the filter box's sub-headings are built from. The places are one group to the filter and
// have to stay one -- a monster lives in one or two of them, so ANDing a tick from one half of a
// split against a tick from the other would ask for a monster in both and show nothing -- but a
// hundred-odd names in one alphabetical strip is a thing to scroll rather than to read. The
// division already in the data is the root that smsZonePlaces deliberately leaves OUT of the
// names themselves (see its own comment): the Christmas years and White Wednesday under Removed
// Areas, the Spookyraven floors and the Monorail under Seaside Town.
//
// Keyed by the name, since a name is all a row carries. No two zones in the tree share a
// description today, so that key is unambiguous; if two ever did, the later line in zonelist
// would decide the sub-heading and nothing else would change.
string [string] smsPlaceRoots(smsZone [string] tree) {
	string [string] roots;
	foreach code, z in tree {
		string top = smsZoneRoot(tree, code);
		roots[z.desc] = (tree contains top) ? tree[top].desc : top;
	}
	return roots;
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
			// Decoded here, at the one place a location's NAME enters the page, rather
			// than at each of the four that print or search it: KoLmafia stores these as
			// the game writes them, so "LavaCo&trade; Lamp Factory" went into the Where
			// column, into the panel's zone list and into the find box exactly like that
			// on both pages. The group CODE beside it is deliberately left alone -- it is
			// looked up against the cached zone tree, which stores whatever KoLmafia
			// handed over, and a decoded code would match nothing in it.
			zones[mon, smsPlain(place.to_string())] = true;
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

// One bot's list, parsed once.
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
//
// <actual_name>, NOT <name>, AND THE DIFFERENCE IS SOMEBODY ELSE'S BUSINESS.
// They are the same string in 293 of onlyfax's 295 rows and in all 467 of
// easyfax's. In the two where they differ, <name> holds A PLAYER'S HANDLE and
// <actual_name> holds the monster: the game calls that fight "somebody else's
// butt" (1049) and the bot files it under whose butt it was.
//
// Which id is read does not change -- the command brackets 1049 either way, so
// the catalogue below has always had those two rows right. What changes is the
// name a reader is SHOWN, which until there was a page showing names nothing
// used.
//
// The command keeps the handle, because the command is what the bot is sent and
// it answers to nothing else: "[1049]<handle>'s butt" is the request. So the
// handle rides in the wire format and never in what is drawn, which is why
// `shown` and `command` are separate fields here rather than one string used for
// both. Neither is stored by this repository: both lists are read out of the
// player's own KoLmafia data directory at run time, and the operator's player id
// in <botdata> is parsed by nothing here at all.
//
// Returned whole, with the id, the name, the command and the category, because
// the two things that want this list want different parts of it: the catalogue
// below needs id -> category, and the Fax page needs the command, which is the
// string a bot is actually sent and is not always the name. One parser, so the
// two cannot come to disagree about what a bot carries.
record smsBotMonster {
	int id;          // 0 when nothing in the entry names a monster KoLmafia knows
	string shown;    // what a reader sees, with the bot's bookkeeping taken out
	string command;  // what the bot is sent, comment and all, exactly as it needs it
	string category; // the bot's own, "" where it files everything under None
};

smsBotMonster [int] smsBotRows(string bot) {
	smsBotMonster [int] rows;
	buffer xml = file_to_buffer("data/" + bot + ".xml");
	if (xml.length() == 0) return rows;

	matcher m = create_matcher(
		"<name>[^<]*</name>\\s*<actual_name>([^<]*)</actual_name>"
		+ "\\s*<command>([^<]*)</command>\\s*<category>([^<]*)</category>", xml);
	while (m.find()) {
		string plain = smsPlain(group(m, 1));
		string cmd = smsPlain(group(m, 2));
		// The category is escaped like the rest of the file, so "LT&amp;T Office"
		// would otherwise be shown and searched with its entity still in it.
		string cat = smsPlain(group(m, 3));

		int id = 0;
		matcher bracket = create_matcher("^\\[(\\d+)\\]", cmd);
		if (bracket.find()) {
			id = group(bracket, 1).to_int();
		} else {
			// Read before the comment is taken out, which is the only place it is.
			matcher hidden = create_matcher("monsterid:\\s*(\\d+)", plain);
			if (hidden.find()) id = group(hidden, 1).to_int();
		}

		// The comment is the bot's bookkeeping and no part of any name. It comes
		// out of what is shown and stays in what is sent -- and it has to come out
		// before this reaches a page, since the JSON is written into a <script>
		// element and a comment opener inside one ends the script early.
		string shown = create_matcher("<!--.*?-->", plain).replace_all("");
		// ASH has no trim().
		shown = create_matcher("^\\s+|\\s+$", shown).replace_all("");

		if (id <= 0) {
			monster guess = shown.to_monster();
			if (guess != $monster[none]) id = guess.id;
		}

		// easyfax files its whole list under the literal category "None", which
		// says nothing; it is dropped rather than shown as a category of its own.
		string kept = (cat == "None") ? "" : cat;
		rows[count(rows)] = new smsBotMonster(id, shown, cmd, kept);
	}
	return rows;
}

// id -> category, for the catalogue. An entry nothing can be made of is dropped
// rather than carried as id 0, which would collide with the next one.
string [int] smsBotList(string bot) {
	string [int] found;
	foreach i, row in smsBotRows(bot) {
		if (row.id <= 0) continue;
		found[row.id] = row.category;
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

// Every monster this project knows about, with everything its pages show about it.
//
// The summoning gate is copyable OR wishable, because those are not the same set. A fax
// and the bank both need a copyable monster; a wish does not. Twenty-four
// monsters carry mafia's explicit WISH attribute while being NOCOPY -- the Deck
// of Every Card's lot, Vicious Easel, Beer Batter and the rest -- and gating on
// copyable alone left every one of them off a page about summoning, which is
// the one place somebody would look for them.
//
// The ~900 that are neither get no row there: no route reaches them, and a
// row that says no three times explains nothing.
//
//
// `everyMonster` is the whole difference between them. Summon my Summoner asks about summoning,
// so a monster no route reaches has nothing to say and gets no row. Meowster Thief asks what a
// Cat Burglar could take, and a heist works on whatever you last fought -- so the 206 monsters
// you can only walk into belong on it, and so, uncomfortably, do the 14 ultra-rares.
//
// A parameter rather than two functions, because everything after the gate is identical and a
// second copy of nine hundred lines is how the two pages would come to disagree about what a
// monster drops.
smsMon [int] smsCatalogue(boolean everyMonster) {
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

	// Slugs of the categories the bots actually use, worked out as they turn up and kept. There
	// are twelve distinct ones across both lists, so this is twelve matchers rather than one per
	// row that a bot carries -- the same reason codeBySlug exists below.
	string [string] slugOfCat;

	// Once for the whole catalogue, not once per row: these are the only two things here that
	// can reach the network, and each does so at most once a week.
	smsMulti [int, int] multi = smsMultidrops();
	smsZone [string] tree = smsZones();

	// Also once: 8,561 rows parsed from a local file, against the 2,397-line monsters.txt pass
	// above. Per row it would be 1,461 parses of the same file.
	smsItemPrice [int] feed = smsItemPrices();

	// Zone codes by slug, built once. smsSlug builds a matcher per call -- which is why this
	// file's own comment on it says it is called a few dozen times and never per row -- and the
	// fold below would otherwise slug all 148 codes again for every row that a bot carries.
	string [string] codeBySlug;
	foreach code, z in tree {
		codeBySlug[smsSlug(code)] = code;
	}

	foreach mon in $monsters[] {
		if (!everyMonster && !mon.copyable && !mon.wishable) continue;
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
		// The attribute string as KoLmafia stores it, matched on a padded word rather than on a
		// bare substring: nothing else in it contains ULTRARARE today, and a flag read by
		// substring is a flag that goes wrong the first time an attribute is added that does.
		row.ultraRare = (" " + mon.attributes + " ").contains_text(" ULTRARARE ");
		row.copyable = mon.copyable;
		row.canSword = smsCanSword(mon);
		// mafia's answer is "not flagged NOWISH", which is how the game states it
		// too: the wiki keeps a list of the exceptions, not a list of the allowed.
		row.wishable = mon.wishable;
		row.instakill = mon.instakillable;
		row.atk = mon.base_attack;
		row.def = mon.base_defense;
		row.hp = mon.base_hp;
		// base_initiative is KoLmafia's getInitiative(), which is the Monster Level adjusted
		// figure despite the name -- the same convention as the three numbers above it, so the
		// whole grid says what you would face now rather than what the data file holds. The
		// Manuel's own entry shows the flat value, so the two can differ at high ML.
		row.init = mon.base_initiative;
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
		// Collected rather than written straight onto the row, because the bot lists below
		// can add a code of their own and the two have to be expanded together -- a place
		// reached both ways must still be one group.
		boolean [string] codes;
		if (groups contains mon) {
			foreach g in groups[mon] {
				codes[g] = true;
			}
		}

		foreach i, d in item_drops_array(mon) {
			// Both, on every drop. The tick that chooses between them re-works the columns in
			// the browser from what the page already sent -- the same reason +item does -- so
			// the alternative price has to be here rather than a draw away.
			smsPrice p = smsPriceIrrat(d.drop, feed);
			smsPrice pm = smsPriceMafia(d.drop);
			int dropId = d.drop.to_int();
			boolean known = feed contains dropId;
			// 1 unless KoLmafia's data says several, which only an `m` drop ever does. A
			// multidrop the cache has never heard of -- one added to the game since the last
			// fetch -- stays at 1 and keeps the marker that says it gives more than that.
			float each = 1.0;
			string spec = "";
			if (d.type == "m" && multi contains mon.id
				&& multi[mon.id] contains d.drop.to_int()) {
				smsMulti several = multi[mon.id, d.drop.to_int()];
				each = several.mean;
				spec = several.spec;
			}
			row.drops[count(row.drops)] =
				new smsDrop(d.drop, d.rate, d.type, p.price, p.from, pm.price, pm.from,
					known ? feed[dropId].sold : 0, known ? feed[dropId].lastSold : 0, known,
					each, spec);
		}

		foreach i, b in bots {
			if (!(botCats contains i)) continue;
			if (!(botCats[i] contains mon.id)) continue;
			row.canFax = true;
			row.bots[count(row.bots)] = b.id;
			string cat = botCats[i, mon.id];
			if (cat != "") row.botCats[count(row.botCats)] = cat;
		}

		// A bot's category that IS one of KoLmafia's zone codes names a place, and for a
		// monster KoLmafia has no location for that is the only thing that does: the three
		// Crimbo 2017 monsters reach Christmas 2017 this way and no other. Matched on the
		// slug rather than listed by hand, so there is no alias table to go stale --
		// Crimbo23, Crimbo22, Crimbo17 and FantasyRealm match today, and a category that
		// names nothing in the tree simply does not match.
		foreach i, cat in row.botCats {
			if (!(slugOfCat contains cat)) slugOfCat[cat] = smsSlug(cat);
			string want = slugOfCat[cat];
			if (codeBySlug contains want) codes[codeBySlug[want]] = true;
		}

		boolean [string] places;
		foreach code in codes {
			smsZonePlaces(tree, code, places);
			// Retired content, from the top of the chain rather than from the name of any
			// one zone: Christmas 2017 and Past Events are different zones with the same
			// root, and it is the root that says they are gone from the game.
			if (smsZoneRoot(tree, code) == "Removed") row.retired = true;
		}
		foreach place in places {
			row.groups[count(row.groups)] = place;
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

// The summoning page's own catalogue, which is what this used to be and still is: every monster
// some route reaches. Spelt as a delegate rather than left as the default of a single function
// because ASH has no default arguments, and a caller that has to pass `false` to mean "the
// ordinary thing" is a caller that will one day pass `true` by accident.
smsMon [int] smsCatalogue() {
	return smsCatalogue(false);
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

// Which of the bank's own states a page is in, by the bank's own words.
//
// The bank writes an extract list only to a mimic with 100 familiar experience
// to spend and eggs left for the day. Short of either, it writes a sentence and
// no list -- and short of BOTH an egg and the experience it writes no form at
// all, so the page carries no whichchoice and smsIsBankPage says, truthfully
// but uselessly, that this is not the bank's page. It is; the bank just had
// nothing to show. Telling the reader that was the wrong page sends them
// looking for a broken script instead of at their familiar.
//
// Its words are the only thing that knows which state it is in. KoLmafia's
// _mimicEggsObtained is a cache of the same fact and would do for a guess up
// front, but the page is the fact, so the page is what is asked.
//
// "tired" is tested before the whichchoice guard because holding an egg puts
// the donate form -- and so a whichchoice -- back onto a page with no extract
// list on it: that page passes the guard and parses to an empty bank, which
// wants the same explanation rather than a different one.
string smsBankState(string page) {
	if (page.contains_text("too tired to produce")) return "tired";
	if (page.contains_text("before I can help you")) return "needs";
	if (smsIsBankPage(page)) return "bank";
	return "other";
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

// --- A section of a page ------------------------------------------------------

// KoL's blue-barred section, as a <details> so it folds. Every page here
// divides itself with these.
//
// THE GAME'S OWN BAR, not a heading of our own: the bar with the section's name
// on it in white is how KoL separates one part of a page from the next, and a
// page of ours that invents its own heading instead is a page that does not
// look like the game it is part of.
//
// HERE RATHER THAN ON A PAGE because there is more than one page now. This is a
// four-tag shape and a class name that the stylesheet has to agree with; a
// second copy of it is a second thing to keep in step with sms.css, and the
// copy that drifts is the one nobody is looking at.
//
// A <details> and its <summary>, not the game's two-row table: the bar then
// folds the section away by itself, with no script, and still does with
// scripting off.
//
// `heading` makes the bar the page's own <h1>. A summary may hold one heading
// element, and the box whose name IS the page's name should not carry that name
// twice, once as a heading above the bar and once on it. So the first box on a
// page asks for it and the rest do not.
void smsBoxStart(buffer out, string id, string title, boolean open, boolean heading) {
	out.append("<details id='" + id + "' class='sms-box'" + (open ? " open" : "") + ">\n");
	out.append("<summary class='sms-box-bar'>"
		+ (heading ? "<h1>" + title + "</h1>" : title) + "</summary>\n");
	out.append("<div class='sms-box-body'>\n");
}

void smsBoxEnd(buffer out) {
	out.append("</div>\n</details>\n");
}

// Whether a section opens or shuts, from the preference the browser writes as
// you fold it. "" is never-set, which is the page's own default rather than
// shut -- a section added later arrives open rather than silently hidden.
boolean smsBoxOpen(string pref, boolean byDefault) {
	string was = get_property(pref);
	if (was == "") return byDefault;
	return was == "true";
}
