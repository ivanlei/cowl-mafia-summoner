// mxr_relay.ash -- what a Modifier Maximizer page and its endpoints share: the
// settings, which toggle a suggestion belongs under, and which suggestions the
// "equip all" button is allowed to run.
//
// The page this serves is KoLmafia's own Modifier Maximizer window, drawn in
// the relay browser, for a tablet where the window is out of reach. Nothing
// here maximizes anything: ASH's maximize() runs KoLmafia's Java maximizer --
// the same code the window and the `maximize` command run -- and hands back the
// rows the window would list. This works out what those rows mean.
//
// WHICH SETTINGS ARE THE WINDOW'S AND WHICH ARE THIS PAGE'S OWN:
//
//   - Filters are the window's own state. It reads maximizerLastFilters when it
//     opens and writes it on every change, so a page doing the same keeps the
//     two in step.
//   - Recent expressions are the window's too, without either side arranging
//     it: maximize() itself adds each expression to maximizerMRUList, whoever
//     called it.
//   - Equipment scope, price level and max price are NOT. The window reads
//     maximizerEquipmentScope, maximizerPriceLevel and maximizerMaxPrice once
//     when it is built and never writes them back: they are what Preferences ->
//     Maximizer sets, the values the window opens with. Writing them from a
//     page would quietly change what the window opens with next time, so this
//     keeps three of its own that each start out as the window's.
//
// WHY THERE IS NO "WHY IT FAILED" HERE. A refused command tells ASH so by
// returning false and tells it nothing else; KoLmafia's own words for what went
// wrong go to the gCLI, which has no log of its own and nothing in ASH reads.
// The only way to read them back is the mirror the gCLI can be pointed at --
// and KoLmafia keeps exactly one mirror for the whole process, so a page that
// opened its own would silently take it away from anything else using it. A
// refusal here therefore says what was refused and leaves the reason to the
// gCLI, which is where it has always been.
import "relay/sms_data.ash";

// --- Settings ----------------------------------------------------------------

// This page's own three, kept apart from the window's for the reason in the
// header. Each is unset until the page saves it, which is what makes it fall
// through to the window's value.
string MXR_PREF_SCOPE = "mxrEquipmentScope";
string MXR_PREF_PRICE_LEVEL = "mxrPriceLevel";
string MXR_PREF_MAX_PRICE = "mxrMaxPrice";

// Group the suggestions by kind, or leave them in one list the way the window
// does. On by default, so the setting has to be switched off to get the flat
// list back; "" is never-set and means the default.
string MXR_PREF_GROUPS = "mxrGroups";

boolean mxrGroups() {
	string now = get_property(MXR_PREF_GROUPS);
	return now == "" ? true : now.to_boolean();
}

// The window's filter checkboxes, in the order it draws them. The names are
// what maximize() looks for in its filter string (filterType, lowercased).
string [int] mxrFilterNames() {
	return split_string("equip,cast,wish,other,usable,booze,food,spleen", ",");
}

record mxrSettings {
	int scope;      // 0 on hand, 1 creatable, 2 pullable/buyable (EquipScope.byIndex)
	int priceLevel; // 0 don't check, 1 buyable only, 2 all consumables (PriceLevel.byIndex)
	int maxPrice;   // meat; 0 is an empty field, which maximize() reads as autoBuyPriceLimit
	string filters; // comma-separated, as maximizerLastFilters holds them
};

// This page's own setting, or the window's while this one has never been set.
string mxrSetting(string own, string window) {
	string value = get_property(own);
	return value == "" ? get_property(window) : value;
}

mxrSettings mxrSettingsNow() {
	mxrSettings s;
	s.scope = mxrSetting(MXR_PREF_SCOPE, "maximizerEquipmentScope").to_int();
	s.priceLevel = mxrSetting(MXR_PREF_PRICE_LEVEL, "maximizerPriceLevel").to_int();
	s.maxPrice = mxrSetting(MXR_PREF_MAX_PRICE, "maximizerMaxPrice").to_int();
	s.filters = get_property("maximizerLastFilters");
	return s;
}

// --- Carrying it to the browser ----------------------------------------------

// smsJson() escapes what JSON cannot carry; the quotes are this function's,
// because every caller below is building a value rather than a fragment.
string mxrQuoted(string value) {
	return "\"" + smsJson(value) + "\"";
}

string mxrSettingsJson(mxrSettings s) {
	return "{" +
		"\"scope\":" + s.scope + "," +
		"\"priceLevel\":" + s.priceLevel + "," +
		"\"maxPrice\":" + s.maxPrice + "," +
		"\"autoBuyPriceLimit\":" + get_property("autoBuyPriceLimit").to_int() + "," +
		"\"filters\":" + mxrQuoted(s.filters) +
		"}";
}

