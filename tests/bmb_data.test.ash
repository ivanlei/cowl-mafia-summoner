// Checks the three things Burgle my Beagle decides for itself: whether a cat could ever take a
// drop, which doubts a row rests on, and what a day's cat-burglar charge is worth in heists.
//
// Every fixture is hand-built here -- no saved page, no captured relay response. Run it from
// KoLmafia's CLI:
//
//     call scripts/bmb_data.test.ash
//
// It reads KoLmafia's own item and monster data and writes nothing, so it is safe to run inside
// the KoLmafia that is playing the day. That is also why the heist count is tested through
// bmbHeistsFromCharge rather than by setting _catBurglarCharge.

import "relay/bmb_data.ash";

int bmb_failures = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		bmb_failures = bmb_failures + 1;
	}
}

// A monster and a drop, hand-built. Only the fields the two rules read are set: a record ASH
// hands back is zeroed, so everything else is false, empty or nought, which is what an ordinary
// monster and an ordinary drop look like to both of them.
smsMon fixtureMon(boolean boss, boolean ultraRare) {
	smsMon m;
	m.boss = boss;
	m.ultraRare = ultraRare;
	return m;
}

smsDrop fixtureDrop(item thing, string flag) {
	smsDrop d;
	d.thing = thing;
	d.flag = flag;
	d.rate = 10.0;
	return d;
}

