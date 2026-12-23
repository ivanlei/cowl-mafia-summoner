// What the busking page's arithmetic stands on, and what it reads out of
// KoLmafia's modifier strings.
//
// Run it from KoLmafia's CLI:
//
//     call scripts/bsk_outfit.test.ash
//
// WHAT IT IS FOR. The page answers "if I had this outfit on, what would the
// busks be" by adding three numbers and asking beret_busking_effects(). There
// is no search and no ranking in that, so there is nothing to go subtly wrong
// except the three numbers -- and a wrong P does not look wrong. It looks like
// a busk. You would read a perfectly plausible list of effects for an outfit
// that gives a different one.
//
// WHAT IS NOT PINNED HERE is the draw itself. beret_busking_effects() is
// KoLmafia's, and a test of it would be a test of KoLmafia.
//
// TWO HALVES, AND ONLY ONE RUNS WITHOUT A LOGIN. The arithmetic and the
// modifier reading are pure and run anywhere. The lists of pieces come from
// your inventory, your closet and a read of your display case, so they need a
// logged-in client -- those checks say they were skipped rather than passing
// silently on an empty answer, which is the failure mode that matters: an empty
// list makes every claim about it true.

import "relay/bsk_relay.ash";

int bsk_failures = 0;
int bsk_skipped = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		bsk_failures = bsk_failures + 1;
	}
}

void skip(string what) {
	print("  skip " + what + " (needs a logged-in client)");
	bsk_skipped = bsk_skipped + 1;
}

// --- The sum ----------------------------------------------------------------

// HAND-WRITTEN RATHER THAN DERIVED, because a table computed the way the code
// computes it would agree with broken code. From KoLmafia's BeretManager:
//
//     P = hat * (1+tao) + pants * (1+tao+hammertime) + shirt
//
// tao is 1 with Tao of the Terrapin, hammertime is 3 while Hammertime is up. So
// the pants multiplier is 4 with one of them and FIVE with both -- which is why
// a page saying "pants count quadruple" is right only for a character without
// the Tao.
void checkPower() {
	bskSettings s;

	s.tao = 0; s.hammerNow = false; s.hammertime = false;
	check(bskPower(100, 50, 100, s) == 250,
		"plain: nothing doubles or triples, got " + bskPower(100, 50, 100, s));

	s.tao = 1;
	// 100*2 + 50*2 + 100.
	check(bskPower(100, 50, 100, s) == 400,
		"Tao doubles the hat and the pants, got " + bskPower(100, 50, 100, s));

	s.tao = 0; s.hammerNow = true;
	check(bskPower(100, 50, 100, s) == 400,
		"Hammertime alone makes pants quadruple, got " + bskPower(100, 50, 100, s));

	s.tao = 1;
	check(bskPower(100, 50, 100, s) == 550,
		"Tao and Hammertime make pants quintuple, got " + bskPower(100, 50, 100, s));

	// ASSUMED AND ACTUAL ARE THE SAME ARITHMETIC, FOR SHOWING. The page offers
	// the assumption only when the effect is not up, so the two are never both
	// set in practice -- and if they were, one Hammertime is all there is.
	s.hammerNow = false; s.hammertime = true;
	check(bskPower(100, 50, 100, s) == 550, "assuming it is the same as having it");

	s.hammerNow = true;
	check(bskPower(100, 50, 100, s) == 550, "and having it as well changes nothing");

	// A bare slot is a zero, not a missing term.
	s.tao = 1; s.hammerNow = true; s.hammertime = false;
	check(bskPower(0, 0, 0, s) == 0, "three bare slots are no power at all");
	check(bskPower(0, 50, 100, s) == 350,
		"a bare hat is only the hat missing, got " + bskPower(0, 50, 100, s));

	// --- AND THE TWO ARE NOT THE SAME ARITHMETIC FOR DOING -------------------
	//
	// THE BUG THESE FOUR EXIST FOR. A pre-cast guard that recomputes the power
	// with bskPower() and compares it against the power the row's button carried
	// -- which the menu computed with bskPower() too -- agrees with itself. With
	// "assume Hammertime" ticked and Hammertime not up, both sides include a +3
	// that KoL does not, so the guard passes and casts. KoL resolves a busk
	// against KoLCharacter.getTotalPower(), which reads hammertime from
	// activeEffects alone, so the real power is lower and the band comes out of
	// a different seed: one of the day's five busks spent on a band nobody
	// predicted.
	//
	// So the deciding number has to ignore the tickbox. bskPowerNow() is that
	// number, and the gap between the two is what a guard has to see.
	s.tao = 1; s.hammerNow = false; s.hammertime = true;
	check(bskPowerNow(100, 50, 100, s) == 400,
		"assuming Hammertime does not make the pants stronger, got "
			+ bskPowerNow(100, 50, 100, s));
	check(bskPower(100, 50, 100, s) == 550,
		"while the menu still shows what it would be");

	s.hammerNow = true; s.hammertime = true;
	check(bskPowerNow(100, 50, 100, s) == 550,
		"actually having it counts, tickbox or no");

	s.hammerNow = false; s.hammertime = false;
	check(bskPowerNow(100, 50, 100, s) == bskPower(100, 50, 100, s),
		"and with neither they agree");
}

