// Checks what the Modifier Maximizer page works out for itself, none of which KoLmafia's
// maximizer tells it: which of the page's toggles a suggested row belongs under, which rows
// the "equip all" button is allowed to run, and which settings fall through to the window's.
//
// Every fixture is a hand-built command string -- no saved page, no captured relay response,
// and no call to maximize(). Run it from KoLmafia's CLI:
//
//     call scripts/mxr_relay.test.ash
//
// It reads KoLmafia's own item data and its preferences and WRITES NOTHING, so it is safe to
// run inside the KoLmafia that is playing the day. That is also why the settings fallback is
// tested by reading preferences that already exist rather than by setting one: a test that
// wrote mxrEquipmentScope would change what the page opens with, and a test that wrote
// maximizerEquipmentScope would change what the WINDOW opens with, which is the whole thing
// the page keeps its own three settings to avoid.

import "relay/mxr_relay.ash";

int mxr_failures = 0;
int mxr_skipped = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		mxr_failures = mxr_failures + 1;
	}
}

void skip(string what) {
	print("  skip " + what, "olive");
	mxr_skipped = mxr_skipped + 1;
}

// A row's kind, for a row that is not a cast and not an effect boost -- which is every case
// the verb table decides. Named so each check below reads as the command rather than as four
// arguments, three of which are always the same.
string kindOf(string command) {
	return mxrKind($effect[none], $item[none], $skill[none], command);
}