void main() {
	item plain = $item[seal-clubbing club];
	// KoLmafia says quest=true for this one, and the wiki names it as the one quest item a heist
	// is known to take: "most quest items cannot be stolen (notable exception: filthworm scent
	// glands)". Both halves matter -- it is why the quest rule is a tick rather than an
	// exclusion, and why the page says "most" in the tick's own words.
	item questy = $item[filthworm hatchling scent gland];

	smsMon ordinary = fixtureMon(false, false);
	smsMon boss = fixtureMon(true, false);
	smsMon rare = fixtureMon(false, true);

	check(questy.quest, "KoLmafia still flags a filthworm scent gland as a quest item");
	check(!plain.quest, "and an ordinary drop as not one");

	// --- what is on the page at all -----------------------------------------------------------

	// Two exclusions, and the wiki states both outright, which is why neither gets a tick: a
	// boss's drop cannot be heisted, and an accordion steal is not a drop a cat reaches.
	check(bmbCanEverTake(ordinary, fixtureDrop(plain, "")),
		"an ordinary drop of an ordinary monster can be taken");
	check(!bmbCanEverTake(boss, fixtureDrop(plain, "")),
		"a boss's drop never can, whatever the ticks say");
	check(!bmbCanEverTake(ordinary, fixtureDrop(plain, "a")),
		"nor can an accordion steal");
	// The four the wiki leaves open are rows WITH A DOUBT, never rows left out: leaving one out
	// would be the page deciding a question it cannot answer.
	check(bmbCanEverTake(ordinary, fixtureDrop(plain, "c"))
		&& bmbCanEverTake(ordinary, fixtureDrop(plain, "n"))
		&& bmbCanEverTake(ordinary, fixtureDrop(plain, "f"))
		&& bmbCanEverTake(ordinary, fixtureDrop(plain, "p"))
		&& bmbCanEverTake(rare, fixtureDrop(plain, ""))
		&& bmbCanEverTake(ordinary, fixtureDrop(questy, "")),
		"every rule the wiki leaves open is a row with a doubt, not a row left out");

	// --- which doubts a row rests on ------------------------------------------------------------

	check(bmbDoubts(ordinary, fixtureDrop(plain, "")) == "",
		"an ordinary drop rests on nothing, got '"
			+ bmbDoubts(ordinary, fixtureDrop(plain, "")) + "'");
	check(bmbDoubts(ordinary, fixtureDrop(plain, "f")) == "hr-fixed",
		"a fixed-rate drop says hr-fixed, got "
			+ bmbDoubts(ordinary, fixtureDrop(plain, "f")));
	check(bmbDoubts(ordinary, fixtureDrop(plain, "p")) == "hr-pp",
		"a pickpocket-only drop says hr-pp");
	check(bmbDoubts(ordinary, fixtureDrop(plain, "c")) == "hr-cond",
		"a conditional drop says hr-cond");
	check(bmbDoubts(ordinary, fixtureDrop(plain, "n")) == "hr-nopp",
		"a drop that cannot be pickpocketed says hr-nopp");
	check(bmbDoubts(ordinary, fixtureDrop(questy, "")) == "hr-quest",
		"a quest item says hr-quest, got "
			+ bmbDoubts(ordinary, fixtureDrop(questy, "")));
	check(bmbDoubts(rare, fixtureDrop(plain, "")) == "hr-ultrarare",
		"an ultra-rare monster says hr-ultrarare");
	// Both, and bmb.js then needs BOTH ticks before it will show the row -- which is the reason
	// the doubts are a list rather than one word. The separator is one space, because the script
	// splits on exactly that.
	check(bmbDoubts(ordinary, fixtureDrop(questy, "p")) == "hr-pp hr-quest",
		"a pickpocket-only quest item says both, space-separated, got "
			+ bmbDoubts(ordinary, fixtureDrop(questy, "p")));
	check(bmbDoubts(rare, fixtureDrop(questy, "f")) == "hr-fixed hr-quest hr-ultrarare",
		"and three of them come out in one string, got "
			+ bmbDoubts(rare, fixtureDrop(questy, "f")));
	// No leading or trailing space: data-h is read with split(' '), and an empty piece would ask
	// bmb.js for a tick called hr-, which nothing ticks, which would hide the row.
	check(!bmbDoubts(rare, fixtureDrop(questy, "f")).starts_with(" ")
		&& !bmbDoubts(rare, fixtureDrop(questy, "f")).ends_with(" "),
		"and with no space at either end");

	// --- the ultra-rare flag off KoLmafia's own attribute string -----------------------------

	// smsCatalogue reads this with a padded match rather than a bare substring. Both of these
	// monsters are real and their attribute strings are KoLmafia's, so the day an attribute is
	// added that merely contains the word, this is what notices.
	check((" " + $monster[infinite meat bug].attributes + " ").contains_text(" ULTRARARE "),
		"KoLmafia still marks the infinite meat bug ULTRARARE");
	check(!(" " + $monster[beanbat].attributes + " ").contains_text(" ULTRARARE "),
		"and does not mark a beanbat");
	// The reason the ticks are separate: an ultra-rare is not a boss, so the boss exclusion does
	// not quietly cover it and the page really does have to decide.
	check(!$monster[infinite meat bug].boss, "an ultra-rare is not a boss");
	check($monster[Naughty Sorceress].boss, "a boss is");

	// --- a day's charge, in heists -------------------------------------------------------------

	// 10 wins for the first and double for each after it: 10, 30, 70, 150, 310, 630 all told.
	check(bmbHeistsFromCharge(0) == 0, "no wins, no heists");
	check(bmbHeistsFromCharge(9) == 0, "nine wins is still none");
	check(bmbHeistsFromCharge(10) == 1, "ten wins is one");
	check(bmbHeistsFromCharge(29) == 1, "twenty-nine is still one");
	check(bmbHeistsFromCharge(30) == 2, "thirty is two");
	check(bmbHeistsFromCharge(69) == 2, "sixty-nine is still two");
	check(bmbHeistsFromCharge(70) == 3, "seventy is three");
	check(bmbHeistsFromCharge(150) == 4, "a hundred and fifty is four");
	check(bmbHeistsFromCharge(629) == 5, "and it takes 630 to reach six");
	check(bmbHeistsFromCharge(630) == 6, "which it does");

	// --- the table's shape --------------------------------------------------------------------

	// A monster with nothing takeable gets no entry at all, so a row's monAt can never point at
	// a monster the page did not write out.
	smsMon [int] all;
	smsMon nothing = fixtureMon(true, false);
	nothing.name = "all boss";
	nothing.drops[0] = fixtureDrop(plain, "");
	smsMon two = fixtureMon(false, false);
	two.name = "two takeable";
	two.drops[0] = fixtureDrop(plain, "");
	two.drops[1] = fixtureDrop(plain, "a");
	two.drops[2] = fixtureDrop(questy, "f");
	all[0] = nothing;
	all[1] = two;

	bmbTable t = bmbBuild(all);
	check(count(t.mons) == 1, "the monster with nothing takeable gets no entry, got "
		+ count(t.mons));
	check(count(t.rows) == 2, "and the other contributes two rows, not three, got "
		+ count(t.rows));
	boolean pointed = true;
	foreach i, row in t.rows {
		if (!(t.mons contains row.monAt)) pointed = false;
	}
	check(pointed, "every row points at a monster the table holds");
	check(t.rows[1].doubts == "hr-fixed hr-quest",
		"and carries the doubts bmbDoubts worked out, got " + t.rows[1].doubts);

	if (bmb_failures == 0) {
		print("bmb_data: all checks passed", "green");
	} else {
		print("bmb_data: " + bmb_failures + " check(s) FAILED", "red");
	}
}