// --- The one effect that changes what an outfit is worth ---------------------

void checkHammer() {
	int [effect] nothing;
	check(!bskGrantsHammer(nothing), "no effects grant no Hammertime");

	int [effect] plain;
	plain[$effect[Stone-Faced]] = 10;
	check(!bskGrantsHammer(plain), "an ordinary busk grants no Hammertime");

	int [effect] withIt;
	withIt[$effect[Stone-Faced]] = 10;
	withIt[$effect[Hammertime]] = 10;
	check(bskGrantsHammer(withIt), "a busk that hands it over is seen");
}

// --- Reading KoLmafia's modifier strings -------------------------------------

// THE COMMA INSIDE THE QUOTES IS THE WHOLE POINT. KoLmafia separates modifiers
// with ", " and also writes ", " inside a quoted value, so split_string(evm,
// ", ") turns one modifier into three on every effect that carries one.
void checkSplit() {
	string [int] plain = bskSplitMods("Meat Drop: +200, Item Drop: +50");
	check(count(plain) == 2, "two modifiers split into two, got " + count(plain));

	string [int] quoted = bskSplitMods(
		"Meat Drop: +200, Familiar Effect: \"atk, MP regen, cap 25\", Item Drop: +50");
	check(count(quoted) == 3,
		"a quoted value holding commas stays one modifier, got " + count(quoted));
	check(quoted[1].contains_text("cap 25"),
		"and keeps all of it, got " + quoted[1]);

	check(count(bskSplitMods("")) == 0, "an effect with no modifiers splits into nothing");
	check(count(bskSplitMods("Lasts Until Rollover")) == 1, "and one with one into one");
}

// A FLAG HAS NO VALUE, which is the distinction bskMod exists for: a reader that
// treated "Lasts Until Rollover" as a name with an empty value would print it
// with a trailing space and sort it as a zero.
void checkRead() {
	bskMod m = bskReadMod(" Meat Drop: +200");
	check(m.name == "Meat Drop", "the leading space the separator leaves is trimmed, got '" + m.name + "'");
	check(m.value == "+200", "and the value's own space too, got '" + m.value + "'");
	check(!m.flag, "a modifier with a colon is not a flag");

	bskMod f = bskReadMod("Lasts Until Rollover");
	check(f.name == "Lasts Until Rollover", "a flag keeps its whole name");
	check(f.value == "", "and has no value");
	check(f.flag, "and says so");
}

// A QUOTED VALUE IS NEVER ZERO. to_float() of a quoted string is 0.0, so without
// that guard every string-valued modifier would read as a zero and vanish from
// the line.
void checkZero() {
	check(bskModIsZero(bskReadMod("Meat Drop: 0")), "a plain zero is a zero");
	check(!bskModIsZero(bskReadMod("Meat Drop: +200")), "a real number is not");
	check(!bskModIsZero(bskReadMod("Familiar Effect: \"atk, cap 25\"")),
		"a quoted value is not a zero, whatever to_float makes of it");
	check(!bskModIsZero(bskReadMod("HP / MP Regen Min: 3/5")),
		"nor is a pair of numbers with a slash between them");
	check(!bskModIsZero(bskReadMod("Lasts Until Rollover")), "nor is a flag");
}