// --- The last answer, kept for the exec endpoint ------------------------------

// A row the maximizer suggested, as far as running it goes. The exec endpoint
// runs rows by their number in the last answer rather than taking a command from
// the browser: a relay script answers any page that asks it, and "run this CLI
// command" is not something to leave open to them.
record mxrRunnable {
	string command;
	boolean equipment;
};

string MXR_LAST_FILE = "mxr_last.txt";

// Whitespace off both ends. ASH has no trim of its own and three places below
// want one.
string mxrTrim(string value) {
	return create_matcher("^\\s+|\\s+$", value).replace_all("");
}

// A command as it is worth showing someone. KoLmafia writes the items in the
// commands its maximizer suggests as an id behind a pilcrow -- "make \u00B69006;
// equip shirt \u00B69006" -- which is how the CLI is told exactly which item is
// meant where a name would be ambiguous. It is the right thing to run and the
// wrong thing to read, so the ids are put back into names for anything a person
// sees. The command itself is never touched: cli_execute() gets what the
// maximizer said.
//
// An id no item answers to is left as it is rather than dropped, since at that
// point what it says is the most useful thing about it.
string mxrReadable(string command) {
	// \u00B6 rather than the character, so that nothing about this depends on
	// how the file is encoded on the way to KoLmafia. Java's regex reads the
	// escape; ASH passes it through.
	matcher m = create_matcher("\\u00B6(\\d+)", command);
	buffer out;
	int at = 0;
	while (m.find()) {
		out.append(command.substring(at, m.start()));
		item it = m.group(1).to_int().to_item();
		out.append(it == $item[none] ? m.group(0) : it.to_string());
		at = m.end();
	}
	out.append(command.substring(at));
	return out.to_string();
}

// Equipment, in the sense the window's "equip all" means it.
//
// NAMED BY WHAT IT DOES, AND THE LIST IS AN ALLOWLIST. The obvious reading --
// "an effect boost has its effect set, and the one other kind that isn't
// equipment is the Horsery" -- is three kinds short of KoLmafia's own list.
// Every base verb Maximizer.java emits:
//
//   equip <slot> <item>   equipment              Maximizer.java:1829
//   familiar <race>       equipment, as the window has it          :1744
//   horsery <name>        NOT                                      :384
//   boombox <song>        NOT -- spends one of the day's song       :416
//                         changes (_boomBoxSongsLeft, 11 a day)
//   mcd <n>               NOT -- changes your ML for the rest       :449
//                         of the day
//   absorb <item>         NOT -- Noobcore, and it eats the item     :2008
//
// Effect boosts carry their effect, so they were already out. The other three
// are not: none has an effect and none starts with "horsery", so all three read
// as equipment on that reading, land under the equip heading, enable "Equip
// All" by their presence, and get run by it. A button labelled "Equip All"
// should not be the thing that changes your Mind Control Device or burns a song
// change.
//
// Read off the LAST command rather than the first, because a chain is
// acquisition then action: KoLmafia prefixes a boost's command with
// `closet take`, `pull`, `buy`, `make`, `fold`, `buy using storage` and even
// `unequip <slot>` as needed, joined with ";" -- so the first word of the whole
// string is often neither the verb nor a verb of the right kind, and `absorb`
// in particular arrives as "closet take 1 <item>;absorb <item>".
//
// An ALLOWLIST so it fails closed. A verb KoLmafia adds later will not be run
// by Equip All until somebody looks at it and says it is equipment, which is
// the right way round for a button that acts.
boolean mxrIsEquipment(effect eff, string command) {
	if (eff != $effect[none]) return false;
	if (command == "") return false;
	string [int] steps = command.split_string(";");
	// First word of the last step. Matched rather than split on " ", so a
	// leading space -- which KoLmafia does not write today, joining with a bare
	// ";" -- could not shift the verb to an empty string and read as "not
	// equipment" for everything.
	matcher first = create_matcher("^\\s*(\\S+)", steps[count(steps) - 1]);
	if (!first.find()) return false;
	string verb = first.group(1);
	return verb == "equip" || verb == "familiar";
}

