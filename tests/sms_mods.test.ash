// Checks how several effects' modifiers are summed into one set -- which is arithmetic, and
// arithmetic that is wrong in a believable direction. Every case here is a modifier KoLmafia
// does NOT simply add, so a sum that just added would come out plausible and too generous:
// four casts of a -1 Mana Cost effect reading -4 where mafia stops at -3, two familiar-weight
// effects reading the sum of two percentages that do not stack, two stat limits reading the
// higher instead of the lower.
//
// Every fixture is a hand-written evaluated-modifier string in KoLmafia's own format -- no
// effect is looked up, so none of this depends on what the account knows or is wearing. Run
// it from KoLmafia's CLI:
//
//     call scripts/sms_mods.test.ash
//
// It reads nothing and writes nothing, so it is safe to run inside the KoLmafia that is
// playing the day.

import "relay/sms_mods.ash";

int mods_failures = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		mods_failures = mods_failures + 1;
	}
}

// The sum of some evaluated-modifier strings, as a string again.
string sum(string a, string b) {
	string [int] evms;
	evms[0] = a;
	evms[1] = b;
	return smsSumMods(evms);
}

string sum3(string a, string b, string c) {
	string [int] evms;
	evms[0] = a;
	evms[1] = b;
	evms[2] = c;
	return smsSumMods(evms);
}

void main() {
	print("sms mods:");

	// --- the ordinary case ----------------------------------------------------------------

	check(sum("Item Drop: +20", "Item Drop: +30") == "Item Drop: +50",
		"two of the same modifier add");
	check(sum("Item Drop: +20", "Meat Drop: +30").contains_text("Item Drop: +20")
		&& sum("Item Drop: +20", "Meat Drop: +30").contains_text("Meat Drop: +30"),
		"and two different ones both survive");
	check(sum("Item Drop: +20", "Meat Drop: +30") == "Item Drop: +20, Meat Drop: +30",
		"in the order they were first seen");

	// A sum keeps its leading sign only if the parts carried one. Both mean the same number
	// and not the same thing to read.
	check(sum("Item Drop: +20", "Item Drop: +30") == "Item Drop: +50", "a signed sum stays signed");
	check(sum("Monster Level: 20", "Monster Level: 30") == "Monster Level: 50",
		"and an unsigned one stays unsigned");

	// ASH writes a float as "50.0"; a modifier box should not.
	check(!sum("Item Drop: +20", "Item Drop: +30").contains_text(".0"),
		"a whole sum loses the decimal point ASH would write");
	check(sum("Item Drop: +0.5", "Item Drop: +0.25") == "Item Drop: +0.75",
		"and a fractional one keeps it");

	// Two that cancel reach zero rather than being dropped on the way, which is what lets the
	// drawing code filter them afterwards.
	check(sum("Item Drop: +20", "Item Drop: -20") == "Item Drop: 0",
		"two that cancel come to zero rather than vanishing early");

	// --- Mana Cost floors at -3 -------------------------------------------------------------

	check(sum("Mana Cost: -1", "Mana Cost: -1") == "Mana Cost: -2",
		"two mana-cost reductions add while there is room");
	check(sum3("Mana Cost: -1", "Mana Cost: -1", "Mana Cost: -1") == "Mana Cost: -3",
		"three reach mafia's floor");
	check(sum3("Mana Cost: -2", "Mana Cost: -2", "Mana Cost: -2") == "Mana Cost: -3",
		"and more than three stop there rather than going past it");

	// --- familiar weight percent does not stack ---------------------------------------------

	// THE SOURCES IN THE GAME ARE NEGATIVE, which is the whole shape of mafia's rule: the
	// three -wt% sources do not stack, and the most negative applies. Tested with negative
	// values because positive ones are not a case mafia handles -- see smsCombineMod.
	check(sum("Familiar Weight Percent: -50", "Familiar Weight Percent: -25")
		== "Familiar Weight Percent: -50",
		"two familiar-weight penalties do not stack: the most negative applies");
	check(sum("Familiar Weight Percent: -25", "Familiar Weight Percent: -50")
		== "Familiar Weight Percent: -50", "whichever order they arrive in");

	// --- a limit of zero is no limit, and the lower of two binds ----------------------------

	check(sum("Muscle Limit: 0", "Muscle Limit: 100") == "Muscle Limit: 100",
		"a limit of zero means no limit, so the real one binds");
	check(sum("Muscle Limit: 100", "Muscle Limit: 0") == "Muscle Limit: 100",
		"whichever order they arrive in");
	check(sum("Muscle Limit: 200", "Muscle Limit: 100") == "Muscle Limit: 100",
		"and of two real limits the lower binds, not the sum");
	check(sum("Moxie Limit: 200", "Moxie Limit: 100") == "Moxie Limit: 100",
		"the same for Moxie");
	check(sum("Mysticality Limit: 200", "Mysticality Limit: 100") == "Mysticality Limit: 100",
		"and for Mysticality");

	// --- the familiar action bonus is a percentage chance ------------------------------------

	check(sum("Familiar Action Bonus: 60", "Familiar Action Bonus: 20")
		== "Familiar Action Bonus: 80", "two action bonuses add below the cap");
	check(sum("Familiar Action Bonus: 60", "Familiar Action Bonus: 60")
		== "Familiar Action Bonus: 100", "and cap at 100, being a chance");

	// --- flags and values that are not numbers -----------------------------------------------

	check(sum("Free Pull", "Free Pull") == "Free Pull",
		"a flag twice is still said once -- a second one says nothing more");
	check(sum("Single Equip", "Free Pull") == "Single Equip, Free Pull",
		"and two different flags are both said");

	// A quoted value is a name, not a number. The same name twice is one fact; two different
	// names are two, and the second goes to the end rather than overwriting the first.
	check(sum("Effect: \"Ode to Booze\"", "Effect: \"Ode to Booze\"") == "Effect: \"Ode to Booze\"",
		"the same named value twice is said once");
	check(sum("Effect: \"Ode to Booze\"", "Effect: \"Empathy\"")
		== "Effect: \"Ode to Booze\", Effect: \"Empathy\"",
		"but two different ones are both said, rather than one overwriting the other");

	// The splitter has to respect quotes or a value holding a comma would come apart.
	check(count(smsSplitMods("Effect: \"Thing, with a comma\", Item Drop: +20")) == 2,
		"a comma inside a quoted value does not split the string");

	// --- empty input ---------------------------------------------------------------------------

	string [int] none;
	check(smsSumMods(none) == "", "nothing to sum comes to nothing");
	check(sum("", "Item Drop: +20") == "Item Drop: +20", "and an empty string contributes nothing");

	// --- the prose an effect carries that no modifier states --------------------------------

	check(smsNoteText("<b>Regenerate</b> 10-20 HP per Adventure")
		== "Regenerate 10-20 HP per Adventure", "markup comes out of an effect's own words");

	// THE CASE THAT IS EASY TO GET WRONG: a tag between two words with no space becomes a
	// space, not nothing, or two words run together into one that is not a word.
	check(smsNoteText("<b>Muscle</b>and Moxie") == "Muscle and Moxie",
		"a tag between two words becomes the space it was standing in for");
	check(smsNoteText("") == "", "and nothing stays nothing");
	check(!smsProseBox("Regenerate 10-20 HP per Adventure", "").contains_text("bsk-m-v"),
		"a prose box has no value slot, having no number to put in one");
	check(smsProseBox("", "") == "", "and empty prose is no box at all");

	if (mods_failures == 0) {
		print("sms mods: all checks passed", "green");
	} else {
		print("sms mods: " + mods_failures + " FAILED", "red");
	}
}
