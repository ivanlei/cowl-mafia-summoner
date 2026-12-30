// What Meowster Thief knows that Summon my Summoner does not: which of a monster's drops a Cat
// Burglar could actually steal, and how sure we are about each answer.
//
// Everything else -- the monsters, their drops, both price sources, the multidrop counts, the
// zone tree -- comes from sms_data.ash, which both pages share. This file adds the heist rules
// and nothing more, so a drop cannot be priced one way on one page and another way on the other.
//
// THE PAGE IS READ-ONLY, like its sibling. Nothing here performs a heist, reads the heist list
// off the game, or spends anything. KoLmafia has `heist_targets()` and a `heist` command, and
// both are requests to KoL that only ever cover your last three monsters -- no use at all for a
// table of 1,674 of them, and not something a page should be doing while you look at it.

import "relay/sms_data.ash";

// --- what the page remembers -------------------------------------------------------------------
//
// Named preferences, one per control, for the reasons sms_data.ash gives at the same place: a
// preference follows the character rather than the browser, and it is a thing a person can read
// and change in KoLmafia itself. The five take- ticks get a preference EACH
// rather than one string holding all five: a tick is then something you can read in a settings
// file, set from the CLI and script around, which a blob of tokens is not.
string MT_PREF_HEAD = "mtHeaderOpen";
string MT_PREF_FILTERS = "mtFiltersOpen";
string MT_PREF_DROPS = "mtDropsOpen";
string MT_PREF_TICKS = "mtFilterTicks";
string MT_PREF_ITEM = "mtItemBonus";
string MT_PREF_HEISTS = "mtHeists";
string MT_PREF_SOURCE = "mtPriceSource";
string MT_PREF_FIXED = "mtTakeFixed";
string MT_PREF_PP = "mtTakePickpocket";
string MT_PREF_QUEST = "mtTakeQuest";
string MT_PREF_NOPP = "mtTakeNoPickpocket";
string MT_PREF_UR = "mtTakeUltraRare";

// A tick whose default is not false.
//
// Three of the five start ticked and two start unticked, so "unset" cannot mean one thing for
// all of them -- and get_property answers "" for a preference nobody has ever set, which to the
// == "true" test every other tick on this project uses reads as off. Three ticks that quietly
// started off would make the page open on its dullest possible answer and say nothing about why.
boolean mtTake(string pref, boolean byDefault) {
	string was = get_property(pref);
	if (was == "") return byDefault;
	return was == "true";
}

// --- what a cat can take -------------------------------------------------------------------------
//
// The rules are the wiki's (A Heist!), checked against KoLmafia's own drop flags. Two kinds:
//
//   SETTLED -- the drop is never a row and there is no tick:
//     * a boss's drops ("Drops from bosses cannot be stolen, such as the Chest of the
//       Bonerdagon"). KoLmafia's BOSS attribute.
//     * an Accordion Thief's steal (flag `a`), which is not a drop at all.
//     * a conditional drop (flag `c`). "Conditional drops cannot be stolen", taking the
//       wiki's sentence at its word (settled 2026-12-30). This was a tick for a
//       while, on the strength of the wiki's own next clause about modern conditionals that
//       can be stolen while their condition is met; the page cannot see whether yours is,
//       the usual case is that the quest is shut and the drop is not there at all, and a
//       tick that is wrong whichever way it is set is worse than no row.
//
//   IN DOUBT -- each gets a tick of its own, and a row that leans on one says which. The page
//   is a guess about every one of these and should look like one.
//
// A row can lean on two at once (a quest item that is also pickpocket-only), which is why this
// answers a LIST of tokens rather than one verdict, and why the script ANDs them: a drop needs
// every doubt it rests on to be ticked before it is shown. That is the opposite of the filter
// rule the places and routes use, and the reason the two live in different attributes --
// see data-h in relay_Meowster_Thief.ash.

// Could a cat EVER take this, on any setting of the ticks? False means no row at all.
boolean mtCanEverTake(smsMon mon, smsDrop d) {
	if (mon.boss) return false;
	if (d.flag == "a") return false;
	if (d.flag == "c") return false;
	return true;
}