void checkNoise() {
	check(bskModIsNoise("Wiki Name"), "the wiki name says nothing about playing it");
	check(bskModIsNoise("Familiar Effect"), "nor does the familiar line");
	check(!bskModIsNoise("Meat Drop"), "and a real modifier is not noise");
	// BooleanModifier has no "Hardcore Only" and nothing in modifiers.txt writes
	// one, so a case for it would be dead code -- this pins that it is absent on
	// purpose rather than forgotten.
	check(bskModIsNoise("Softcore Only"), "the one that exists is dropped");
	check(!bskModIsNoise("Hardcore Only"), "and the one that does not is not pretended into existence");
}

void checkModText() {
	string line = bskModText("Meat Drop: +200, Wiki Name: whatever, Item Drop: +50", 0);
	check(line == "Meat +200, Item +50",
		"noise is dropped and names are shortened, got '" + line + "'");

	string capped = bskModText("Muscle: +10, Moxie: +10, Mysticality: +10, Item Drop: +50", 2);
	check(capped == "Mus +10, Mox +10, ...",
		"a cap says there is more rather than running off the end, got '" + capped + "'");

	check(bskModText("", 0) == "", "nothing in, nothing out");
	check(bskModText("Lasts Until Rollover", 0) == "Rollover",
		"a flag is named and given no value, got '" + bskModText("Lasts Until Rollover", 0) + "'");
}

// "Meat" matches five of KoLmafia's modifiers, so this PICKS rather than
// guesses. Exact wins; then the shortest that starts with what you typed; then
// the shortest that merely contains it.
void checkModifierFor() {
	check(bskModifierFor("") == $modifier[none], "an empty search is no modifier at all");
	check(bskModifierFor("Meat Drop").to_string() == "Meat Drop",
		"an exact name wins, got " + bskModifierFor("Meat Drop"));
	check(bskModifierFor("meat drop").to_string() == "Meat Drop",
		"and case does not matter, got " + bskModifierFor("meat drop"));
	check(bskModifierFor("Meat").to_string() == "Meat Drop",
		"the shortest that starts with it, over the longer ones, got " + bskModifierFor("Meat"));
	check(bskModifierFor("qqqqq") == $modifier[none],
		"and a search that matches nothing is none, not a guess");

	// THE CRASH bskNumeric EXISTS FOR. numeric_modifier by modifier value aborts
	// the script on a non-numeric modifier, and in a relay script an abort is a
	// bare 1-byte 404. The string overload answers 0.0 instead.
	check(bskNumeric($effect[Stone-Faced], $modifier[none]) == 0.0,
		"asking for no modifier at all answers zero rather than aborting");
}

// --- The two lists the pickers and the table are built from ------------------

void checkLists() {
	bskSettings s = bskSettingsNow();

	foreach sl in $slots[hat, pants, shirt] {
		bskPiece [int] items = bskSlotItems(sl, s);
		bskPiece [int] powers = bskPieces(sl, s);

		// THE COLLAPSE LOSES NOTHING BUT DUPLICATES. bskPieces() is
		// bskSlotItems() keyed by power, so the set of powers must be exactly the
		// same and the count can only fall.
		boolean [int] seen;
		foreach i, p in items seen[p.power] = true;
		check(count(seen) == count(powers),
			sl + ": the table's powers are the picker's powers, got "
				+ count(seen) + " and " + count(powers));
		foreach pw in seen {
			check(powers contains pw, sl + ": power " + pw + " is in the picker and in the table");
		}
		check(count(items) >= count(powers), sl + ": the picker lists at least as many pieces as powers");

		// AND THE ONE IT KEEPS IS THE CHEAPEST, which is the rest of the collapse
		// rule and the half the power set cannot see: keeping the first piece at
		// a power rather than the nearest one would leave the table offering a
		// mall hat where a worn one would do, and every power would still be
		// present.
		foreach pw, kept in powers {
			int best = bskPieceCost(kept);
			foreach i, p in items {
				if (p.power != pw) continue;
				check(bskPieceCost(p) >= best,
					sl + ": at P " + pw + " the table kept the nearest piece, not " + p.it
						+ " from " + p.where);
			}
		}

		// EVERY PIECE IS ONE YOU COULD WEAR, and from a place the scope allows.
		//
		// THESE MAY NOT BITE ON THE ACCOUNT RUNNING THEM, which is worth saying
		// rather than leaving to be discovered: at a wide scope with a high price
		// limit every piece found may be equippable and in scope, and removing
		// either guard would leave this passing. They are kept because the
		// account that does have an unwearable hat in reach is the one that needs
		// them.
		foreach i, p in items {
			if (p.it == $item[none]) continue;
			check(can_equip(p.it), sl + ": " + p.it + " is offered and can be equipped");
			check(bskInScope(p.where, s.gear.scope),
				sl + ": " + p.it + " is offered from " + p.where + ", which is in scope");
			check(get_power(p.it) == p.power,
				sl + ": " + p.it + " is listed at the power it has, got " + p.power);
		}
	}

	// THE BARE SLOT IS ALWAYS THERE, except in the one place it cannot be: a bare
	// head grants no skill, so with the beret on your head the hat slot has no
	// "nothing" and the only option is the beret itself.
	foreach sl in $slots[pants, shirt] {
		boolean bare = false;
		foreach i, p in bskSlotItems(sl, s) if (p.it == $item[none]) bare = true;
		check(bare, sl + ": a bare slot is an option");
	}

	bskSettings head = s;
	head.hatrack = false;
	bskPiece [int] hatsOnHead = bskSlotItems($slot[hat], head);
	if (available_amount($item[prismatic beret]) > 0) {
		check(count(hatsOnHead) == 1,
			"beret on your head: one hat and it is the beret, got " + count(hatsOnHead));
		check(hatsOnHead[0].it == $item[prismatic beret], "beret on your head: no bare slot");
	} else {
		skip("beret on your head (no beret on this account)");
	}
}