void main() {
	print("mxr relay:");

	// --- the allowlist, which is the one that acts ----------------------------------------

	// Equipment, in the sense "Equip All" means it.
	check(mxrIsEquipment($effect[none], "equip shirt tunac"), "an equip is equipment");
	check(mxrIsEquipment($effect[none], "familiar Mosquito"), "and so is a familiar swap");

	// The three that read as equipment on the obvious rule and are not. Each would land under
	// the equip heading, switch "Equip All" on by being there, and be run by it.
	check(!mxrIsEquipment($effect[none], "horsery dark"), "a horsery is not equipment");
	check(!mxrIsEquipment($effect[none], "boombox meat"), "nor is a boombox song change");
	check(!mxrIsEquipment($effect[none], "mcd 10"), "nor is setting your Mind Control Device");

	// The chain trap: the verb is the LAST step's, because KoLmafia prefixes whatever it takes
	// to get the thing into your hands. On the first word of the whole string this reads as
	// "closet", which is in no list, so it would have been equipment by not being an effect.
	check(!mxrIsEquipment($effect[none], "closet take 1 yeti fur;absorb yeti fur"),
		"nor is an absorb behind a closet take");

	// An effect boost is settled before the verb is read at all.
	check(!mxrIsEquipment($effect[Fishy], "equip shirt tunac"),
		"a row carrying an effect is never equipment, whatever its command says");

	// Nothing to read fails closed rather than open.
	check(!mxrIsEquipment($effect[none], ""), "and neither is a row with no command");

	// --- which toggle a row goes under -----------------------------------------------------

	check(kindOf("equip shirt tunac") == "equip", "an equip is filed under equip");
	check(kindOf("familiar Mosquito") == "equip", "and so is a familiar swap");

	// The verbs KoLmafia's own filter switches on, each under the toggle that admitted it.
	check(kindOf("cast 1 Blood Bubble") == "cast", "a cast is filed under cast");
	check(kindOf("use 1 pocket wish") == "usable", "a use under usable");
	check(kindOf("eat 1 Hell ramen") == "food", "an eat under food");
	check(kindOf("drink 1 bottle of gin") == "booze", "a drink under booze");
	check(kindOf("chew 1 agua de vida") == "spleen", "a chew under spleen");
	check(kindOf("synthesize Collection") == "spleen", "and a synthesize under spleen too");
	check(kindOf("genie Fishy") == "wish", "a genie wish under wish");
	check(kindOf("monkeypaw Fishy") == "wish", "and a monkey's paw wish with it");

	// The three that are not equipment have to land somewhere, and "other" is where KoLmafia
	// puts anything its switch does not name.
	check(kindOf("horsery dark") == "other", "a horsery under other");
	check(kindOf("boombox meat") == "other", "a boombox song change under other");
	check(kindOf("mcd 10") == "other", "and your Mind Control Device under other");

	// Again the last step, not the first: on the first word these are "make", "acquire" and
	// "closet", none of which is a verb the switch names.
	check(kindOf("make Hell ramen;eat 1 Hell ramen") == "food",
		"an eat behind a make is still food");
	check(kindOf("acquire 1 pocket wish;use 1 pocket wish") == "usable",
		"a use behind an acquire is still usable");
	check(kindOf("closet take 1 yeti fur;absorb yeti fur") == "other",
		"and an absorb behind a closet take is other, not equipment");

	// A skill settles the kind before the verb, since a cast's command is not always "cast".
	check(mxrKind($effect[none], $item[none], $skill[Blood Bubble], "use 1 something") == "cast",
		"a row carrying a skill is a cast whatever its command says");

	// A greyed-out row: KoLmafia clears the command -- too full, too drunk, too poor, none
	// left -- and the verb goes with it. What it would have COST still says where it belongs.
	check(mxrKind($effect[none], $item[Hell ramen], $skill[none], "") == "food",
		"a row with no command left is filed by what it would have cost");
	check(mxrKind($effect[none], $item[bottle of gin], $skill[none], "") == "booze",
		"a drink the same way");
	check(mxrKind($effect[none], $item[agua de vida], $skill[none], "") == "spleen",
		"and a spleen item the same way");
	check(mxrKind($effect[none], $item[pocket wish], $skill[none], "") == "usable",
		"an item that costs no organ falls through to usable");
	check(mxrKind($effect[none], $item[none], $skill[none], "") == "other",
		"and a row with neither a command nor an item is other");

	// --- a command worth reading -------------------------------------------------------------

	// KoLmafia writes an item in a suggested command as an id behind a pilcrow, so the CLI is
	// told exactly which item is meant. Right to run, wrong to read.
	item known = $item[seal-clubbing club];
	string raw = "equip weapon \u00B6" + known.to_int();
	check(mxrReadable(raw).contains_text(known.to_string()),
		"a pilcrow id is shown as the item's name");
	check(!mxrReadable(raw).contains_text("\u00B6"),
		"and the pilcrow goes with it");

	// An id no item answers to is left exactly as it is: at that point what it says is the most
	// useful thing about it, and dropping it would leave a command nobody could make sense of.
	check(mxrReadable("equip weapon \u00B6999999").contains_text("999999"),
		"an id no item answers to is left as it is");

	// --- the settings that are the window's, and the three that are not ----------------------

	// The fallback, read rather than written. While the page's own is unset -- which is how it
	// ships and how it stays until somebody presses Apply -- mxrSetting answers the window's.
	if (get_property(MXR_PREF_SCOPE) == "") {
		check(mxrSetting(MXR_PREF_SCOPE, "maximizerEquipmentScope")
				== get_property("maximizerEquipmentScope"),
			"an unset setting of this page's falls through to the window's");
	} else {
		skip("the fallback: this install has already saved an equipment scope of its own");
	}

	// And precedence the other way, without writing anything either: given two preferences that
	// both have a value, the first wins. autoBuyPriceLimit stands in for "the window's" here
	// purely because it is a preference that always has one.
	if (get_property("maximizerEquipmentScope") != "") {
		check(mxrSetting("maximizerEquipmentScope", "autoBuyPriceLimit")
				== get_property("maximizerEquipmentScope"),
			"a setting that has a value of its own wins over the fallback");
	} else {
		skip("precedence: no maximizer equipment scope is set to read");
	}

	// The filters the window draws, in its order. Eight, because every one of them is a toggle
	// the page has to offer: a filter the page cannot switch is a kind of suggestion the page
	// can never ask for.
	check(count(mxrFilterNames()) == 8, "there are eight filters, as the window has");

	// AND EVERY KIND IS ONE OF THEM, taken from what mxrKind actually answers rather than from
	// a list written out again here. Comparing one spelling of the eight names against another
	// spelling of the same eight proves only that they were typed alike; what matters is that
	// a kind the page can file a row under is a kind the page can also filter, because a row
	// filed under a name no toggle carries is a row that cannot be switched off -- or, where
	// the page builds its groups from the filter names, a row that is not shown at all.
	boolean everyKindHasAFilter = true;
	string unfiled = "";
	foreach i, command in split_string(
			"equip shirt tunac|cast 1 Blood Bubble|use 1 pocket wish|eat 1 Hell ramen"
			+ "|drink 1 bottle of gin|chew 1 agua de vida|genie Fishy|horsery dark", "|") {
		string kind = kindOf(command);
		boolean found = false;
		foreach j, name in mxrFilterNames() {
			if (name == kind) found = true;
		}
		if (!found) {
			everyKindHasAFilter = false;
			unfiled = unfiled + " " + kind;
		}
	}
	check(everyKindHasAFilter,
		"and every kind mxrKind answers is one of them" + (unfiled == "" ? "" : " --" + unfiled));

	// --- JSON ---------------------------------------------------------------------------------

	// The quotes are mxrQuoted's own, which is the difference between it and smsJson.
	check(mxrQuoted("plain") == "\"plain\"", "a quoted value carries its own quotes");
	check(mxrQuoted("say \"this\"").contains_text("\\\""),
		"a double quote inside one is escaped");
	check(!mxrQuoted("+adv, +item").contains_text("\n"),
		"and an expression comes back on one line");

	mxrSettings s = mxrSettingsNow();
	string json = mxrSettingsJson(s);
	check(json.contains_text("\"scope\":"), "the settings JSON carries the equipment scope");
	check(json.contains_text("\"priceLevel\":"), "the price level");
	check(json.contains_text("\"maxPrice\":"), "the max price");
	check(json.contains_text("\"autoBuyPriceLimit\":"),
		"and what an empty max price would mean instead");
	check(json.contains_text("\"filters\":\""), "with the filters as a string");

	// --- trimming -------------------------------------------------------------------------

	check(mxrTrim("  both ends  ") == "both ends", "whitespace comes off both ends");
	check(mxrTrim("none") == "none", "and a value with none is left alone");

	if (mxr_failures == 0) {
		print("mxr relay: all checks passed (" + mxr_skipped + " skipped)", "green");
	} else {
		print("mxr relay: " + mxr_failures + " FAILED", "red");
	}
}
