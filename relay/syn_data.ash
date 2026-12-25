// syn_data.ash -- Sweet Synthesis: the candies, what each one would cost you to
// spend, and which pairs reach which effect.
//
// relay_Sweet_Synthesis.ash is the page and syn.js draws it; this file is the
// thinking, and syn_do.ash is the one file that can cast.
//
// WHAT THE SKILL IS. Two candies, one spleen, thirty turns of one of fifteen
// effects. The effect is not a choice: its tier is decided by whether each candy
// is simple or complex (simple+simple = 1, one of each = 2, complex+complex = 3)
// and which of the tier's five you get is (itemId1 + itemId2) % 5. Nothing in
// game shows you that, and the only tool that does is KoLmafia's own Swing panel
// under Tools -- which you also cannot read while deciding whether to cast,
// because casting in game is what puts the choice page in front of you.
//
// NONE OF THE ARITHMETIC IS RE-DERIVED HERE. KoLmafia's CandyDatabase has all of
// it and hands most of it to ASH: candy_for_tier() for the sets, an item's
// candy_type for which kind it is, candy_tier() for which tier an effect is, and
// sweet_synthesis_result() for what a pair gives. What this file adds is the one
// thing KoLmafia has no opinion about: what spending a particular candy COSTS
// you, which is where the choosing actually happens.
//
// WHY THAT NEEDS SAYING AT ALL. Counted through KoLmafia over the candies
// themselves: of the 261 spaded candies, most are potions with an effect of
// their own, so synthesising one destroys that potion. "Which two of
// these should I spend" is therefore a question about the candies rather than
// about the residue arithmetic -- and the answer differs by what you are playing
// for, which is why nothing here scores them. It labels them, and the page sorts
// and filters on the labels.

import "relay/sms_mods.ash";

// KoLmafia's own flag bits, from CandyDatabase: FLAG_AVAILABLE 1,
// FLAG_CHOCOLATE 2, FLAG_NO_BLACKLIST 4. A set bit ALLOWS -- so 6 is "every
// spaded candy, filtered by nothing", and dropping the chocolate bit or the
// blacklist bit is how each of those two sets is found below.
int SYN_ALL      = 6;
int SYN_NO_CHOC  = 4;
int SYN_NO_BLACK = 2;

// --- The fifteen effects -----------------------------------------------------

// Tier, and which of its five -- the `% 5` the pair has to come to.
//
// WRITTEN OUT RATHER THAN ASKED FOR, because KoLmafia exposes only half of it:
// candy_tier() gives the tier, and getEffectModulus() is not bound to ASH. The
// order is CandyDatabase's own (effectTierBase + modulus, consecutive effect
// ids), and BOTH HALVES OF EVERY ROW ARE CHECKED AGAINST KoLmafia ITSELF by
// tests/syn_rows.test.ash rather than trusted -- the tier against candy_tier(),
// the modulus against a real pair put through sweet_synthesis_result(). A table
// like this is exactly the kind that rots quietly when KoL adds a tier, and a
// wrong row here offers a pair that makes something other than what the button
// said, which costs a spleen and two candies to discover.
record synEffect {
	effect it;
	int tier;
	int mod;
	// What it is for, in the words the Swing panel uses, because they are
	// shorter than the effect's own name and say the thing you are choosing by:
	// "Item +150%" rather than "Synthesis: Collection".
	string gives;
};

synEffect [int] synEffects() {
	synEffect [int] all;

	void add(effect e, int tier, int mod, string gives) {
		synEffect s;
		s.it = e;
		s.tier = tier;
		s.mod = mod;
		s.gives = gives;
		all[count(all)] = s;
	}

	add($effect[Synthesis: Hot],        1, 0, "Hot Res +9");
	add($effect[Synthesis: Cold],       1, 1, "Cold Res +9");
	add($effect[Synthesis: Pungent],    1, 2, "Stench Res +9");
	add($effect[Synthesis: Scary],      1, 3, "Spooky Res +9");
	add($effect[Synthesis: Greasy],     1, 4, "Sleaze Res +9");

	add($effect[Synthesis: Strong],     2, 0, "Mus +300%");
	add($effect[Synthesis: Smart],      2, 1, "Mys +300%");
	add($effect[Synthesis: Cool],       2, 2, "Mox +300%");
	add($effect[Synthesis: Hardy],      2, 3, "Max HP +300%");
	add($effect[Synthesis: Energy],     2, 4, "Max MP +300%");

	add($effect[Synthesis: Greed],      3, 0, "Meat +300%");
	add($effect[Synthesis: Collection], 3, 1, "Item +150%");
	add($effect[Synthesis: Movement],   3, 2, "Mus Exp +50%");
	add($effect[Synthesis: Learning],   3, 3, "Mys Exp +50%");
	add($effect[Synthesis: Style],      3, 4, "Mox Exp +50%");

	return all;
}