// --- Looking a piece back up out of a form field -----------------------------

void checkPieceFor() {
	bskSettings s = bskSettingsNow();
	bskPiece [int] hats = bskSlotItems($slot[hat], s);

	// A real id comes back as itself.
	item real = $item[none];
	foreach i, p in hats if (p.it != $item[none] && real == $item[none]) real = p.it;
	if (real != $item[none]) {
		check(bskPieceFor($slot[hat], real.to_int(), s).it == real,
			"a listed id comes back as that item");
	} else {
		skip("a listed id comes back (no hats in reach)");
	}

	// AN ID THAT IS NOT IN THE LIST FALLS BACK TO SOMETHING WEARABLE rather than
	// to a piece with nowhere to come from: the gear scope may have narrowed
	// since the page drew the picker, and a form field is an item id and nothing
	// else. 1 is a scroll, which is not a hat in any scope.
	check(bskPieceFor($slot[hat], 1, s).where == "nothing",
		"an id that is not a hat falls back to the bare slot");
	check(bskPieceFor($slot[pants], 0, s).where == "nothing",
		"and so does an empty field, which reads as zero");

	// Except in the slot that has no bare option.
	bskSettings head = s;
	head.hatrack = false;
	if (available_amount($item[prismatic beret]) > 0) {
		check(bskPieceFor($slot[hat], 1, head).it == $item[prismatic beret],
			"with the beret on your head the fallback is the beret");
	} else {
		skip("the beret fallback (no beret on this account)");
	}
}

// --- The claim the page's whole design leans on ------------------------------

// ANY OUTFIT YOU CAN ASSEMBLE LANDS ON A POWER THE TABLE ALREADY REACHED.
//
// bskOutfits() walks the collapsed maps, which are keyed by power, so it covers
// every (hat power, pants power, shirt power) triple there is -- and every item
// in a picker has a power that is one of those keys. That is what makes an
// assembled outfit checkable against the table by eye: pick the three pieces the
// table's top row names and you must get the table's top row.
//
// Sampled rather than exhaustive: the full cross product is tens of thousands of
// combinations and the three lists are walked end to end here, which is enough to
// catch a collapse that dropped a power.
void checkReachable() {
	bskSettings s = bskSettingsNow();
	bskPiece [int] hats = bskPieces($slot[hat], s);
	bskPiece [int] pants = bskPieces($slot[pants], s);
	bskPiece [int] shirts = bskPieces($slot[shirt], s);
	bskOutfit [int] outfits = bskOutfits(hats, pants, shirts, s);

	// HOISTED, because ASH evaluates a foreach's expression every time the loop
	// is entered: left inline, the shirt scan would run once per hat and pants
	// pair -- twenty thousand walks of bskAvailable(), which is minutes rather
	// than seconds.
	bskPiece [int] hatItems = bskSlotItems($slot[hat], s);
	bskPiece [int] pantsItems = bskSlotItems($slot[pants], s);
	bskPiece [int] shirtItems = bskSlotItems($slot[shirt], s);

	int missing = 0;
	int tried = 0;

	// `try` is a reserved word in ASH -- it reads as the start of a try/finally
	// and the parser says so a dozen lines later.
	void offer(int hp, int pp, int sp, string what) {
		tried = tried + 1;
		int power = bskPower(hp, pp, sp, s);
		if (outfits contains -power) return;
		missing = missing + 1;
		if (missing <= 3) {
			check(false, what + " comes to P " + power + ", which the table has not got");
		}
	}

	// Every piece in every slot, against a fixed rest of the outfit: that walks
	// all three lists end to end without the cross product, and a collapse that
	// dropped a power would show whichever slot it was in.
	foreach i, h in hatItems offer(h.power, 0, 0, "the hat " + h.it);
	foreach i, p in pantsItems offer(0, p.power, 0, "the pants " + p.it);
	foreach i, sh in shirtItems offer(0, 0, sh.power, "the shirt " + sh.it);

	// And the strongest of each together, which is the outfit the table's own top
	// row is drawn from.
	int topHat = 0; int topPants = 0; int topShirt = 0;
	foreach i, h in hatItems if (h.power > topHat) topHat = h.power;
	foreach i, p in pantsItems if (p.power > topPants) topPants = p.power;
	foreach i, sh in shirtItems if (sh.power > topShirt) topShirt = sh.power;
	offer(topHat, topPants, topShirt, "the strongest of each");

	check(missing == 0,
		"every outfit tried lands on a power the table reached (" + tried + " tried)");
}