// Which of the page's own toggles a suggestion belongs under.
//
// DERIVED, BECAUSE THE MAXIMIZER DOES NOT SAY. KoLmafia knows perfectly well --
// its Boost carries isEquipment, a slot, a horse, a familiar -- but ASH's
// maximize() hands back seven fields and none of them is which filter produced
// the row. So this reads the row's VERB, which is the same thing KoLmafia
// itself reads: Maximizer.java switches on the first word of a source command
// to decide whether a filter lets the row through at all ("cast" is CAST, "use"
// is USABLE, "eat" is FOOD, "chew" and "synthesize" are SPLEEN, "genie" and
// "monkeypaw" are WISH, anything else is OTHER), so switching on the same word
// puts a row under the toggle that admitted it, by construction, rather than
// under a guess.
//
// The verb comes from the LAST step of the command, not the first. KoLmafia
// prepends whatever it takes to get the thing into your hands -- "make X;use 1
// X", "acquire 1 X;eat 1 X", "closet take 1 X;use 1 X" -- so the first word of
// the whole string is often about shopping rather than about the row. Reading
// the effect and the item instead of the verb is what put "aprilband effect c"
// and "loathingidol ballad" under "usable": both grant an effect and both have
// an item attached, neither is a use, and KoLmafia counts both as OTHER.
//
// Equipment is settled before the verb, by mxrIsEquipment above, since those
// rows never go through KoLmafia's switch -- they come out of the equipment
// enumerator -- and some of them ("keep pants:") have no command to read.
string mxrKind(effect eff, item it, skill sk, string command) {
	if (mxrIsEquipment(eff, command)) return "equip";
	if (sk != $skill[none]) return "cast";

	string [int] steps = split_string(command, ";");
	string verb = "";
	if (count(steps) > 0) {
		string last = steps[count(steps) - 1].mxrTrim().to_lower_case();
		string [int] words = split_string(last, " ");
		if (count(words) > 0) verb = words[0];
	}

	if (verb == "cast") return "cast";
	if (verb == "use") return "usable";
	if (verb == "eat") return "food";
	if (verb == "drink") return "booze";
	if (verb == "chew" || verb == "synthesize") return "spleen";
	if (verb == "genie" || verb == "monkeypaw") return "wish";
	if (verb != "") return "other";

	// No command left to read. KoLmafia greys a row out by clearing its command
	// -- too full, too drunk, too poor, none remaining -- and the verb goes with
	// it. What the row would have COST still says which toggle it came from.
	if (it != $item[none]) {
		if (it.fullness > 0) return "food";
		if (it.inebriety > 0) return "booze";
		if (it.spleen > 0) return "spleen";
		return "usable";
	}

	return "other";
}

// --- Folds --------------------------------------------------------------------

// KEYED, NOT TITLED, and carrying the `relay` prefix the other pages' folds do,
// because they are the same kind of thing written the same way: the browser
// posts them to mxr_prefs.ash as a section opens or shuts. A title that changes
// would otherwise lose everybody's folds, and a key that reads nothing like the
// title is worse than one that reads a little like it.
//
// HERE RATHER THAN ON THE PAGE, for the one reason the sibling pages hold theirs
// in a library: the page has a main() of its own, so the save endpoint cannot
// import it.
string MXR_PREF_CONTROLS = "relayMxrControls";
string MXR_PREF_RESULTS = "relayMxrResults";

// WHICH GROUPS INSIDE THE RESULTS ARE SHUT, as a comma-separated list of kinds.
// What is SHUT is what gets stored, not what is open: an empty setting is then
// the list as it has always been, and a group added here later arrives open
// rather than silently hidden.
string MXR_PREF_COLLAPSED = "relayMxrCollapsed";

// --- What the page opens with ---------------------------------------------------

string mxrPageJson() {
	buffer out;
	out.append("{");
	// The endpoints want it back, and only a page KoLmafia drew for you has it.
	out.append("\"pwd\":" + mxrQuoted(my_hash()) + ",");
	out.append("\"settings\":" + mxrSettingsNow().mxrSettingsJson() + ",");
	out.append("\"collapsed\":" + mxrQuoted(get_property(MXR_PREF_COLLAPSED)) + ",");
	out.append("\"groups\":" + (mxrGroups() ? "true" : "false") + ",");
	out.append("\"filterNames\":[");
	foreach i, name in mxrFilterNames() {
		if (i > 0) out.append(",");
		out.append(mxrQuoted(name));
	}
	out.append("],");
	// Most recent first, as the window's dropdown lists them.
	out.append("\"recent\":[");
	boolean first = true;
	foreach i, expr in split_string(get_property("maximizerMRUList"), ";") {
		if (expr == "") continue;
		if (!first) out.append(",");
		first = false;
		out.append(mxrQuoted(expr));
	}
	out.append("]}");
	return out.to_string();
}