// --- What a candy would cost you to spend ------------------------------------

// The properties a candy's own effect can carry, in the order the filter panel
// offers them.
//
// CATEGORIES RATHER THAN THE MODIFIER NAMES THEMSELVES. The candy on hand
// carries dozens of distinct modifier names between them -- Mysticality Percent,
// Spooky Spell Damage, HP Regen Min, Pool Skill -- and a panel of forty ticks is
// not a control. These are what a reader is actually choosing by, and every
// modifier lands in exactly one of them (synCatOf below).
//
// `none` IS LAST AND IS THE LEFTOVERS, not a thirteenth property: the cotton
// candies, the sugar shards and the plain chocolates have no effect at all, and
// a narrowing panel with no box for them would make them unreachable.
record synCat {
	string key;
	string label;
};

synCat [int] synCats() {
	synCat [int] all;

	void add(string key, string label) {
		synCat c;
		c.key = key;
		c.label = label;
		all[count(all)] = c;
	}

	// The two worth keeping, first.
	add("item",     "item drops");
	add("meat",     "meat drops");
	add("stats",    "stats");
	add("init",     "initiative");
	add("ml",       "ML and combat rate");
	add("damage",   "damage");
	add("res",      "resistance");
	add("hpmp",     "HP and MP");
	add("familiar", "familiar");
	add("exp",      "stat gains");
	add("other",    "something else");
	add("none",     "nothing of its own");

	return all;
}

// Which category one modifier belongs to.
//
// ORDER IS THE WHOLE OF IT, and three of these rules exist only because of the
// rule below them: Familiar Experience is a familiar modifier and not a stat
// gain, Muscle Experience Percent is a stat gain and not a stat, and Damage
// Reduction is not damage. Each is caught above the broader test it would
// otherwise fall into.
string synCatOf(string name) {
	string n = name;

	if (n.contains_text("Familiar")) return "familiar";
	if (n.contains_text("Experience")) return "exp";
	if (n.contains_text("Resistance")) return "res";
	if (n.contains_text("Meat")) return "meat";
	// Item Drop, Candy Drop, Food Drop, Booze Drop, Gear Drop -- everything KoL
	// counts as a drop rate except the meat one, caught above.
	if (n.contains_text("Drop")) return "item";
	if (n.contains_text("Initiative")) return "init";
	if (n.contains_text("Monster Level") || n.contains_text("Combat Rate")) return "ml";
	if (n.contains_text("Damage Reduction") || n.contains_text("Damage Absorption")) return "other";
	if (n.contains_text("Damage") || n.contains_text("Critical")) return "damage";
	if (n.contains_text("Muscle") || n.contains_text("Mysticality")
		|| n.contains_text("Moxie") || n.contains_text("All Attributes")) return "stats";
	if (n.contains_text("HP") || n.contains_text("MP")) return "hpmp";

	return "other";
}

// How much of a modifier, as a number to sort by.
//
// Signed and not absolute, so a candy that drops your combat rate sorts below
// one that raises it rather than beside it. A range ("10-20", which a few damage
// modifiers are) counts as its low end; a percentage counts as its number, which
// is why a category's total is a figure to ORDER by rather than a figure to
// READ -- +50% Muscle and +10 Muscle summing to 60 means nothing except that
// this candy has more Muscle on it than one summing to 12. Said in the README
// too, because a number on a page gets read.
float synAmount(string value) {
	string v = value;
	if (v == "" || v.starts_with("\"")) return 0.0;
	v = v.replace_string("%", "").replace_string(",", "");
	// A range: take the low end. The minus has to be looked for past the first
	// character, or "-5" reads as a range from nothing to 5.
	int dash = v.index_of("-", 1);
	if (dash > 0) v = v.substring(0, dash);
	return v.to_float();
}

