// Checks the three things Meowster Thief decides for itself: whether a cat could ever take a
// drop, which doubts a row rests on, and what a day's cat-burglar charge is worth in heists.
//
// Every fixture is hand-built here -- no saved page, no captured relay response. Run it from
// KoLmafia's CLI:
//
//     call scripts/mt_data.test.ash
//
// It reads KoLmafia's own item and monster data and writes nothing, so it is safe to run inside
// the KoLmafia that is playing the day. That is also why the heist count is tested through
// mtHeistsFromCharge rather than by setting _catBurglarCharge.

import "relay/mt_data.ash";

int mt_failures = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		mt_failures = mt_failures + 1;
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

// A real monster out of KoLmafia's own data, for the reachability rule -- which reads the
// monster's attributes and its id, so a zeroed record cannot stand in for one.
smsMon fixtureReal(monster m) {
	smsMon row;
	row.mon = m;
	row.id = m.id;
	row.name = m.name;
	return row;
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

	// Three exclusions, none of which gets a tick: a boss's drop cannot be heisted, an
	// accordion steal is not a drop a cat reaches, and a conditional drop cannot be stolen
	// (settled 2026-12-30 -- the wiki's sentence taken at its word).
	check(mtCanEverTake(ordinary, fixtureDrop(plain, "")),
		"an ordinary drop of an ordinary monster can be taken");
	check(!mtCanEverTake(boss, fixtureDrop(plain, "")),
		"a boss's drop never can, whatever the ticks say");
	check(!mtCanEverTake(ordinary, fixtureDrop(plain, "a")),
		"nor can an accordion steal");
	check(!mtCanEverTake(ordinary, fixtureDrop(plain, "c")),
		"nor can a conditional drop");
	// And a monster whose every takeable drop was conditional is no longer a monster at all:
	// mtBuild drops one with nothing left, the same as it drops a boss.
	check(!mtCanEverTake(boss, fixtureDrop(plain, "c")),
		"a boss's conditional drop is excluded twice over");
	// The three the wiki leaves open are rows WITH A DOUBT, never rows left out: leaving one out
	// would be the page deciding a question it cannot answer.
	check(mtCanEverTake(ordinary, fixtureDrop(plain, "n"))
		&& mtCanEverTake(ordinary, fixtureDrop(plain, "f"))
		&& mtCanEverTake(ordinary, fixtureDrop(plain, "p"))
		&& mtCanEverTake(rare, fixtureDrop(plain, ""))
		&& mtCanEverTake(ordinary, fixtureDrop(questy, "")),
		"every rule the wiki leaves open is a row with a doubt, not a row left out");

	// --- which doubts a row rests on ------------------------------------------------------------

	check(mtDoubts(ordinary, fixtureDrop(plain, "")) == "",
		"an ordinary drop rests on nothing, got '"
			+ mtDoubts(ordinary, fixtureDrop(plain, "")) + "'");
	check(mtDoubts(ordinary, fixtureDrop(plain, "f")) == "hr-fixed",
		"a fixed-rate drop says hr-fixed, got "
			+ mtDoubts(ordinary, fixtureDrop(plain, "f")));
	check(mtDoubts(ordinary, fixtureDrop(plain, "p")) == "hr-pp",
		"a pickpocket-only drop says hr-pp");
	check(mtDoubts(ordinary, fixtureDrop(plain, "n")) == "hr-nopp",
		"a drop that cannot be pickpocketed says hr-nopp");
	check(mtDoubts(ordinary, fixtureDrop(questy, "")) == "hr-quest",
		"a quest item says hr-quest, got "
			+ mtDoubts(ordinary, fixtureDrop(questy, "")));
	check(mtDoubts(rare, fixtureDrop(plain, "")) == "hr-ultrarare",
		"an ultra-rare monster says hr-ultrarare");
	// Both, and mt.js then needs BOTH ticks before it will show the row -- which is the reason
	// the doubts are a list rather than one word. The separator is one space, because the script
	// splits on exactly that.
	check(mtDoubts(ordinary, fixtureDrop(questy, "p")) == "hr-pp hr-quest",
		"a pickpocket-only quest item says both, space-separated, got "
			+ mtDoubts(ordinary, fixtureDrop(questy, "p")));
	check(mtDoubts(rare, fixtureDrop(questy, "f")) == "hr-fixed hr-quest hr-ultrarare",
		"and three of them come out in one string, got "
			+ mtDoubts(rare, fixtureDrop(questy, "f")));
	// No leading or trailing space: data-h is read with split(' '), and an empty piece would ask
	// mt.js for a tick called hr-, which nothing ticks, which would hide the row.
	check(!mtDoubts(rare, fixtureDrop(questy, "f")).starts_with(" ")
		&& !mtDoubts(rare, fixtureDrop(questy, "f")).ends_with(" "),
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
	check(mtHeistsFromCharge(0) == 0, "no wins, no heists");
	check(mtHeistsFromCharge(9) == 0, "nine wins is still none");
	check(mtHeistsFromCharge(10) == 1, "ten wins is one");
	check(mtHeistsFromCharge(29) == 1, "twenty-nine is still one");
	check(mtHeistsFromCharge(30) == 2, "thirty is two");
	check(mtHeistsFromCharge(69) == 2, "sixty-nine is still two");
	check(mtHeistsFromCharge(70) == 3, "seventy is three");
	check(mtHeistsFromCharge(150) == 4, "a hundred and fifty is four");
	check(mtHeistsFromCharge(629) == 5, "and it takes 630 to reach six");
	check(mtHeistsFromCharge(630) == 6, "which it does");

	// --- a monster you can never meet ---------------------------------------------------------

	// The three facts mtGone stands on, pinned against mafia's data rather than assumed: if KoL
	// ever gives Crimbomega a Manuel entry, or mafia starts marking BRICKO monsters NOMANUEL,
	// the rule changes meaning and these two fail rather than the page quietly going wrong.
	check(contains_text($monster[Crimbomega].attributes, "NOMANUEL"),
		"KoLmafia still marks Crimbomega NOMANUEL");
	check(!contains_text($monster[BRICKO elephant].attributes, "NOMANUEL"),
		"and does not mark a BRICKO monster, which an item summons");

	smsMon gone = fixtureReal($monster[Crimbomega]);
	check(mtGone(gone, false),
		"Crimbomega, named by no location and reached by nothing, leaves the page");
	check(!mtGone(gone, true),
		"but one location naming it is enough to keep it");
	smsMon goneButCopyable = fixtureReal($monster[Crimbomega]);
	goneButCopyable.copyable = true;
	check(!mtGone(goneButCopyable, false),
		"and so is a summon route, which is the half Summon my Summoner answers");
	smsMon goneButMimic = fixtureReal($monster[Crimbomega]);
	goneButMimic.canMimic = true;
	check(!mtGone(goneButMimic, false),
		"a DNA bank sample included, which can only ever keep one");

	// No location names a BRICKO monster either -- an item summons it -- so NOMANUEL is the
	// only thing standing between it and the hidden pile.
	check(!mtGone(fixtureReal($monster[BRICKO elephant]), false),
		"a BRICKO monster stays, on NOMANUEL alone");

	// The four the three facts get wrong. Three Halloween wanderers and one item summon, each
	// kept by id -- names repeat in this data (there are seven Jerry Bradfords) and ids do not.
	check(mtStillReached(1651) && mtStillReached(1652) && mtStillReached(1653),
		"the three Halloween wanderers are named exceptions");
	check(mtStillReached(2012), "and so is the eldritch horror");
	check(!mtStillReached($monster[Crimbomega].id),
		"Crimbomega is not");
	check(!mtGone(fixtureReal($monster[giant pumpkin-head]), false),
		"so a Halloween wanderer stays on the page");
	check(!mtGone(fixtureReal($monster[Sssshhsssblllrrggghsssssggggrrgglsssshhssslblgl]), false),
		"and so does the eldritch horror");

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

	mtTable t = mtBuild(all);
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
		"and carries the doubts mtDoubts worked out, got " + t.rows[1].doubts);

	// And a monster nothing reaches is dropped whole, drops and all -- the same silence a boss
	// gets, for a different reason.
	smsMon [int] withGone;
	smsMon crimbo = fixtureReal($monster[Crimbomega]);
	crimbo.drops[0] = fixtureDrop(plain, "");
	withGone[0] = crimbo;
	withGone[1] = two;
	mtTable g = mtBuild(withGone);
	boolean heldCrimbo = false;
	foreach i, m in g.mons {
		if (m.id == $monster[Crimbomega].id) heldCrimbo = true;
	}
	check(!heldCrimbo, "mtBuild writes out no Crimbomega");
	check(count(g.mons) == 1 && count(g.rows) == 2,
		"and the reachable monster beside it is untouched, got " + count(g.mons) + " monsters, "
		+ count(g.rows) + " rows");

	if (mt_failures == 0) {
		print("mt_data: all checks passed", "green");
	} else {
		print("mt_data: " + mt_failures + " check(s) FAILED", "red");
	}
}
