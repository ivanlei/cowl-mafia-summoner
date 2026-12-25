// Checks the two things this script reads that it did not write: a fax bot's monster list, in
// both of the shapes the bots write, and the Mimic DNA Bank's choice page.
//
// Everything it reads is hand-written, in testdata/ -- no saved page or real bot list is in this
// repository. tools/dev-install.sh puts those fixtures in KoLmafia's data folder under the names
// read below. Run it from KoLmafia's CLI:
//
//     call scripts/sms_data.test.ash

import "relay/sms_data.ash";

int sms_failures = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		sms_failures = sms_failures + 1;
	}
}

void main() {
	// --- text ---------------------------------------------------------------------------------

	// The two reasons one entity_decode is not enough. &apos; is not in KoLmafia's table at all,
	// so a single pass leaves it written out on the page; and a doubly-escaped file needs two.
	check(smsPlain("Camel&amp;apos;s Toe") == "Camel's Toe",
		"a doubly-escaped apostrophe decodes, got " + smsPlain("Camel&amp;apos;s Toe"));
	check(smsPlain("beanbat") == "beanbat", "a name that was never escaped is left alone");
	check(smsPlain("a &amp;lt;!-- c --&amp;gt; b").contains_text("<!--"),
		"a doubly-escaped comment becomes a findable one");
	// The row's JSON goes in an HTML attribute, and a monster name can hold any of these.
	check(smsAttr("a & b < c > \"d\" 'e'") == "a &amp; b &lt; c &gt; &quot;d&quot; &#39;e&#39;",
		"all five characters an attribute cannot hold are escaped, got " + smsAttr("a & b < c > \"d\" 'e'"));
	check(smsAttr("a &amp; b") == "a &amp;amp; b",
		"the ampersand is escaped first, so an entity already in the text is not left half-escaped");

	// Both of these go into the page's markup, where getting them wrong is not a wrong number
	// but a table that does not appear at all: the row's JSON is parsed in the browser, and one
	// unescaped quote in one item name ends it.
	check(smsJson("a \"quoted\" name") == "a \\\"quoted\\\" name",
		"a double quote is escaped for JSON, got " + smsJson("a \"quoted\" name"));
	check(smsJson("two\nlines") == "two\\nlines", "a newline is escaped rather than left raw");
	check(smsJson("beanbat") == "beanbat", "ordinary text is untouched");

	// NOT A STYLE POINT, and no longer hypothetical. Both JSON blocks are written
	// inside a <script> element, where a literal "</" ends the element early and
	// takes the rest of the page's data with it -- and easyfax writes a real HTML
	// comment into every one of its 467 names, so the Fax page carries "<!--" in
	// hundreds of the commands it embeds. Escaping every "<" by its number is still
	// valid JSON, and JSON.parse hands the bot back exactly the bytes it needs.
	check(smsJson("Adventurer echo<!-- monsterid: 1595 -->")
			== "Adventurer echo\\u003c!-- monsterid: 1595 -->",
		"a tag opener is escaped by number, got " + smsJson("a<b"));
	check(!smsJson("</script>").contains_text("</"),
		"so nothing embedded can end the script element early");

	check(smsSlug("The Haunted Billiards Room") == "the-haunted-billiards-room",
		"a zone name slugs, got " + smsSlug("The Haunted Billiards Room"));
	check(smsSlug("LT&T Office") == "lt-t-office", "punctuation collapses, got " + smsSlug("LT&T Office"));
	check(smsSlug("  trailing  ") == "trailing", "no leading or trailing dash, got '" + smsSlug("  trailing  ") + "'");
	check(smsSlug("!!!") == "none", "a name with nothing to slug says none, got " + smsSlug("!!!"));

	// The letters are KoLmafia's, from MonsterDrop.DropFlag. An ordinary drop has no letter and
	// gets no word, which is why most rows say nothing in that column.
	check(smsDropWords("") == "", "an ordinary drop needs no words");
	check(smsDropWords("p") == "pickpocket only", "p is pickpocket only");
	check(smsDropWords("f") == "fixed rate, no +item",
		"f is a rate +item does not move, which is not the same as a drop that always happens");
	check(smsDropWords("0") == "rate unknown", "0 is an unknown rate");
	check(smsDropWords("z") == "", "a letter we do not know says nothing rather than guessing");

	// --- what the Sword of S Words can mark -----------------------------------------------------

	// Both halves of the rule get a case, and the two "no" cases fail it for different reasons --
	// otherwise a later edit could drop the boss test and nothing here would notice, since no
	// copyable monster is currently flagged a boss.
	check(smsCanSword($monster[modern zmobie]),
		"a copyable monster that is not a boss can be marked");
	check(!smsCanSword($monster[Naughty Sorceress]), "a boss cannot be marked");
	// The case that makes the column worth a column: Vicious Easel has a row here, because a wish
	// can name it, and the sword still cannot take its drops.
	check(!smsCanSword($monster[Vicious Easel]),
		"an uncopyable monster cannot be marked even though the page lists it");

	// --- how many a multidrop gives -------------------------------------------------------------

	// The count is not in anything a script can ask KoLmafia -- item_drops_array answers with
	// {item, rate, type} and nothing else -- so it is parsed out of KoLmafia's own monster data.
	// Which makes this parser the only thing standing between "3 time residue" and a row worth a
	// third of the truth.
	check(smsMultiFromSpec("3").mean == 3.0, "a plain count is itself");
	check(smsMultiFromSpec("3").spec == "3", "and keeps the spec, so the panel can show it");
	check(smsMultiFromSpec("8-12").mean == 10.0, "a range is its midpoint, got "
		+ smsMultiFromSpec("8-12").mean);
	// The low end would understate every one of the 36 ranges in the data, and 1-2 is the
	// commonest shape of all.
	check(smsMultiFromSpec("1-2").mean == 1.5, "a range of two averages to a half, got "
		+ smsMultiFromSpec("1-2").mean);

	smsMulti [int, int] multi =
		smsParseMonsterData(file_to_buffer("sms_monsters_sample.txt").to_string());
	int residue = $item[time residue].to_int();
	int fudgecule = $item[fudgecule].to_int();
	check(count(multi) == 2, "two of the fixture's five monsters have a countable multidrop, got "
		+ count(multi));
	check(multi contains 1964 && multi[1964] contains residue, "the count is filed by both ids");
	if (multi contains 1964 && multi[1964] contains residue) {
		check(multi[1964, residue].mean == 3.0, "three a kill, got " + multi[1964, residue].mean);
		check(multi[1964, residue].spec == "3", "written as the data writes it");
	}
	if (multi contains 1144 && multi[1144] contains fudgecule) {
		check(multi[1144, fudgecule].spec == "18-20", "a range survives as a range, got "
			+ multi[1144, fudgecule].spec);
		check(multi[1144, fudgecule].mean == 19.0, "and averages to 19, got "
			+ multi[1144, fudgecule].mean);
	}
	// Three kinds of line that must produce nothing, each for its own reason. The conditional and
	// the no-pickpocket drops in the fixture are there so a parser that took every drop rather
	// than every `m` drop would fail here rather than quietly count a 1.
	check(!(multi contains 1434),
		"a monster whose drops are none of them multidrops gets no entry");
	check(!(multi contains 0),
		"a monster with no id of its own is skipped, since nothing could look it up");
	check(!(multi contains 2000),
		"a drop whose item does not resolve is skipped rather than filed under item 0");

	// Nothing in, nothing out, and no error: these are the shapes the page sees when the fetch
	// fails or the cache has never been written, and both have to come back as an empty map
	// rather than as a broken one. Every count then falls back to 1 and keeps its marker, which
	// is what the page did before any of this existed.
	check(count(smsParseMonsterData("")) == 0, "no monster data parses to no counts");
	check(count(smsParseMultidropFile("")) == 0, "and an absent cache to the same");

	// What the cache is written as and read back from. Numbers and one count: no monster's name
	// and no item's name is in it, so nothing in it can go stale except the figures themselves.
	string cached = smsMultidropFileText(multi, 1234567890123);
	check(cached.starts_with("#"), "the cache opens with comment lines, which the reader skips");
	check(smsMultidropFetched(cached) == 1234567890123,
		"it records WHEN it was fetched, which is the only way ASH can tell how old it is");
	check(smsMultidropFetched("# no such line\n1964\t1\t3\n") == 0,
		"a cache that does not say is read as the beginning of time, so it refreshes");
	smsMulti [int, int] back = smsParseMultidropFile(cached);
	check(count(back) == count(multi), "everything written comes back, got " + count(back));
	if (back contains 1144 && back[1144] contains fudgecule) {
		check(back[1144, fudgecule].mean == 19.0, "including the range's midpoint, got "
			+ back[1144, fudgecule].mean);
		check(back[1144, fudgecule].spec == "18-20", "and the range itself");
	}

	// --- what a zone is called, and what it sits inside ---------------------------------------

	// The page used to label the Time-Twitching Tower "Twitch", because the zone's own name is
	// the one thing ASH will not tell a script about a location. So the tree is parsed out of
	// KoLmafia's zone list, and this is the parser and the rule that decides which of a zone's
	// ancestors is worth offering as a filter.
	smsZone [string] tree =
		smsParseZoneList(file_to_buffer("sms_zonelist_sample.txt").to_string());
	check(count(tree) == 7, "seven zones, and neither the version line nor a comment among them, got "
		+ count(tree));
	check(tree contains "Twitch" && tree["Twitch"].desc == "Time-Twitching Tower",
		"a zone's own description is what a person calls it, which is the whole point");
	check(tree contains "Speakeasy" && tree["Speakeasy"].gate == "deed to Oliver's Place",
		"the optional fourth column is read when it is there");
	check(tree contains "Twitch" && tree["Twitch"].gate == "",
		"and is empty, not missing, when it is not");

	// zonelist spells a root as a zone parented to itself, and a code the tree has never heard
	// of has nothing above it either -- which is what a stale cache meeting a new zone looks
	// like, so it must not send the climb looking for a parent that is not there.
	check(smsZoneIsRoot(tree, "Town"), "a zone parented to itself is a root");
	check(!smsZoneIsRoot(tree, "Manor2"), "a zone with something above it is not");
	check(smsZoneIsRoot(tree, "NoSuchZone"), "and nor is a code the tree does not have, so the climb stops");
	check(smsZoneRoot(tree, "Crimbo17") == "Removed",
		"the top of the chain is what says a zone is retired, got " + smsZoneRoot(tree, "Crimbo17"));
	check(smsZoneRoot(tree, "Manor2") == "Town", "a live zone roots somewhere else, got "
		+ smsZoneRoot(tree, "Manor2"));

	// THE RULE: a zone's own name, plus every name above it that is not a root's.
	//
	// Climbing all the way is what makes a filter useless -- everything in town rolls up to
	// Seaside Town, which is 265 of the 1,449 copyable monsters and tells a reader nothing.
	boolean [string] twitch;
	smsZonePlaces(tree, "Twitch", twitch);
	check(twitch contains "Time-Twitching Tower", "a Twitch location is in the Tower");
	check(!(twitch contains "Seaside Town"),
		"and NOT in Seaside Town, which is the root and would swallow a quarter of the page");
	check(count(twitch) == 1, "so it is in exactly one place, got " + count(twitch));

	// And stopping at the zone's own name is what loses Spookyraven, whose floors are separate
	// codes under a Manor that has no locations of its own: without the climb there is no
	// Spookyraven Manor group at all.
	boolean [string] manor;
	smsZonePlaces(tree, "Manor2", manor);
	check(manor contains "Spookyraven (Second Floor)", "a floor is itself");
	check(manor contains "Spookyraven Manor",
		"and is in the Manor, which has no locations of its own and so exists only by the climb");
	check(!(manor contains "Seaside Town"), "the root is still left out three levels up");

	// A root is kept when it is the zone's OWN name. The 22 monsters whose zone really is Town
	// do live in town proper, and dropping that would lose them their only group.
	boolean [string] town;
	smsZonePlaces(tree, "Town", town);
	check(town contains "Seaside Town", "a root kept as a zone's own name is right");

	// A code with no tree behind it stands in for itself: that is a failed fetch with no cache,
	// and it is exactly what the page showed before any of this existed, so it is the right
	// thing to fall back to rather than a row with no place at all.
	boolean [string] unknown;
	smsZonePlaces(tree, "SomeNewZone", unknown);
	check(unknown contains "SomeNewZone", "an unknown code is its own place, so nothing is lost");

	// What the page remembers, on its way back out of a preference and on its way in from a
	// request. The two halves have to agree about the separator or a saved filter comes back as
	// one token nobody has ever heard of.
	boolean [string] picked = smsPickedTicks("rt-fax zg-the-sea fl-retired");
	check(count(picked) == 3 && (picked contains "rt-fax") && (picked contains "zg-the-sea"),
		"three saved ticks parse to three, got " + count(picked));
	check(count(smsPickedTicks("")) == 0, "nothing saved is no ticks, not one empty one");
	check(count(smsPickedTicks("  rt-fax   rt-wish ")) == 2,
		"and a run of spaces is still just a separator, got "
		+ count(smsPickedTicks("  rt-fax   rt-wish ")));
	check(smsTicked(picked, "rt-fax") == " checked" && smsTicked(picked, "rt-wish") == "",
		"a tick that was saved draws itself ticked and one that was not does not");

	// On the way in, where it is a request rather than our own file. A preference is one line in
	// a settings file, so anything that could end that line early is refused outright rather
	// than trimmed -- a half-saved filter is worse than an unsaved one.
	check(smsCleanTicks("rt-fax zg-the-sea") == "rt-fax zg-the-sea", "tokens pass through");
	check(smsCleanTicks("rt-fax\nsomething=else") == "",
		"a newline takes the whole thing with it, got " + smsCleanTicks("rt-fax\nsomething=else"));
	check(smsCleanTicks("rt-fax<script>") == "", "and so does anything outside the alphabet");
	check(smsCleanTicks("") == "", "nothing in, nothing out");
	check(smsClamp("250", -100, 10000) == 250 && smsClamp("99999", -100, 10000) == 10000
		&& smsClamp("-500", -100, 10000) == -100 && smsClamp("nonsense", 0, 9999) == 0,
		"a number is held to the range its own input offers");

	// The sub-headings the filter box groups the places under: a place name -> the name at the
	// top of its chain, which is the one division already in the data and the thing
	// smsZonePlaces leaves out of the names on purpose.
	string [string] roots = smsPlaceRoots(tree);
	check(roots["Christmas 2017"] == "Removed Areas",
		"a retired zone is headed by the root that says so, got " + roots["Christmas 2017"]);
	check(roots["Spookyraven (Second Floor)"] == "Seaside Town"
		&& roots["Spookyraven Manor"] == "Seaside Town",
		"a floor and the manor above it land under the same heading, three levels up");
	check(roots["Seaside Town"] == "Seaside Town",
		"a root heads itself, which is what puts town proper in with the rest of town");
	check(count(roots) == count(tree),
		"every zone in the tree has a heading, got " + count(roots) + " of " + count(tree));

	// Nothing in, nothing out, and no error -- the shapes the page sees when the fetch fails or
	// the cache was never written.
	check(count(smsParseZoneList("")) == 0, "no zone list parses to no zones");
	check(count(smsParseZoneList("2\n# just a comment\n")) == 0,
		"and a file of nothing but a version and a comment to the same");

	// The cache, which is the same four columns and is read back by the same parser.
	string zcached = smsZoneFileText(tree, 1234567890123);
	check(zcached.starts_with("#"), "the cache opens with comment lines, which the reader skips");
	check(smsZoneFetched(zcached) == 1234567890123,
		"it records WHEN it was fetched, the only way ASH can tell how old it is");
	check(smsZoneFetched("# no such line\nTwitch\tTown\tTime-Twitching Tower\t\n") == 0,
		"a cache that does not say is read as the beginning of time, so it refreshes");
	smsZone [string] zback = smsParseZoneFile(zcached);
	check(count(zback) == count(tree), "everything written comes back, got " + count(zback));
	check(zback contains "Speakeasy" && zback["Speakeasy"].gate == "deed to Oliver's Place",
		"including a gate, which is the column most easily lost to a round trip");
	check(zback contains "Twitch" && zback["Twitch"].parent == "Town",
		"and the parent, without which the climb has nothing to climb");

	// The fold the page does on a bot's category: a category that IS one of KoLmafia's zone
	// codes names a place, and for a monster KoLmafia has no location for it is the only thing
	// that does. Matched on the slug, so there is no alias table to go stale.
	check(smsSlug("Crimbo17") == "crimbo17", "a category slugs to its code's slug, got "
		+ smsSlug("Crimbo17"));
	check(smsSlug("Crimbo17") == smsSlug("crimbo17"),
		"which is how the two are matched without naming either by hand");
	check(smsSlug("Twitch Tower") != smsSlug("Twitch"),
		"a category that merely resembles a code does not match, and must not");

	// --- which bots there are -------------------------------------------------------------------

	// data/faxbots.txt is two columns: the bot's key, then the URL its list is fetched from. Read
	// the other way round, the second column became the bot's NAME, and the page told a reader
	// their fax would come from "https://svn.code.sf.net/p/easyfax/code/Easyfax.xml".
	smsBot [int] bots = smsParseBots(file_to_buffer("sms_faxbots.txt").to_string());
	check(count(bots) == 2, "the version line and the comments are skipped, got " + count(bots));
	if (count(bots) == 2) {
		check(bots[0].id == "sms_easyfax", "the FIRST column is the bot, got '" + bots[0].id + "'");
		check(bots[0].url.starts_with("https://"), "the second is its URL, got '" + bots[0].url + "'");
		check(!bots[0].id.contains_text("://"), "a bot is never named by its URL");
		check(bots[1].id == "sms_onlyfax", "and the second bot is read too");
	}

	// --- a bot that hides the id in a comment, and escapes its file twice ----------------------

	string [int] easy = smsBotList("sms_easyfax");
	// Four monsterdata blocks, one of them a name that is not a monster. An entry nothing can be
	// made of is dropped rather than carried as id 0, which would collide with the next one.
	check(count(easy) == 3, "3 of the 4 entries resolve, got " + count(easy));
	check(easy contains 1595, "the id hidden in the comment is read (Adventurer echo, 1595)");
	check(easy contains 48, "a plain name resolves (beanbat, 48)");
	check(easy contains 541, "a name whose apostrophe was escaped twice resolves (541)");
	check(!(easy contains 0), "the unresolvable entry is dropped, not filed under 0");
	if (easy contains 48) {
		// This bot files its whole list under the literal word "None", which is not a category of
		// anything. It is dropped here so the page does not offer it as a filter.
		check(easy[48] == "", "the literal category None is dropped, got '" + easy[48] + "'");
	}

	// --- a bot that writes the id in the command, and has real categories ---------------------

	string [int] other = smsBotList("sms_onlyfax");
	check(count(other) == 5, "all 5 rows resolve to an id, got " + count(other));
	check(other contains 1650, "a bracketed id is read (ambulatory robo-minecart, 1650)");
	check(other contains 1582, "a bracketed id wins over a name holding an entity AND an & (1582)");
	if (other contains 1650) {
		check(other[1650] == "Unwishable", "the bot's own category is kept, got '" + other[1650] + "'");
	}
	if (other contains 1526) {
		// The category is escaped like everything else in the file; undecoded it would read
		// "LT&amp;T Office" on the page and in the find box.
		check(other[1526] == "LT&T Office", "a category's entity is decoded, got '" + other[1526] + "'");
	}

	// --- the two fields that are not the same string ------------------------------------------

	// In a real list, <name> and <actual_name> differ in exactly the rows for "somebody else's
	// butt": the bot files that fight under whose butt it was, so <name> and the command carry a
	// PLAYER'S HANDLE and <actual_name> carries the game's own name. The id is bracketed in the
	// command and resolves either way, which is why reading the wrong field was invisible for as
	// long as nothing showed a name.
	//
	// So the two halves are pinned apart: what is drawn must be the game's name, and what is sent
	// must be the bot's string, handle and all, because the bot answers to nothing else.
	smsBotMonster [int] rows = smsBotRows("sms_onlyfax");
	check(count(rows) == 5, "every row is returned, resolved or not, got " + count(rows));

	boolean foundIt = false;
	foreach i, row in rows {
		if (row.id != 1049) continue;
		foundIt = true;
		check(row.shown == "somebody else's butt",
			"the name shown is the game's, got '" + row.shown + "'");
		check(!row.shown.contains_text("Examplename"),
			"and carries no handle, since that is somebody else's business");
		check(row.command.contains_text("Examplename"),
			"while the command keeps it, got '" + row.command + "'");
		check(row.command.starts_with("[1049]"), "with the id the bot wrote in front of it");
	}
	check(foundIt, "the row whose two names differ resolves to 1049 at all");

	// The other direction: a row nothing can be made of is still returned here, with id 0, and it
	// is smsBotList that drops it. The Fax page shows such a row with the string to ask by hand,
	// which it could not do if the parser had thrown it away.
	smsBotMonster [int] easyRows = smsBotRows("sms_easyfax");
	check(count(easyRows) == 4, "all four entries come back, got " + count(easyRows));
	int unresolved = 0;
	foreach i, row in easyRows {
		if (row.id == 0) unresolved = unresolved + 1;
	}
	check(unresolved == 1, "the one that resolves to nothing is kept as id 0, got " + unresolved);

	// --- the DNA Bank's page ------------------------------------------------------------------

	string page = file_to_buffer("sms_bank_page.html").to_string();
	check(page.length() > 500, "the bank fixture loaded");

	// The guard the Refresh puts in front of the parser. It has to accept the page as the GAME
	// spells it, which is quoted; the first version accepted only the unquoted spelling this
	// fixture used to be written in, so it refused every real page and this test said nothing.
	check(smsIsBankPage(page), "the fixture is recognised as the bank's page");
	check(smsIsBankPage("<input type=\"hidden\" name=\"whichchoice\" value=\"1517\" />"),
		"quoted, as the game writes it");
	check(smsIsBankPage("<input type=hidden name=whichchoice value=1517>"),
		"and unquoted, in case it ever is");
	check(!smsIsBankPage("<html>You can't get there from here.</html>"),
		"some other page is refused");
	check(!smsIsBankPage("<input name=\"whichchoice\" value=\"1518\">"),
		"another choice entirely is refused");

	// The guard alone is not enough to answer the reader, because the bank has two states in
	// which it writes no extract list, and in one of them no form either -- so the page carries
	// no whichchoice and the guard refuses the bank's own page. Saying "that was not the bank"
	// to somebody whose mimic is simply short of experience sends them hunting a broken script.
	check(smsBankState(page) == "bank", "a page with a list on it is the bank with a list");
	check(smsBankState("<html>Looks like your mimic is too tired to produce any more eggs"
		+ " today.</html>") == "tired", "all eleven eggs laid is told apart by its own words");
	check(smsBankState("<html>You'll need to have your mimic lay an egg or gain some experience"
		+ " (100 xp+) before I can help you.</html>") == "needs",
		"and so is a mimic short of the experience");
	// Holding an egg puts the donate form back on a page with no extract list, so this one HAS a
	// whichchoice on it. The state has to beat the guard, or the reader is told the list is
	// empty -- true, and no use at all -- instead of why.
	check(smsBankState("<html>Looks like your mimic is too tired to produce any more eggs today."
		+ "<form><input name=\"whichchoice\" value=\"1517\"><input name=\"option\""
		+ " value=\"1\"></form></html>") == "tired",
		"the tired page is still tired with a donate form on it");
	check(smsBankState("<html>You can't get there from here.</html>") == "other",
		"and some other page is neither");

	int [int] bank = smsParseBank(page);
	// The page writes two <select name="mid"> lists of monsters: option 2 extracts from the bank,
	// option 1 donates from your own egg. Only the first is the bank's contents; the second is
	// your own state and is never read, cached or shown. Getting them the wrong way round reads
	// four monsters as the whole bank.
	check(count(bank) == 4, "the 4 monsters of the extract list, got " + count(bank));
	check(!(bank contains 2048), "a monster only in the donate list is ignored (2048)");
	check(!(bank contains 161), "and the other one (161)");
	if (bank contains 48) {
		check(bank[48] == 0, "an unlocked monster needs 0 more samples, got " + bank[48]);
	}
	if (bank contains 1650) {
		check(bank[1650] == 87, "a locked monster's 87 samples are read, got " + bank[1650]);
	}
	if (bank contains 1526) {
		// "1 sample required", singular -- the plural s is optional in the pattern for this one
		// row, which is the kind of thing a fixture built only from plurals never catches.
		check(bank[1526] == 1, "the singular '1 sample required' is read, got " + bank[1526]);
	}

	// --- what a drop is worth -----------------------------------------------------------------

	// The exact strings tests/sms.test.js parses back. The two files are the two halves of one
	// format: ASH writes it into the row's attribute, the browser reads it out, and nothing in
	// between would notice them drifting apart. Pinned on both sides with the same literals.
	// The arguments are (item, rate, flag, price, priceFrom, priceMafia, priceMafiaFrom, ...),
	// so each of these carries BOTH sources' prices, as a real row does.
	smsDrop [int] packMe;
	packMe[0] = new smsDrop($item[seal-clubbing club], 25.0, "", 100, "irrat", 100, "mall");
	check(smsDropPack(packMe) == ":25.00:100",
		"an ordinary drop packs as flag, rate, price, got " + smsDropPack(packMe));
	packMe[0] = new smsDrop($item[seal-clubbing club], 0.33, "f", 7180727, "irrat", 7180727, "mall");
	packMe[1] = new smsDrop($item[seal-clubbing club], 100.0, "c", 1001, "irrat", 1001, "mall");
	check(smsDropPack(packMe) == "f:0.33:7180727|c:100.00:1001",
		"two drops pack pipe separated, got " + smsDropPack(packMe));

	// KoLmafia's price as a fourth field, and ONLY when the two sources disagree about the drop.
	// 36% of prices are identical and every one of them is when Irrat's file is not installed,
	// so writing the figure twice would be ~27KB of attribute repeating itself. The script reads
	// an absent fourth field as "the same as the third" -- read as 0 instead, ticking the box
	// would zero a third of the page.
	packMe.clear();
	packMe[0] = new smsDrop($item[seal-clubbing club], 25.0, "", 100, "irrat", 90, "mall");
	check(smsDropPack(packMe) == ":25.00:100:90",
		"a drop the two sources price differently packs both, got " + smsDropPack(packMe));
	// A parked price at full width. KoLmafia's feed carries 36 items above a hundred billion
	// Meat and its ceiling is 999,999,999,999, so the figure has to pack whole rather than
	// overflow or round -- none of those items is a monster drop today, but the widest real
	// disagreement on the page is already 44,444,444 against Irrat's 20,000,000.
	packMe[0] = new smsDrop($item[seal-clubbing club], 0.33, "f", 110000000, "irrat",
		999999999949, "mall");
	check(smsDropPack(packMe) == "f:0.33:110000000:999999999949",
		"and a parked mall price packs whole, got " + smsDropPack(packMe));
	// Two decimals, and exactly two: a 0.33% drop rounded to 0.3% is a tenth off on the richest
	// rows on the page, and no drop in KoLmafia's data has a third decimal to lose.
	check(smsDropPack(packMe).contains_text("0.33"), "a rate keeps both of its decimals");

	// A fourth field, and only where there is something to say: 3,782 of the 3,861 drops on the
	// page give one of the item, and ":1.0" on every one of them is 15KB of attribute saying
	// nothing. A drop built without the field at all leaves it at ASH's 0.0 and must pack the
	// same as a 1 -- the first version wrote ":0.0" on every ordinary drop in the catalogue.
	smsDrop [int] countMe;
	countMe[0] = new smsDrop($item[time residue], 100.0, "m", 3300, "irrat", 3300, "mall",
		0, 0, true, 3.0, "3");
	// ":0" at the end because these carry inFeed = true: Irrat's file lists the item and nothing
	// moved, which is a figure and not a gap. See the sales cases below.
	check(smsDropPack(countMe) == "m:100.00:3300::3.0:0",
		"a multidrop packs its count too, got " + smsDropPack(countMe));
	countMe[0] = new smsDrop($item[time residue], 100.0, "m", 3300, "irrat", 3300, "mall",
		0, 0, true, 1.5, "1-2");
	check(smsDropPack(countMe) == "m:100.00:3300::1.5:0",
		"a range packs its midpoint, not its spec, got " + smsDropPack(countMe));
	countMe[0] = new smsDrop($item[seal-clubbing club], 25.0, "", 100, "irrat", 100, "mall",
		0, 0, true, 1.0, "");
	// Two held places, not none: the count itself still writes nothing, but the sales figure
	// after it needs both the price slot and the count slot to be there to be read as the sixth
	// field. ":25.00:100:0" would hand the reader 0 as KoLmafia's price for the drop.
	check(smsDropPack(countMe) == ":25.00:100:::0",
		"a count of one writes nothing but still holds its place, got " + smsDropPack(countMe));
	// The place-holding empty field is the whole reason the count sits last. With a count after
	// it the colon has to be there or the count is read as KoLmafia's price; with nothing after
	// it there is no place to hold, which is why the three cases above pack three different
	// shapes from the same two prices.
	countMe[0] = new smsDrop($item[time residue], 100.0, "m", 3300, "irrat", 2900, "mall",
		0, 0, true, 3.0, "3");
	check(smsDropPack(countMe) == "m:100.00:3300:2900:3.0:0",
		"both prices and a count, got " + smsDropPack(countMe));

	// --- the week's sales, and the difference between 0 and nothing --------------------------
	//
	// The sixth field feeds the sales-volume highlight, which asks of every row on every
	// keystroke whether the Meat it claims is in drops that actually move. The one distinction
	// it cannot lose is this one: Irrat's file listing an item and recording no sales is a
	// finding, and Irrat's file never having heard of the item is not. Both would read as 0
	// through to_int(), so the absent case has to pack as an absence.
	smsDrop [int] soldMe;
	soldMe[0] = new smsDrop($item[seal-clubbing club], 25.0, "", 100, "irrat", 100, "mall",
		0, 0, false, 1.0, "");
	check(smsDropPack(soldMe) == ":25.00:100",
		"an item Irrat never listed packs no sales field at all, got " + smsDropPack(soldMe));
	soldMe[0] = new smsDrop($item[seal-clubbing club], 25.0, "", 100, "irrat", 100, "mall",
		0, 400, true, 1.0, "");
	check(smsDropPack(soldMe) == ":25.00:100:::0",
		"an item that sold none packs a zero, got " + smsDropPack(soldMe));
	soldMe[0] = new smsDrop($item[seal-clubbing club], 25.0, "", 100, "irrat", 100, "mall",
		1374, 400, true, 1.0, "");
	check(smsDropPack(soldMe) == ":25.00:100:::1374",
		"and a week of sales packs the figure, got " + smsDropPack(soldMe));
	// Both empty fields held at once: no disagreement between the sources and a count of one,
	// with a sales figure after them. This is the ordinary drop on the page now, so if the
	// place-holding is wrong anywhere it is wrong almost everywhere -- and the reader would take
	// 1,374 for KoLmafia's price, making the row's Meat column the sales count times the rate.
	soldMe[0] = new smsDrop($item[seal-clubbing club], 25.0, "", 100, "irrat", 90, "mall",
		1374, 400, true, 3.0, "3");
	check(smsDropPack(soldMe) == ":25.00:100:90:3.0:1374",
		"every field at once packs in order, got " + smsDropPack(soldMe));

	// --- Irrat's price file ------------------------------------------------------------------

	// Against a fixture, because the real file is somebody else's data and moves daily. The
	// shapes it has to survive are all in there: the "Last Updated:" line, a block of comments,
	// a price of -1 and a row with no id.
	string priceRaw = file_to_buffer("sms_item_prices_sample.txt").to_string();
	check(priceRaw.length() > 200, "the price fixture loaded");
	smsItemPrice [int] feed = smsParseItemPrices(priceRaw);
	// Five of the six data rows: the one with no id in the first column is dropped rather than
	// filed under 0, which is the same rule the bot lists follow.
	check(count(feed) == 5, "5 rows parse, got " + count(feed));
	check(feed contains 48 && feed[48].price == 140 && feed[48].sold == 37
		&& feed[48].lastSold == 135, "a row's price, weekly sales and last sold are all read");
	// Zero sold is an answer and has to survive as one: it is the 46% of priced items that
	// nobody bought, which is the whole reason this file is worth reading.
	check(feed contains 1650 && feed[1650].sold == 0 && feed[1650].price == 2400000,
		"a priced item that sold nothing keeps both facts");
	// -1 is how Irrat writes "no price", the same way KoLmafia's own feed does. Stored as 0 so
	// every reader can ask "> 0" and nobody has to remember the sentinel -- read literally it
	// would be a drop worth minus one Meat, which would subtract from a row's Long run.
	check(feed contains 1595 && feed[1595].price == 0,
		"a -1 price reads as no price, got " + (feed contains 1595 ? feed[1595].price : -999));
	// The rest of that row still says something, so it is kept: the item exists and sold three.
	check(feed contains 1595 && feed[1595].sold == 3 && feed[1595].lastSold == 7200,
		"and its sales are kept anyway, since the row existing is itself information");
	// The not-installed path. An empty file is not an error and not an empty answer dressed up
	// as a real one -- it is the whole reason smsItemPricesRead exists beside this.
	check(count(smsParseItemPrices("")) == 0, "an empty file parses to nothing, without erroring");
	check(count(smsParseItemPrices("Last Updated:\t1796688000\n# nothing else\n")) == 0,
		"and so does a file with only its header");

	// Neither price function can be pinned against a fixture -- the prices are the game's and
	// they move daily -- so the invariant is checked instead: the source a drop claims is the
	// source its price actually came from. That catches the fallback order silently inverting,
	// which is the way this would go wrong.
	int checked; int wrong; string firstWrong;
	foreach thing in $items[seal-clubbing club, seal tooth, Mer-kin rollpin] {
		smsPrice got = smsPriceMafia(thing);
		checked = checked + 1;
		boolean ok;
		if (got.from == "mall") ok = got.price == historical_price(thing) && got.price > 0;
		else if (got.from == "autosell") ok = historical_price(thing) <= 0
			&& got.price == autosell_price(thing) && got.price > 0;
		else ok = got.price == 0 && historical_price(thing) <= 0 && autosell_price(thing) <= 0;
		if (!ok) {
			wrong = wrong + 1;
			if (firstWrong == "") firstWrong = thing + " said " + got.from + " at " + got.price;
		}
	}
	check(checked == 3 && wrong == 0,
		"a price says where it came from and came from where it says" + (wrong > 0
			? ", but " + firstWrong : ""));

	// The same invariant for the Irrat source, where there is one more link in the chain. Done
	// against a fixture feed rather than the installed file, so it holds on a machine that has
	// never installed Irrat's prices -- which is the case the fallback exists for.
	smsItemPrice [int] fake;
	fake[$item[seal-clubbing club].to_int()] = new smsItemPrice(4242, 7, 4000);
	smsPrice irr = smsPriceIrrat($item[seal-clubbing club], fake);
	check(irr.from == "irrat" && irr.price == 4242,
		"a price Irrat has comes from Irrat, got " + irr.from + " at " + irr.price);
	// An item the feed names but has no price for falls through, rather than reading as free.
	fake[$item[seal tooth].to_int()] = new smsItemPrice(0, 0, 0);
	smsPrice fell = smsPriceIrrat($item[seal tooth], fake);
	check(fell.from != "irrat" && fell.price == smsPriceMafia($item[seal tooth]).price,
		"a row with no price falls through to KoLmafia's answer, got " + fell.from);
	// And with no feed at all, every price IS KoLmafia's -- the not-installed page, which must
	// be exactly the page this was before Irrat's file was ever read.
	smsItemPrice [int] empty;
	int same; int differed;
	foreach thing in $items[seal-clubbing club, seal tooth, Mer-kin rollpin] {
		smsPrice a = smsPriceIrrat(thing, empty);
		smsPrice b = smsPriceMafia(thing);
		if (a.price == b.price && a.from == b.from) same = same + 1;
		else differed = differed + 1;
	}
	check(same == 3 && differed == 0,
		"with no feed installed the Irrat source is the KoLmafia source, " + differed + " differed");

	// What Refresh writes and smsBank() reads back. Tab separated so a monster's name, which can
	// hold anything, never has to appear in it at all.
	string text = smsBankFileText(bank);
	check(text.contains_text("1650\t87\n"), "the cache writes a locked monster as id, tab, samples");
	check(text.contains_text("48\t0\n"), "and an unlocked one as 0");
	check(text.starts_with("#"), "the cache opens with a comment line, which the reader skips");

	// --- the sort preference's guard ---------------------------------------------------------
	//
	// WHAT IT IS ACTUALLY GUARDING AGAINST. A preference is ONE LINE in a file of one line per
	// preference, so a newline in a stored value is a second preference; and the ticks beside it
	// are space-joined, so a space would read as a separator. Both arrive as "" instead, which
	// loses a remembered sort and nothing else.
	check(smsCleanSort("held:desc") == "held:desc", "a column and a direction is a sort");
	check(smsCleanSort("candy:asc") == "candy:asc", "either direction");
	check(smsCleanSort("cat-item:desc") == "cat-item:desc", "and a property sort names its property");
	check(smsCleanSort("") == "", "nothing is nothing");
	check(smsCleanSort("held") == "", "a column with no direction is not a sort");
	check(smsCleanSort("held:sideways") == "", "nor is a direction that is not one");
	check(smsCleanSort("held:desc\nitem=9") == "",
		"and a newline is refused, which is what keeps one preference to one line");
	check(smsCleanSort("held desc") == "", "so is a space, which is the ticks' own separator");
	check(smsCleanSort("Held:desc") == "", "the names are lower case, as every token here is");
	// CHECKED BY SHAPE RATHER THAN BY VOCABULARY, deliberately: this file does not know Sweet
	// Synthesis's categories, and a page that gained a thirteenth would otherwise be writing a
	// token its own settings endpoint refused.
	check(smsCleanSort("cat-nosuchthing:asc") == "cat-nosuchthing:asc",
		"a property this file has never heard of is still a well-formed sort");

	if (sms_failures == 0) {
		print("all checks passed", "green");
	} else {
		print(sms_failures + " check(s) FAILED", "red");
	}
}