// Every category one candy's own effect puts it in, and how much of each.
//
// A candy with no effect gets `none`. A candy whose effect carries no modifier
// at all -- plenty of effects in KoL say something no modifier describes -- gets
// `other`: it does something, just nothing a number can order. Between them
// every candy lands somewhere, which is what tests/syn_rows.test.ash pins.
void synCatsFor(item it, float [string] mags) {
	effect e = effect_modifier(it, "Effect");
	if (e == $effect[none]) {
		mags["none"] = 0.0;
		return;
	}

	string evm = string_modifier("Effect:" + e, "Evaluated Modifiers");
	foreach i, piece in smsSplitMods(evm) {
		smsMod m = smsReadMod(piece);
		if (m.name == "") continue;
		if (smsModIsZero(m)) continue;
		string key = synCatOf(m.name);
		mags[key] = mags[key] + synAmount(m.value);
	}

	if (count(mags) == 0) mags["other"] = 0.0;
}

// --- The candies -------------------------------------------------------------

// HOW MANY YOU HAVE IS available_amount().
//
// Not item_amount(), which is the inventory alone, and not a count of everywhere
// one might be sitting. The question here is what a cast can actually get hold
// of: sweet_synthesis() goes through InventoryManager.retrieveItem, which obeys
// the autoSatisfyWith settings, so a candy in a closet this character does not
// let scripts open is a candy this page must not offer.
int synHeld(item it) {
	return available_amount(it);
}

record synRow {
	item it;
	string type;      // simple or complex; KoLmafia's own word
	int held;
	boolean choc;
	boolean black;
};

// Every spaded candy, with the two sets the filters' allowances are about.
//
// FOUND BY DIFFERENCE RATHER THAN BY READING THE PREFERENCE. "Which candies are
// chocolates" is ItemDatabase.isChocolateItem and "which are blacklisted" is
// CandyDatabase's own parse of sweetSynthesisBlacklist through ItemFinder --
// neither of which is bound to ASH, and both of which this page would otherwise
// be guessing at by matching names. Asking candy_for_tier() for the set with
// each bit dropped and subtracting gets KoLmafia's own answer.
//
// The unspaded candies are absent throughout, which is candy_for_tier()'s doing
// and is right: getEffectTier() answers 0 for them, so they synthesise nothing.
synRow [int] synRows() {
	synRow [int] rows;

	boolean [item] notChoc;
	foreach i, it in candy_for_tier(2, SYN_NO_CHOC) notChoc[it] = true;
	boolean [item] notBlack;
	foreach i, it in candy_for_tier(2, SYN_NO_BLACK) notBlack[it] = true;

	foreach i, it in candy_for_tier(2, SYN_ALL) {
		synRow r;
		r.it = it;
		r.type = it.candy_type;
		r.held = synHeld(it);
		r.choc = !(notChoc contains it);
		r.black = !(notBlack contains it);
		rows[count(rows)] = r;
	}

	return rows;
}

// --- JSON --------------------------------------------------------------------