// The place order has to agree between the two files, and nothing but a test
// says so: bsk_gear.ash walks the places in one order and bskPlaceRank() states
// the same order as a number. A place missing from the rank falls to 10, which
// sorts it behind the mall -- so a new place added to one and not the other is
// silently "furthest away" rather than an error.
void checkPlaceOrder() {
	string [int] order = {"nothing", "worn", "inventory", "closet", "display case",
		"Hagnk's", "craftable", "NPC store", "coinmaster", "mall"};
	int last = -1;
	foreach i, place in order {
		int rank = bskPlaceRank(place);
		check(rank > last, "the places rank in order: " + place + " is " + rank);
		last = rank;
	}
	check(bskPlaceRank("somewhere new") == 10,
		"and a place nobody has ranked sorts behind the mall rather than ahead of everything");

	// The scope gate, which is this page's own judgement in one place: the
	// display case counts as on hand, because taking something out of it is free
	// and unlimited, unlike a pull.
	check(bskInScope("display case", 0), "the display case is on hand at the narrowest scope");
	check(!bskInScope("craftable", 0), "a craft is not");
	check(bskInScope("craftable", 1), "and is at the next one");
	check(!bskInScope("mall", 1), "the mall is not");
	check(bskInScope("mall", 2), "and is at the widest");
	check(!bskInScope("somewhere new", 2), "a place nobody has placed is in no scope at all");
}

// --- What one would COST, which is a different answer from what it is worth ---

// THE DIFFERENCE IS THE WHOLE REASON THERE ARE TWO FUNCTIONS. The worth chain
// falls through to the autosell counter, because for an untradeable item that is
// the only Meat anybody can get for it. The ask must NOT: the autosell is what
// KoL pays YOU, and there is no shop anywhere that sells a thing for it. An ask
// that fell through to it would quietly offer you a hat at a price no listing has
// ever carried.
void checkAsk() {
	check(smsPriceAsk($item[none]).price == 0, "nothing has no price");
	check(smsPriceAsk($item[none]).age == -1.0, "and no age either");

	// A seal-clubbing club autosells for 10 and is the kind of thing whose mall
	// record may be anything at all, so the claim pinned here is only the one
	// about the fallback: whatever the record says, the ask is never the
	// autosell.
	item cheap = $item[seal-clubbing club];
	check(autosell_price(cheap) > 0, "the item this leans on does autosell for something");
	int ask = smsPriceAsk(cheap).price;
	check(ask == 0 || ask == historical_price(cheap),
		"the ask is the recorded listing or nothing, never the autosell, got " + ask);
	check(ask != autosell_price(cheap) || historical_price(cheap) == autosell_price(cheap),
		"and if those two ever coincide it is because the record says so");
}

// --- The same modifiers as boxes ---------------------------------------------