// The doubts a drop leans on, as space-separated tokens, "" for a drop nothing is unsure about.
//
// The order is the order the ticks are drawn in, so a row's markers and the box above it read
// down in the same sequence.
string mtDoubts(smsMon mon, smsDrop d) {
	buffer t;
	// Flag `f` is mafia's "no modifiers": the 0.1%-0.33% rare gear drops. BOTH sources say these
	// should be heistable -- the wiki excludes conditional, quest, boss and the Sea and not
	// these, and Hugs and Kisses (which the wiki says heisting is a superset of) explicitly
	// ignores the drop rate. The doubt is circumstantial: if a 20,000,000 Meat sardine can key
	// could be had for one heist, the wiki's collection leaderboards would not top out at 11.
	if (d.flag == "f") t.append(" hr-fixed");
	// Pickpocket-only. "Any item that can be taken with Hugs and Kisses! can be heisted" is a
	// one-way rule, and Hugs and Kisses explicitly does NOT work on these -- so the wiki rules
	// them neither in nor out.
	if (d.flag == "p") t.append(" hr-pp");
	// "Most quest items cannot be stolen (notable exception: filthworm scent glands)". A near
	// fit rather than the rule, which is exactly what a tick is for; mafia's own quest flag is
	// the closest thing a script has to it.
	if (d.thing.quest) t.append(" hr-quest");
	// Mafia's `n`, which is how the Sea's monsters are written -- and the wiki's reason for
	// leaving them out is that "nearly everything from the sea is impervious to pickpocketing".
	// Nearly. Starts off.
	if (d.flag == "n") t.append(" hr-nopp");
	// Not a property of the drop at all, but of the monster, and in the same box because it is
	// the same kind of statement: we do not know, and the answer is worth a lot of Meat. Starts
	// off, because a 610,000,000 Meat incredibly dense meat gem for one heist is the least
	// believable row this page could draw.
	if (mon.ultraRare) t.append(" hr-ultrarare");
	if (t.length() == 0) return "";
	return t.to_string().substring(1, t.length());
}

// --- the table ------------------------------------------------------------------------------------

// One row is one DROP, which is the whole shape of this page.
//
// A heist takes one named item off a list; it does not roll a drop table, and it does not use up
// the monster, so the decision in front of a reader is "which item" and not "which monster".
// Summon my Summoner's rows are monsters because its question is what a batch of kills is worth.
record mtRow {
	int monAt;      // index into the table's own monster list, NOT into smsCatalogue's
	smsDrop drop;
	string doubts;  // mtDoubts, so the script need not re-derive it per draw
};

// The monsters that have at least one takeable drop, and every such drop as a row.
//
// Two lists rather than one, and the rows carry an index rather than a copy: a monster's facts
// are its picture, phylum, element, four numbers, zones, places and routes, and there are 4,659
// rows across 1,674 monsters. Writing those facts into every row would be the same monster
// spelt out two or three times over, which is the one payload mistake a page with this many rows
// can actually make. The panel joins the two on click.
record mtTable {
	smsMon [int] mons;
	mtRow [int] rows;
};

mtTable mtBuild(smsMon [int] all) {
	mtTable t;
	foreach i, mon in all {
		// Not "has drops": a monster whose every drop is an accordion steal, or any boss at
		// all, has nothing a cat could take and would be a row of dashes with no tick that
		// brings it back.
		boolean any = false;
		foreach j, d in mon.drops {
			if (mtCanEverTake(mon, d)) any = true;
		}
		if (!any) continue;

		int at = count(t.mons);
		t.mons[at] = mon;
		foreach j, d in mon.drops {
			if (!mtCanEverTake(mon, d)) continue;
			t.rows[count(t.rows)] = new mtRow(at, d, mtDoubts(mon, d));
		}
	}
	return t;
}

// --- how many heists you have ----------------------------------------------------------------------

// KoLmafia's own bookkeeping, not a reading of the game.
//
// Three preferences hold it between them. `catBurglarBankHeists` is what carried over from
// previous days -- heists bank, only the PROGRESS towards the next one resets at rollover --
// and KoLmafia tops it up at rollover from the other two (KoLmafia.java, "Unused cat burglar
// heists carry over"). Mid-day the two have not been folded in yet, so today's earned has to be
// worked out here the same way: the first heist costs 10 wins and each one after it doubles.
//
// Said on the page as "KoLmafia says you have N", with the figure in an input the reader can
// type over, because this is arithmetic on mafia's counters rather than the game's own answer --
// and the only thing that could confirm it is a request this page does not make.
// The doubling, split from the preference reading so that a test can state what 10, 30 and 70
// wins are worth without writing to a preference. Writing `_catBurglarCharge` in a test is not a
// test -- it is the day's own progress, and the test would be run inside the KoLmafia that is
// playing the day.
int mtHeistsFromCharge(int charge) {
	int left = charge;
	int cost = 10;
	int earned = 0;
	while (left >= cost) {
		earned = earned + 1;
		left = left - cost;
		cost = cost * 2;
	}
	return earned;
}

int mtHeistsInHand() {
	int have = get_property("catBurglarBankHeists").to_int()
		+ mtHeistsFromCharge(get_property("_catBurglarCharge").to_int())
		- get_property("_catBurglarHeistsComplete").to_int();
	return have > 0 ? have : 0;
}