string synCandiesJson() {
	buffer out;
	out.append("[");
	// Irrat's file, read ONCE for the page rather than per candy: smsItemPrices() parses the whole
	// file on every call, and there are 89 rows here. An empty map is the not-installed case, and
	// every row then falls back to KoLmafia's own recorded price, which is what the column said
	// before this file existed.
	smsItemPrice [int] feed = smsItemPrices();

	boolean first = true;

	foreach i, r in synRows() {
		// ON HAND ONLY. Pricing the candies you do not hold would mean a mall
		// page hit each, which is why KoLmafia makes its own price check a
		// button; everything below is free to compute.
		if (r.held < 1) continue;

		item it = r.it;
		effect e = effect_modifier(it, "Effect");
		float [string] mags;
		synCatsFor(it, mags);

		if (!first) out.append(",");
		first = false;

		out.append("{\"id\":" + it.to_int());
		// The name as plain text, and the quality as a CLASS rather than as
		// markup around the name: the page wraps the name in the wiki anchor
		// itself, the way every other table here does, so what it needs is the
		// words and the colour to put on them.
		out.append(",\"name\":" + smsJsonText(it.to_string()));
		// The one to sort and search on. KoLmafia calls item 6242 "ectoplasm
		// <i>au jus</i>", so the drawn name and the sorted name are not the
		// same string.
		out.append(",\"plain\":" + smsJsonText(it.to_string().smsPlain()));
		out.append(",\"quality\":" + smsJsonText(smsQualityClass(it)));
		out.append(",\"qrank\":" + smsQualityRank(it));
		out.append(",\"image\":" + smsJsonText(it.image));
		out.append(",\"descid\":" + smsJsonText(it.descid));
		out.append(",\"type\":" + smsJsonText(r.type));
		out.append(",\"held\":" + r.held);
		// THE PRICE, AND WHERE IT CAME FROM. Irrat's estimate when the file has one, otherwise
		// KoLmafia's own recorded mall price -- and the row says which, because the two answer
		// different questions: Irrat's is what the item is WORTH, KoLmafia's is what somebody was
		// last seen asking. Neither is a quote, and nothing on this page searches the mall.
		smsAsk asking = smsPriceAsk(it);
		int id = it.to_int();
		boolean known = feed contains id;
		int worth = known ? feed[id].price : 0;
		out.append(",\"price\":" + (worth > 0 ? worth : asking.price));
		out.append(",\"priceFrom\":"
			+ smsJsonText(worth > 0 ? "irrat" : (asking.price > 0 ? "mall" : "")));
		out.append(",\"age\":" + asking.age.to_int());
		// NO SALES FIGURE HERE. Irrat's file also records how many changed hands in the last week
		// and what the last one went for, and an earlier draft printed the weekly count under
		// every price. It is a column about what spending a candy costs you, not about selling
		// one, and a second small number under all 89 rows read as clutter rather than as an
		// answer. The file is still what the PRICE comes from; only the figure came out.
		out.append(",\"choc\":" + (r.choc ? "true" : "false"));
		out.append(",\"black\":" + (r.black ? "true" : "false"));
		out.append(",\"effect\":" + smsJsonText(e == $effect[none] ? "" : e.to_string()));
		// EVERYTHING THE ROW SHOULD SAY, through the function every other item
		// row here uses: what the candy costs and gives as a consumable, its own
		// enchantments, what the effect it grants does, and whatever its
		// enchantment text says in words. NOT smsEffectBoxes(), which says only
		// the third of those -- so a candy that is food would say nothing at all
		// about being food.
		out.append(",\"boxes\":" + smsJsonText(smsBoxesFor(it)));
		// The same ground as plain words, for the find box to match on. The
		// boxes are markup, and searching markup finds "span" in everything.
		// Both halves, because a reader looking for "spooky" may mean the
		// candy's own enchantment or the effect it would have handed them.
		out.append(",\"mods\":" + smsJsonText(
			(smsModText(string_modifier("Item:" + it, "Evaluated Modifiers"), 0)
				+ " " + (e == $effect[none] ? ""
					: e + " " + smsModText(string_modifier("Effect:" + e,
						"Evaluated Modifiers"), 0))).smsPlain()));
		out.append(",\"cats\":{");
		boolean firstCat = true;
		foreach key, amount in mags {
			if (!firstCat) out.append(",");
			firstCat = false;
			out.append(smsJsonText(key) + ":" + amount);
		}
		out.append("}}");
	}

	out.append("]");
	return out.to_string();
}

string synEffectsJson() {
	buffer out;
	out.append("[");
	boolean first = true;

	foreach i, s in synEffects() {
		if (!first) out.append(",");
		first = false;
		out.append("{\"name\":" + smsJsonText(s.it.to_string()));
		out.append(",\"tier\":" + s.tier);
		out.append(",\"mod\":" + s.mod);
		out.append(",\"gives\":" + smsJsonText(s.gives));
		out.append(",\"turns\":" + have_effect(s.it));
		out.append(",\"boxes\":" + smsJsonText(smsEffectBoxes(s.it)));
		out.append("}");
	}

	out.append("]");
	return out.to_string();
}

string synCatsJson() {
	buffer out;
	out.append("[");
	boolean first = true;
	foreach i, c in synCats() {
		if (!first) out.append(",");
		first = false;
		out.append("{\"key\":" + smsJsonText(c.key) + ",\"label\":" + smsJsonText(c.label) + "}");
	}
	out.append("]");
	return out.to_string();
}

// The page's own remembered state, handed over with the rest so the ticks arrive
// with the data rather than a moment after it.
string synStateJson() {
	buffer out;
	out.append("{\"spleenUsed\":" + my_spleen_use());
	out.append(",\"spleenLimit\":" + spleen_limit());
	out.append(",\"skill\":" + (have_skill($skill[Sweet Synthesis]) ? "true" : "false"));
	out.append(",\"ticks\":" + smsJsonText(get_property(SYN_PREF_TICKS)));
	out.append(",\"sort\":" + smsJsonText(get_property(SYN_PREF_SORT)));
	out.append("}");
	return out.to_string();
}

string synJson() {
	buffer out;
	out.append("{\"state\":" + synStateJson());
	out.append(",\"cats\":" + synCatsJson());
	out.append(",\"effects\":" + synEffectsJson());
	out.append(",\"candies\":" + synCandiesJson());
	out.append("}");
	return out.to_string();
}