// WHAT IS BOLD IS WHAT THE EYE HUNTS FOR. A row of boxes reads as one grey run,
// and the numbers are what a reader comparing two busks is actually scanning,
// so only a value that reads as a number is bold. An effect that grants a skill
// carries its NAME here, and prose in bold reads as shouting.
void checkModNumber() {
	check(bskModIsNumber("+200"), "a signed number is a number");
	check(bskModIsNumber("200"), "and an unsigned one");
	check(bskModIsNumber("+1,000"), "a thousands separator does not stop it being one");
	check(bskModIsNumber("5-10"), "nor does a range, which is still a quantity");
	check(bskModIsNumber("+50%"), "nor a percent sign");
	check(!bskModIsNumber("Seal Clubber"), "a name is not a number");
	check(!bskModIsNumber("Club 'Em Across the Battlefield"), "nor is a skill's name");
	check(!bskModIsNumber(""), "nor is nothing at all");
}

void checkModElement() {
	// The five elements are matched by PREFIX, which catches Damage, Resistance
	// and Spell Damage for each without naming all fifteen.
	check(bskModElement("Hot Damage") == "hot", "an element is read off the front of the name");
	check(bskModElement("Hot Resistance") == "hot", "whichever of its three shapes it is");
	check(bskModElement("Sleaze Spell Damage") == "sleaze", "including the spell one");
	check(bskModElement("Meat Drop") == "meat", "Meat has its own colour");
	check(bskModElement("Booze Drop") == "item", "and the drop family shares one");
	check(bskModElement("Muscle Percent") == "stat", "as do the stats");
	check(bskModElement("Maximum HP / MP") == "hpmp", "and HP with MP");
	check(bskModElement("All Resistance") == "prismatic", "all five at once is prismatic");
	check(bskModElement("Adventures") == "", "and a modifier in no family has no colour");
}

// A MODIFIER'S NAME AND VALUE ARE DATA, NOT MARKUP: KoLmafia hands back whatever
// KoL put there, and the legendary weapons keep a whole styled span in theirs.
void checkModBox() {
	string box = bskModBox("Meat", "+200", "meat", false);
	check(box.contains_text("bsk-m-meat"), "the family is a class on the box");
	check(box.contains_text("bsk-m-num"), "and a numeric value is marked bold");
	check(box.contains_text("+200"), "and the value is in it, got " + box);

	string named = bskModBox("Grants", "Seal Clubber", "", false);
	check(!named.contains_text("bsk-m-num"), "a name is not marked bold");

	string flag = bskModBox("Rollover", "", "", true);
	check(flag.contains_text("bsk-m-flag"), "a flag says so");
	check(!flag.contains_text("bsk-m-v"), "and carries no value");

	check(bskModBox("a<b>", "c&d", "", false).contains_text("&lt;b&gt;"),
		"markup in a name is escaped rather than drawn");
}

// THE FOLDS APPLY ONLY WHEN EVERY MEMBER IS PRESENT AND EQUAL. Three boxes
// saying one fact is three times the width for the same information -- but
// Muscle +20 beside Moxie +10 is two different facts and stays two boxes.
void checkModFolds() {
	string trio = bskModBoxes("Muscle: +20, Mysticality: +20, Moxie: +20");
	check(trio.contains_text("All Attr"), "three equal stats fold into one, got " + trio);
	check(!trio.contains_text("Mys"), "and the three they replace are gone");

	string uneven = bskModBoxes("Muscle: +20, Mysticality: +20, Moxie: +10");
	check(!uneven.contains_text("All Attr"), "three unequal stats do not fold");
	check(uneven.contains_text("Mox"), "and all three are still named");

	string partial = bskModBoxes("Muscle: +20, Mysticality: +20");
	check(!partial.contains_text("All Attr"), "nor do two of the three");

	string pct = bskModBoxes("Muscle Percent: +50, Mysticality Percent: +50, Moxie Percent: +50");
	check(pct.contains_text("All Attr"), "the percentage trio folds too");

	string res = bskModBoxes("Hot Resistance: +3, Cold Resistance: +3, Spooky Resistance: +3,"
		+ " Stench Resistance: +3, Sleaze Resistance: +3");
	check(res.contains_text("All Res"), "five equal resistances fold, got " + res);
	check(!res.contains_text("Spooky Res"), "and the five they replace are gone");

	string fourOf = bskModBoxes("Hot Resistance: +3, Cold Resistance: +3, Spooky Resistance: +3,"
		+ " Stench Resistance: +3");
	check(!fourOf.contains_text("All Res"), "four of the five do not");

	// A FOLD GOES WHERE THE FIRST OF THE THINGS IT REPLACES WAS, so the order of
	// the rest of the line is undisturbed.
	string ordered = bskModBoxes("Item Drop: +50, Muscle: +20, Mysticality: +20, Moxie: +20,"
		+ " Meat Drop: +100");
	check(ordered.index_of("Item") < ordered.index_of("All Attr"),
		"the fold lands where the trio started, not at the end");
	check(ordered.index_of("All Attr") < ordered.index_of("Meat"),
		"and what followed the trio still follows the fold");

	check(bskModBoxes("") == "", "no modifiers draw no boxes");
	check(bskModBoxes("Wiki Name: whatever") == "",
		"and neither does a string of nothing but noise");
}

