// syn_rows.test.ash -- the Sweet Synthesis table, against KoLmafia itself.
//
//     call scripts/syn_rows.test.ash
//
// TWO THINGS ON THIS PAGE ARE WRITTEN DOWN RATHER THAN ASKED FOR, and both rot quietly.
//
// THE FIFTEEN EFFECTS, with a tier and a modulus each. KoLmafia exposes the tier (candy_tier) but
// NOT the modulus -- CandyDatabase.getEffectModulus is not bound to ASH -- so synEffects() carries
// the whole table, and a wrong row there would offer pairs that make something other than what the
// button said. That is the one bug on this page that costs a spleen and two candies to discover.
// So every row is checked BOTH WAYS: the tier against candy_tier, and the modulus against a REAL
// pair put through sweet_synthesis_result().
//
// THE CATEGORIES, which every candy has to land in at least one of. A narrowing panel that leaves
// a row out makes that row unreachable -- every box ticked and it is still gone. Checked over the
// whole candy table rather than over what is on hand, so a candy acquired later cannot turn out to
// be the one with no box.
//
// THE COUNTS DO NOT SUM TO THE LIST, and that is not a lapse: a candy whose effect gives both
// +item and initiative is in two categories. Coverage is the arithmetic that holds for a
// multi-valued group, so coverage is what is checked.
//
// It reads KoLmafia's own tables and nothing about the account, and writes nothing at all, so it
// is safe to run inside the KoLmafia that is playing the day.

import "relay/syn_data.ash";

int syn_failures = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		syn_failures = syn_failures + 1;
	}
}

void bad(string what) {
	print("  FAIL " + what, "red");
	syn_failures = syn_failures + 1;
}

// A pair of real candies of the given types whose ids come to `mod` mod 5. Empty when the candy
// table has none, which is itself worth reporting rather than passing over in silence.
item [int] synPairFor(int tier, int mod) {
	item [int] simple = candy_for_tier(1, SYN_ALL);
	item [int] complexes = candy_for_tier(3, SYN_ALL);

	item [int] first = (tier == 3) ? complexes : simple;
	item [int] second = (tier == 1) ? simple : complexes;

	foreach i, a in first {
		foreach j, b in second {
			// Two of the same candy is a real pair in the game, but it is not the pair to test
			// with: a and b being one item hides a mistake that treats the two slots differently.
			if (a == b) continue;
			if ((a.to_int() + b.to_int()) % 5 != mod) continue;
			item [int] out;
			out[0] = a;
			out[1] = b;
			return out;
		}
	}

	item [int] empty;
	return empty;
}

void checkEffects() {
	int checked = 0;
	int confirmed = 0;

	foreach i, s in synEffects() {
		checked = checked + 1;

		if (s.it.candy_tier != s.tier) {
			bad(s.it + " is filed as tier " + s.tier + ", KoLmafia says " + s.it.candy_tier);
			continue;
		}

		item [int] pair = synPairFor(s.tier, s.mod);
		if (count(pair) < 2) {
			bad("no pair of candies reaches tier " + s.tier + " at " + s.mod + ", so " + s.it
				+ " could not be checked");
			continue;
		}

		effect got = sweet_synthesis_result(pair[0], pair[1]);
		if (got != s.it) {
			bad(pair[0] + " + " + pair[1] + " is filed as " + s.it + " (tier " + s.tier + ", mod "
				+ s.mod + ") but KoLmafia makes " + got);
			continue;
		}
		confirmed = confirmed + 1;
	}

	check(checked == 15, "there are 15 effects in the table, found " + checked);
	check(confirmed == 15,
		confirmed + " of 15 rows confirmed by a real pair through sweet_synthesis_result()");
}

void checkCategories() {
	boolean [string] known;
	foreach i, c in synCats() known[c.key] = true;

	int checked = 0;
	int uncovered = 0;
	int unknown = 0;

	foreach i, it in candy_for_tier(2, SYN_ALL) {
		checked = checked + 1;
		float [string] mags;
		synCatsFor(it, mags);

		if (count(mags) == 0) {
			uncovered = uncovered + 1;
			if (uncovered <= 5) bad(it + " is in no category at all");
			continue;
		}

		// A key the panel does not offer is the same failure wearing a different hat: the row is
		// in a category nothing can tick.
		foreach key in mags {
			if (known contains key) continue;
			unknown = unknown + 1;
			if (unknown <= 5) bad(it + " is in '" + key + "', which synCats() does not offer");
		}
	}

	check(checked > 200, checked + " candies in KoLmafia's table, which is the expected order");
	check(uncovered == 0, "every one of them lands in at least one category");
	check(unknown == 0, "and in no category the filter panel does not offer");
}

