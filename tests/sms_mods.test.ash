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
	check(!smsProseBox("Regenerate 10-20 HP per Adventure", "").contains_text("sms-m-v"),
		"a prose box has no value slot, having no number to put in one");
	check(smsProseBox("", "") == "", "and empty prose is no box at all");

	// --- an item's own row ----------------------------------------------------------------
	//
	// Everything above is a hand-written modifier string, which is why the suite reads nothing.
	// These five read KoLmafia's ITEM DATA -- fullness, the adventure range, the level a food
	// asks for, the quality -- which is static game data and the same on every account, so the
	// exact assertions below are safe. The fixtures are real candies, named rather than looked
	// up by property, so a check that breaks says which item moved.

	check(smsConsBoxes($item[candy cane]).contains_text(">Food</span><span class=\"sms-m-v sms-m-num\">1<"),
		"a candy that is food says so, with its fullness");
	check(smsConsBoxes($item[candy cane]).contains_text(">Adv</span><span class=\"sms-m-v sms-m-num\">1-5<"),
		"and the adventures it yields, as the range KoLmafia states");
	check(smsConsBoxes($item[candy cane]).contains_text(">Lvl<"),
		"and the level it asks for, which the candy cane has at 4");
	check(!smsConsBoxes($item[white chocolate chips]).contains_text(">Lvl<"),
		"but not when that level is 1, which is every character and therefore nothing to say");
	// THE POINT OF THIS ONE: these fields are not modifiers, so an item row built only from
	// Evaluated Modifiers drops all of it -- which is the whole reason smsConsBoxes exists.
	check(smsConsBoxes($item[tiny plastic sword]) == "",
		"a thing that is not a consumable and has no power gets no cost boxes at all");

	// --- the whole item row ---------------------------------------------------------------
	//
	// STRUCTURE ONLY, DELIBERATELY. smsBoxesFor() reads Evaluated Modifiers, which KoLmafia
	// evaluates AGAINST THE CHARACTER -- the same item is worth +208 Moxie at level 52 and +4
	// at level 1 -- so an exact assertion on its contents would pass on the account it was
	// written on and fail on every other. What is true on every account is the shape.

	check(smsBoxesFor($item[none]) == "", "nothing at all has no boxes");
	// THE FIXTURE IS THE CHECK HERE. A candy cane's run is built from its consumable cost
	// ALONE -- it carries no modifiers of its own, grants no effect and says nothing in prose
	// -- so wrapping each piece separately instead of composing bare would produce exactly one
	// wrapper on it either way, and this check passed against that bug when it was injected.
	// The candy kneecapping stick is the candy that has all four: a cost, its own modifiers,
	// an effect's modifiers and an enchantment note.
	string stick = smsBoxesFor($item[candy kneecapping stick]);
	check(count(stick.split_string("sms-mods-run")) - 1 == 1,
		"an item's boxes are ONE run, however many of the four pieces went into them");
	check(stick.starts_with("<span class=\"sms-mods-run\">") && stick.ends_with("</span>"),
		"and that run opens and closes around the lot");
	check(stick.contains_text(">Food<"),
		"with the consumable cost inside it rather than beside it");
	check(count(smsBoxesFor($item[candy cane]).split_string("sms-mods-run")) - 1 == 1,
		"and an item with only one piece to show is still one run");

	// --- the effect an item grants is named, not boxed --------------------------------------
	//
	// KoLmafia hands "Effect" and "Effect Duration" over as two ordinary modifiers, and two
	// grey boxes is what they used to get: "Effect Sugar Rush, Duration 100" reading as two
	// more numbers among the stats. Pinned from both ends, because the half that is easy to
	// lose is the removal: an effect drawn properly AND still boxed is a row saying it twice.

	check(stick.contains_text("sms-m-eff"),
		"an item that grants an effect names it rather than boxing it");
	check(!stick.contains_text(">Effect<") && !stick.contains_text(">Duration<"),
		"and the pair KoLmafia states it as does not also stay behind as boxes");
	check(stick.contains_text("sms-turns"),
		"the duration rides smsTurns, the one shape a turn count takes anywhere here");
	check(stick.contains_text("class=\"sms-wiki\""),
		"and the effect's name is a link to it, as an effect's name is on every other page");

	// NOT BOLD, unlike Beret Busking's: there the effect IS the row, here the row is an item
	// whose own name is already a bold link one line above it.
	check(!stick.contains_text("<b><a class=\"sms-wiki\""),
		"the effect's name does not compete with the item's own");

	// AN "Effect Duration" WITH NO "Effect" STAYS A BOX. Nine items in KoLmafia carry one, and
	// they are the ones that grant nothing: the thyme jelly donut extends an effect you already
	// have. Dropping the pair unconditionally would silently eat the only number those rows say.
	string donut = smsBoxesFor($item[thyme jelly donut]);
	check(donut.contains_text(">Duration<"),
		"an item with a duration and no effect to name keeps the number KoLmafia recorded");
	check(!donut.contains_text("sms-m-eff"),
		"and names no effect, because KoLmafia does not know which one it will be");

	// --- a name KoLmafia stores HTML-encoded ------------------------------------------------
	//
	// 371 of KoLmafia's items, effects, monsters, skills, zones, familiars and outfits are
	// written with their entities in, and a modifier's VALUE is often one of those names --
	// the effect an item grants, the skill it gives. Escaped without being decoded first, the
	// page said "L'instinct F&eacute;lin" in as many words, which is what this is about.
	//
	// DECODED THEN ESCAPED, AND THE ORDER IS THE WHOLE POINT. Escape-then-decode turns the
	// ampersand into &amp; and then back into &, which is where it started; decode-then-escape
	// gets the character and still protects the attribute it lands in. The apostrophe case
	// proves both passes ran, in that order: it has to come out as the escape, not as a bare
	// quote that would end the attribute, and not as the &apos; KoLmafia wrote.

	check(smsName("Jalape&ntilde;o Saucesphere") == "Jalape\u00f1o Saucesphere",
		"a name arrives decoded and leaves as the character");
	check(smsName("Camel&apos;s Toe") == "Camel&#39;s Toe",
		"and an apostrophe is decoded and then escaped, in that order");
	check(smsName("Newbiesport&trade; tent") == "Newbiesport\u2122 tent",
		"the trademark KoLmafia puts on 182 of its rows is a character too");
	check(smsName("plain old name") == "plain old name", "a name with nothing in it is untouched");

	// THE BOX PATH, which is the reader the bug was actually seen on.
	string boxed = smsModBoxesBare("Skill: \"L&apos;instinct F&eacute;lin\"");
	check(boxed.contains_text("F\u00e9lin"), "a modifier whose value is a name shows the name");
	check(!boxed.contains_text("eacute"), "and not the entity KoLmafia stored it as");
	check(boxed.contains_text("L&#39;instinct"), "with the apostrophe escaped, not left to end an attribute");

	// AND THE TEXT PATH, which is what a title and the search are built from: a reader typing
	// the real character would never match a haystack still holding the entity.
	string texted = smsModText("Skill: \"L&apos;instinct F&eacute;lin\"", 0);
	check(texted.contains_text("F\u00e9lin") && !texted.contains_text("eacute"),
		"the plain-text form is decoded too, since the search matches against it");
	check(texted.contains_text("L'instinct"),
		"and is NOT escaped, because its callers escape it themselves");

	// --- taking named modifiers back out of an evaluated string ----------------------------

	string evm = "Muscle: +5, Effect: \"Sugar Rush\", Effect Duration: 100, Moxie: +3";
	check(smsEvmWithout(evm, $strings[Effect, Effect Duration])
			== "Muscle: +5, Moxie: +3",
		"dropping modifiers puts the rest back exactly as KoLmafia wrote it");
	check(smsEvmWithout(evm, $strings[Muscle]) == " Effect: \"Sugar Rush\", Effect Duration: 100, Moxie: +3",
		"and dropping the first leaves a leading space, which smsReadMod trims");
	// AN EMPTY `boolean [string]`, not `$strings[]`: the empty plural constant does not mean
	// "none of them". It is the same trap as `$items[]`, which enumerates every item in the
	// game, and here it does not even compile -- "Can't enumerate all strings".
	boolean [string] nothing;
	check(smsEvmWithout(evm, nothing) == evm, "dropping nothing changes nothing");
	check(smsEvmWithout("", $strings[Effect]) == "", "and nothing at all stays nothing");

	// A QUOTED VALUE CAN HOLD A COMMA -- smsSplitMods exists for exactly that.
	//
	// THE CASE HAD TO BE CHOSEN WITH CARE. Simply holding commas does not test anything here:
	// joining on a comma is the exact inverse of splitting on one, so a naive split that tears
	// a quoted value into three pieces puts all three back and the output is identical. It is
	// only when a DROPPED NAME also appears inside the quotes that the two part company -- the
	// naive split reads " Muscle: +5" as a modifier of its own and eats it out of the middle
	// of somebody else's value. Injected, that is exactly what this catches.
	check(smsEvmWithout("Familiar Effect: \"atk, Muscle: +5, cap 25\", Moxie: +3", $strings[Muscle])
			== "Familiar Effect: \"atk, Muscle: +5, cap 25\", Moxie: +3",
		"a name inside a quoted value is part of that value, not a modifier to drop");

	// --- a consumable's quality -----------------------------------------------------------
	//
	// One real candy per tier, found by asking KoLmafia which candies carry a quality at all: of
	// the 261 spaded candies, exactly 26 do -- 16 good, 6 EPIC, 2 awesome, 1 crappy, 1 decent.

	check(smsQualityClass($item[white chocolate chips]) == "sms-q-crappy", "crappy is crappy");
	check(smsQualityClass($item[candy cane]) == "sms-q-good", "good is good");
	check(smsQualityClass($item[brown sugar cane]) == "sms-q-awesome", "awesome is awesome");
	check(smsQualityClass($item[radio button candy]) == "sms-q-epic", "and EPIC is EPIC");
	// DECENT IS THE ONE THAT GETS NOTHING, because KoL gives it no colour either. A class here
	// would paint the unremarkable middle and say something the game does not.
	check(smsQualityClass($item[crazy little Turkish delight]) == "",
		"decent wears no colour, the way KoL draws it");
	check(smsQualityClass($item[tiny plastic sword]) == "",
		"and a thing with no quality at all wears none");
	// Above EPIC: no candy is, so this is the library's case rather than the page's.
	check(smsQualityClass($item[leftover pasty]) == "sms-q-superepic",
		"super EPIC is not merely EPIC, and gets the prismatic treatment instead");
	check(smsQualityClass($item[bloodstick]) == "sms-q-superepic",
		"and so does super ultra mega turbo EPIC, matched on the ending rather than listed");

	check(smsQualityRank($item[white chocolate chips]) == 1
			&& smsQualityRank($item[crazy little Turkish delight]) == 2
			&& smsQualityRank($item[candy cane]) == 3
			&& smsQualityRank($item[brown sugar cane]) == 4
			&& smsQualityRank($item[radio button candy]) == 5,
		"the ranks run worst to best, so a column sorting on them reads that way");
	check(smsQualityRank($item[tiny plastic sword]) == 0,
		"and no quality is 0, which keeps the 235 candies that have none together at one end");
	// The ranks above EPIC order themselves off the count of words, which is what lets a fifth
	// helping of the adjective arrive without this being edited.
	check(smsQualityRank($item[leftover pasty]) == 6
			&& smsQualityRank($item[tin cup of mulligan stew]) == 7
			&& smsQualityRank($item[Pizza of Legend]) == 8
			&& smsQualityRank($item[bloodstick]) == 9,
		"and the four ranks above EPIC order themselves without being named");

	if (mods_failures == 0) {
		print("sms mods: all checks passed", "green");
	} else {
		print("sms mods: " + mods_failures + " FAILED", "red");
	}
}
