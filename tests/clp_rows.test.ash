// clp_rows.test.ash -- the Summon Clip Art table, against KoLmafia itself.
//
//     call scripts/clp_rows.test.ash
//
// ONE THING ON THAT PAGE IS WRITTEN DOWN RATHER THAN ASKED FOR: the sixty triples of pictures.
// KoLmafia has them all and will not hand them over -- craft_type() answers only the method's name,
// the concoction's param is not bound to ASH, and file_to_array("concoctions.txt") answers with
// nothing at all. So clpCombos() carries them.
//
// WHAT A MISTAKE IN THEM COSTS, which is what shapes this file: nothing is ever sent. The summon is
// create(), and KoLmafia looks the triple up in its own data and posts it. A wrong row here draws
// the wrong little picture beside the right item. So the checks below are not about the pictures
// being right -- they cannot be, from inside KoLmafia -- they are about the SET staying right, and
// about every row being usable.
//
// THE SET IS THE PART THAT ROTS. KoL adds a clip art item, or renames one, and a page carrying
// sixty names is quietly wrong in a way nobody notices: a renamed item is a parse error at least,
// but an ADDED one is simply missing and nothing says so. So the whole item table is scanned for
// KoLmafia's own craft type and the two sets are compared both ways.
//
// It reads KoLmafia's own tables and nothing about the account, and writes nothing at all, so it is
// safe to run inside the KoLmafia that is playing the day.

import "relay/clp_data.ash";

int clp_failures = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		clp_failures = clp_failures + 1;
	}
}

void bad(string what) {
	print("  FAIL " + what, "red");
	clp_failures = clp_failures + 1;
}

// Every row names an item KoLmafia agrees is a clip art summon.
void checkCraftType() {
	int wrong = 0;
	foreach i, combo in clpCombos() {
		if (craft_type(combo.it) != "Summon Clip Art") {
			bad(combo.it + " has craft type [" + craft_type(combo.it)
				+ "], not Summon Clip Art");
			wrong = wrong + 1;
		}
	}
	check(wrong == 0, "all " + count(clpCombos()) + " rows are clip art summons by craft_type");
}

// THE CHECK THIS FILE EXISTS FOR. Scan the whole item table for KoLmafia's own craft type and
// compare both ways, so an item added upstream is a failure here rather than a row nobody has.
//
// THE SCAN IS COUNTED AND THE COUNT IS CHECKED. A scan that silently walked nothing would agree
// with any table at all -- it would find no clip art items, and "none missing from our sixty" would
// pass. So the number of items walked is asserted to be a large one before anything is concluded
// from what it found.
void checkWholeTable() {
	boolean [item] ours;
	foreach i, combo in clpCombos() {
		ours[combo.it] = true;
	}

	boolean [item] theirs;
	int walked = 0;
	foreach it in $items[] {
		walked = walked + 1;
		if (craft_type(it) == "Summon Clip Art") theirs[it] = true;
	}

	check(walked > 5000, "the scan walked the item table (" + walked + " items)");
	if (walked <= 5000) return;

	int missing = 0;
	foreach it in theirs {
		if (!(ours contains it)) {
			bad("KoLmafia summons " + it + " with clip art and clpCombos() has no row for it");
			missing = missing + 1;
		}
	}
	check(missing == 0, "every clip art item KoLmafia knows has a row");

	int extra = 0;
	foreach it in ours {
		if (!(theirs contains it)) {
			bad("clpCombos() has a row for " + it + ", which KoLmafia does not summon");
			extra = extra + 1;
		}
	}
	check(extra == 0, "every row is an item KoLmafia actually summons");

	check(count(ours) == count(theirs), "the two sets are the same size ("
		+ count(ours) + " and " + count(theirs) + ")");
}

// Every picture named is one of the ten, and every one of the ten is used. A typo makes a row whose
// strip shows three broken images, and nothing else on the page would notice.
void checkPictures() {
	boolean [string] known;
	foreach i, pic in clpPictures() {
		known[pic] = true;
	}
	check(count(known) == 10, "there are ten pictures (" + count(known) + ")");

	int strange = 0;
	boolean [string] used;
	foreach i, combo in clpCombos() {
		string [int] three;
		three[0] = combo.a;
		three[1] = combo.b;
		three[2] = combo.c;
		foreach j, pic in three {
			if (!(known contains pic)) {
				bad(combo.it + " is made from [" + pic + "], which is not one of the ten");
				strange = strange + 1;
			}
			used[pic] = true;
		}
	}
	check(strange == 0, "every picture named is one of the ten");
	check(count(used) == count(known), "every one of the ten is used by some row ("
		+ count(used) + ")");
}

// NO TWO ROWS CLAIM THE SAME THREE PICTURES. Order does not matter to the game, so the three are
// compared as a sorted set: two rows claiming the same combination means one of them is wrong, and
// a reader following either would touch the same three pictures and get one answer.
void checkNoDuplicates() {
	string [string] owner;
	int clashes = 0;
	foreach i, combo in clpCombos() {
		string [int] three;
		three[0] = combo.a;
		three[1] = combo.b;
		three[2] = combo.c;
		sort three by value;

		string key = three[0] + "+" + three[1] + "+" + three[2];
		if (owner contains key) {
			bad(combo.it + " and " + owner[key] + " both claim " + key);
			clashes = clashes + 1;
		}
		owner[key] = combo.it.to_string();
	}
	check(clashes == 0, "no two rows claim the same three pictures");
	check(count(owner) == count(clpCombos()), "every row has its own combination ("
		+ count(owner) + ")");
}

// Every row lands in at least one Type tick. A row in none of them is unreachable through that
// filter -- every box ticked and it is still gone -- and the box of hammers, the one row that is
// two things, has to land in both.
void checkKinds() {
	int empty = 0;
	boolean [string] words;
	foreach i, combo in clpCombos() {
		string [int] kinds = clpKinds(combo.it);
		if (count(kinds) == 0) {
			bad(combo.it + " has no type word, so no Type tick can reach it");
			empty = empty + 1;
		}
		foreach j, w in kinds {
			words[w] = true;
		}
	}
	check(empty == 0, "every row has at least one type word");
	check(count(words) > 1, "the rows use more than one type word (" + count(words) + ")");

	// Named rather than counted, because this is the row the two-word case was written for.
	check(count(clpKinds($item[box of hammers])) == 2,
		"the box of hammers is both a combat item and a usable");
}

// The summons-left number is KoLmafia's own, and the page leans on it being a small count rather
// than a per-day maximum. Checked for range rather than value, since the right answer depends on
// the day: anything outside 0..3 means the field is not what the page thinks it is.
void checkSummonsLeft() {
	int left = clpSummonsLeft();
	check(left >= 0 && left <= 3, "summons left is within 0..3 (" + left + ")");
}

void main() {
	print("clp rows");
	checkCraftType();
	checkWholeTable();
	checkPictures();
	checkNoDuplicates();
	checkKinds();
	checkSummonsLeft();

	if (clp_failures == 0) {
		print("clp rows: all checks passed", "green");
	} else {
		print("clp rows: " + clp_failures + " FAILED", "red");
	}
}