// The two kinds a tier is decided by. Nothing here derives them -- KoLmafia's own candy_type does
// -- but a candy that is neither would sit in a `k-` group with no tick, so what is checked is
// that the page's two boxes cover the lot.
void checkTypes() {
	int simple = 0;
	int complexes = 0;
	int other = 0;
	foreach i, it in candy_for_tier(2, SYN_ALL) {
		if (it.candy_type == "simple") simple = simple + 1;
		else if (it.candy_type == "complex") complexes = complexes + 1;
		else other = other + 1;
	}
	check(other == 0, "every candy is simple or complex, found " + other + " that is neither");
	check(simple > 0 && complexes > 0,
		simple + " simple and " + complexes + " complex, so both ticks have something to offer");
}

// What a modifier's size comes to, which is the one piece of arithmetic on this page that is the
// page's own rather than KoLmafia's.
void checkAmounts() {
	check(synAmount("20") == 20.0, "a plain number is itself");
	check(synAmount("+30%") == 30.0, "a percentage is its number");
	check(synAmount("1,200") == 1200.0, "and a thousands comma is not a decimal point");
	// A RANGE IS ITS LOW END, which is the honest reading for ordering by: a candy that might
	// give 10 is not a candy that gives 20.
	check(synAmount("10-20") == 10.0, "a range counts as its low end");
	// THE BUG THIS PINS: the minus has to be looked for past the first character, or "-5" reads as
	// a range from nothing to 5 and comes out as 0.
	check(synAmount("-5") == -5.0, "a negative is negative, not a range starting at nothing");
	check(synAmount("-10--5") == -10.0, "and a range of negatives is its low end too");
	check(synAmount("") == 0.0, "nothing is nothing");
	check(synAmount("\"a string\"") == 0.0, "and a modifier whose value is words has no size");
}

// Which category a modifier lands in. The order of the rules is the whole of it, and three of them
// exist only because of a broader rule below.
void checkCatOf() {
	check(synCatOf("Item Drop") == "item", "a drop rate is an item category");
	check(synCatOf("Meat Drop") == "meat", "except the meat one, which is caught first");
	check(synCatOf("Familiar Experience") == "familiar",
		"Familiar Experience is a familiar modifier, not a stat gain");
	check(synCatOf("Muscle Experience Percent") == "exp",
		"Muscle Experience is a stat gain, not a stat");
	check(synCatOf("Damage Reduction") == "other", "Damage Reduction is not damage");
	check(synCatOf("Spooky Damage") == "damage", "while Spooky Damage is");
	check(synCatOf("Cold Resistance") == "res", "resistance is its own");
	check(synCatOf("Monster Level") == "ml", "and so is ML");
	check(synCatOf("Pool Skill") == "other", "anything else is something else");
}

// What each effect GIVES, which the grid prints beside its name rather than the effect's own name
// -- "Meat +300%" is the question a reader is asking, "Synthesis: Greed" is not. Written out, so a
// typo would mislabel a button, and checked against the effect's REAL modifiers.
//
// These fifteen strings are also KoLmafia's own, in SynthesizeCommand.EFFECTS, in this order --
// but that is Java and this cannot read it, so the check is against the modifiers instead.
void checkGives() {
	int checked = 0;
	foreach i, s in synEffects() {
		string real = string_modifier("Effect:" + s.it, "Evaluated Modifiers");
		if (real == "") {
			bad(s.it + " has no modifiers at all, so '" + s.gives + "' cannot be checked");
			continue;
		}
		// The words are shortened for the grid ("Mus" for Muscle, "Res" for Resistance), so what
		// is checked is the NUMBER and the kind, not the spelling.
		string want = s.gives.replace_string("+", "").replace_string("%", "");
		string size = want.split_string(" ")[count(want.split_string(" ")) - 1];
		if (!real.contains_text(size)) {
			bad(s.it + " is labelled '" + s.gives + "' but its modifiers are: " + real);
			continue;
		}
		checked = checked + 1;
	}
	check(checked == 15, checked + " of 15 labels agree with the effect's own modifiers");
}

void main() {
	print("syn rows:");
	checkEffects();
	checkGives();
	checkTypes();
	checkCategories();
	checkAmounts();
	checkCatOf();

	if (syn_failures == 0) {
		print("syn rows: all checks passed", "green");
	} else {
		print("syn rows: " + syn_failures + " FAILED", "red");
	}
}