// A PERCENTAGE THAT DOES NOT SAY SO READS AS THE WRONG KIND OF NUMBER. KoLmafia
// states "Item Drop: +10" and "Weapon Damage Percent: +50" with no sign, so a
// bare +10 lands beside a +5 that really is five points of Mysticality.
void checkModPercent() {
	string pct = bskModBoxes("Weapon Damage Percent: +50");
	check(pct.contains_text("+50%"), "a Percent modifier's value carries the sign, got " + pct);
	check(!pct.contains_text("Percent"), "and the word comes off the label");

	check(bskModBoxes("Item Drop: +10").contains_text("+10%"),
		"a Drop is a percentage too, which KoLmafia does not say");
	check(!bskModBoxes("Maximum HP: +20").contains_text("%"),
		"and a flat number is not");

	// The fold has to carry it: "All Attr +50" where the three were percentages
	// says half the fact.
	string trio = bskModBoxes("Muscle Percent: +50, Mysticality Percent: +50,"
		+ " Moxie Percent: +50");
	check(trio.contains_text("All Attr"), "the percentage trio still folds");
	check(trio.contains_text("+50%"), "and the fold keeps the sign, got " + trio);

	// FOLDED ON THE NAME KoLMAFIA GAVE, not the shortened one: "Muscle Percent"
	// and "Muscle" shorten to the same label and are not the same modifier.
	string mixed = bskModBoxes("Muscle: +20, Mysticality Percent: +20, Moxie: +20");
	check(!mixed.contains_text("All Attr"),
		"two flat stats and one percentage are not three of a kind, got " + mixed);

	// A quoted value is a name -- the skill an effect grants -- worth saying but
	// not worth the quotes.
	string named = bskModBoxes("Skill: \"Blend\"");
	check(named.contains_text("Blend"), "a quoted value is kept, got " + named);
	check(!named.contains_text("&quot;"), "with its quotes off");
	check(!named.contains_text("bsk-m-num"), "and is not bold, being prose");
}

// THE COMMA BELONGS TO THE BOX BEFORE IT, so the last box of a run carries none.
// A run per effect therefore put two effects' boxes against each other with
// nothing between them; every box is a sibling in one run instead.
void checkLeadOneRun() {
	int [effect] two;
	two[$effect[Blood Sugar Sauce Magic]] = 10;
	two[$effect[Peeled Eyeballs]] = 10;
	string lead = bskEffectLead(two);
	if (lead == "") {
		skip("the lead is one run (no modifiers on either effect here)");
		return;
	}
	int runs = 0;
	int at = lead.index_of("bsk-mods-run");
	while (at >= 0) {
		runs = runs + 1;
		at = lead.index_of("bsk-mods-run", at + 1);
	}
	check(runs == 1, "every effect's boxes are siblings in one run, got " + runs);
}

void main() {
	checkPower();
	checkHammer();
	checkSplit();
	checkRead();
	checkZero();
	checkNoise();
	checkModText();
	checkModifierFor();
	checkPlaceOrder();
	checkAsk();
	checkModNumber();
	checkModElement();
	checkModBox();
	checkModFolds();
	checkModPercent();
	checkLeadOneRun();

	// my_name() is empty with no character loaded, and everything below reads
	// your inventory, your closet and your display case. An empty answer would
	// make every claim about it true, so these say they were skipped.
	if (my_name() == "") {
		skip("the piece lists");
		skip("looking a piece back up");
		skip("every assembled outfit is reachable");
	} else {
		checkLists();
		checkPieceFor();
		checkReachable();
	}

	if (bsk_failures == 0) {
		print("bsk outfit: all checks passed (" + bsk_skipped + " skipped)", "green");
	} else {
		print(bsk_failures + " check(s) failed", "red");
	}
}
