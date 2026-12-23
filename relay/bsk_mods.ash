// bsk_mods.ash -- what an effect does, as a line of text, and which modifier a
// search is really about.
//
// Beret Busking hands you up to ten effects at once and asks you to choose
// between busks on the strength of one modifier. Two things follow, and both
// are here:
//
//   An effect needs a label that says what it DOES. "Sinuses For Miles" alone
//   tells you nothing; "Sinuses For Miles  -  Meat +200%" tells you everything,
//   and it has to be plain text because the place it goes is a <select> option,
//   which holds no markup at all.
//
//   A typed search has to resolve to one of KoLmafia's 280 modifiers before
//   anything can be sorted by it, and that resolution is a judgement -- "Meat"
//   matches five of them -- so it is written down rather than buried in a sort.
//
// KoLmafia states an effect's modifiers as its Evaluated Modifiers string, and
// everything below is about reading that string: splitting it, dropping the
// parts that say nothing, and shortening the names that are too long to read in
// a row.
//
// The run of boxes at the end of this file is the one part that draws markup;
// everything above it is text, and the two have to agree about what an effect
// does -- same splitting, same noise, same shortening -- or the picker and the
// row would describe the same effect differently.

import "relay/sms_data.ash";

// One modifier out of an Evaluated Modifiers string.
//
// A FLAG HAS NO VALUE, which is the distinction the record exists for: KoLmafia
// writes "Lasts Until Rollover" with no colon and "Meat Drop: +200" with one,
// and a reader that treated the first as a name with an empty value would print
// "Rollover " with a trailing space and would sort it as a zero.
record bskMod {
	string name;
	string value;
	boolean flag;
};

// Modifiers that say nothing about what taking this effect would do for you.
//
// KoLmafia's own bookkeeping, and the familiar line, which belongs to the
// familiar rather than to the effect.
//
// ONLY "Softcore Only" EXISTS: BooleanModifier has no "Hardcore Only" and
// nothing in modifiers.txt writes one, so a case for it would be dead code.
boolean bskModIsNoise(string name) {
	switch (name) {
	case "Last Available":
	case "Wiki Name":
	case "Display Name":
	case "Familiar Effect":
	case "Enchantment Count":
	case "Softcore Only":
	case "Modifiers":
		return true;
	}
	return false;
}

// A modifier whose value is zero, which KoLmafia does write: an effect can
// carry a name with nothing behind it.
//
// A QUOTED VALUE IS NEVER ZERO. to_float() of a quoted string is 0.0, so
// without the first test every string-valued modifier would read as a zero and
// vanish. A value with a slash in it -- "HP / MP Regen Min: 3/5" -- is two
// numbers and is not zero either.
boolean bskModIsZero(bskMod m) {
	if (m.flag) return false;
	string v = m.value;
	if (v.starts_with("\"")) return false;
	return v.to_float() == 0.0 && v != "" && !v.contains_text("/");
}

// KoLmafia separates modifiers with ", " and ALSO puts ", " inside quoted
// values -- `Familiar Effect: "atk, MP regen, cap 25"` is one modifier, not
// three -- so this walks the string and only splits outside the quotes.
// split_string(evm, ", ") gets that wrong on every effect that carries one.
string [int] bskSplitMods(string evm) {
	string [int] out;
	if (evm == "") return out;

	buffer cur;
	boolean quoted = false;
	int at = 0;
	for i from 0 to evm.length() - 1 {
		string c = evm.substring(i, i + 1);
		if (c == "\"") {
			quoted = !quoted;
			cur.append(c);
		} else if (c == "," && !quoted) {
			out[at] = cur.to_string();
			at = at + 1;
			cur.set_length(0);
		} else {
			cur.append(c);
		}
	}
	if (cur.to_string() != "") {
		out[at] = cur.to_string();
	}
	return out;
}

// One piece of that string as a name and a value.
//
// Trimmed by hand rather than with a regex: the leading space is the one
// KoLmafia's ", " separator leaves behind, and it is on every modifier but the
// first.
bskMod bskReadMod(string text) {
	bskMod m;
	string t = text;
	while (t.starts_with(" ")) t = t.substring(1, t.length());
	while (t.ends_with(" ")) t = t.substring(0, t.length() - 1);

	int colon = t.index_of(":");
	if (colon < 0) {
		m.name = t;
		m.value = "";
		m.flag = true;
		return m;
	}
	m.name = t.substring(0, colon);
	m.value = t.substring(colon + 1, t.length());
	while (m.value.starts_with(" ")) m.value = m.value.substring(1, m.value.length());
	m.flag = false;
	return m;
}

// Short enough for a narrow column, and still the word you would say out loud.
//
// The column is the constraint on every row here: a busk's effects are drawn
// side by side so that two busks can be compared, and "Conditional Skill
// (Equipped)" in one of them pushes the next three off the end.
//
// Anything not named here keeps KoLmafia's own name, which is the right default
// -- a modifier nobody has had to shorten yet is one nobody has found too long.
string bskModShort(string name) {
	switch (name) {
	case "Monster Level": return "ML";
	case "Conditional Skill (Equipped)": return "Grants";
	case "Conditional Skill (Inventory)": return "Grants (carried)";
	case "Equips On": return "For";
	case "All Resistance": return "All Res";
	case "Familiar Damage": return "Fam Dmg";
	case "Damage vs. Bugbears": return "Dmg vs. Bugbears";
	case "Damage vs. Werewolves": return "Dmg vs. Werewolves";
	case "Damage vs. Zombies": return "Dmg vs. Zombies";
	case "Damage vs. Ghosts": return "Dmg vs. Ghosts";
	case "Damage vs. Vampires": return "Dmg vs. Vampires";
	case "Damage vs. Skeletons": return "Dmg vs. Skeletons";
	case "Damage vs. Undead": return "Dmg vs. Undead";
	case "Critical Hit": return "Crit";
	case "Spell Critical": return "Spell Crit";
	case "Weakens Monster": return "Weakens";
	case "Reduce Enemy Defense": return "Enemy Def";
	case "Damage Aura": return "Aura";
	case "Base Resting HP": return "Resting HP";
	case "Base Resting MP": return "Resting MP";
	case "Accessory Drop": return "Accessory";
	case "Weapon Drop": return "Weapon";
	case "Hat / Pants Drop": return "Hat/Pants";
	case "Additional Song": return "+1 Song";
	case "Adventures": return "Adv";
	case "First Hit Damage Reduction": return "First Hit DR";
	case "HP / MP Regen Min": return "HP/MP Regen";
	case "Damage Reduction": return "DR";
	case "Damage Absorption": return "DA";
	case "Initiative": return "Init";
	case "Muscle": return "Mus";
	case "Mysticality": return "Mys";
	case "Moxie": return "Mox";
	case "All Attributes": return "All Attr";
	case "Maximum HP": return "Max HP";
	case "Maximum MP": return "Max MP";
	case "Maximum HP / MP": return "Max HP/MP";
	case "Weapon Damage": return "Wpn Dmg";
	case "Spell Damage": return "Spell Dmg";
	case "Ranged Damage": return "Ranged Dmg";
	case "Critical Hit Percent": return "Crit";
	case "Familiar Weight": return "Fam Wt";
	case "Familiar Experience": return "Fam Exp";
	case "Item Drop": return "Item";
	case "Meat Drop": return "Meat";
	case "Food Drop": return "Food";
	case "Booze Drop": return "Booze";
	case "Candy Drop": return "Candy";
	case "Pickpocket Chance": return "Pickpocket";
	case "Combat Rate": return "Combat";
	case "Adventure Underwater": return "Underwater";
	case "Hot Resistance": return "Hot Res";
	case "Cold Resistance": return "Cold Res";
	case "Spooky Resistance": return "Spooky Res";
	case "Stench Resistance": return "Stench Res";
	case "Sleaze Resistance": return "Sleaze Res";
	case "Hot Damage": return "Hot Dmg";
	case "Cold Damage": return "Cold Dmg";
	case "Spooky Damage": return "Spooky Dmg";
	case "Stench Damage": return "Stench Dmg";
	case "Sleaze Damage": return "Sleaze Dmg";
	case "Hot Spell Damage": return "Hot Spell";
	case "Cold Spell Damage": return "Cold Spell";
	case "Spooky Spell Damage": return "Spooky Spell";
	case "Stench Spell Damage": return "Stench Spell";
	case "Sleaze Spell Damage": return "Sleaze Spell";
	case "MP Regen Min": return "MP Regen";
	case "HP Regen Min": return "HP Regen";
	case "Mana Cost": return "Mana";
	case "Song Duration": return "Song";
	case "Effect Duration": return "Duration";
	case "Experience": return "Exp";
	case "Muscle Experience": return "Mus Exp";
	case "Mysticality Experience": return "Mys Exp";
	case "Moxie Experience": return "Mox Exp";
	case "Minstrel Level": return "Minstrel";
	case "Smithsness": return "Smith";
	case "Hobo Power": return "Hobo";
	case "Single Equip": return "Single";
	case "Lasts Until Rollover": return "Rollover";
	}
	return name;
}

// An Evaluated Modifiers string as plain text.
//
// For the places that can hold no markup at all -- a <select> option is the one
// this was written for. Noise and zeroes dropped, names shortened, in the order
// KoLmafia states them.
//
// `most` caps how many are named, since an option that runs off the end of the
// list it sits in helps nobody; 0 means all of them.
string bskModText(string evm, int most) {
	bskMod [int] mods;
	int n = 0;
	foreach i, raw in bskSplitMods(evm) {
		bskMod m = bskReadMod(raw);
		if (m.name == "" || bskModIsNoise(m.name) || bskModIsZero(m)) continue;
		mods[n] = m;
		n = n + 1;
	}

	buffer out;
	int shown = 0;
	foreach i, m in mods {
		if (most > 0 && shown >= most) {
			out.append(", ...");
			break;
		}
		if (shown > 0) out.append(", ");
		out.append(bskModShort(m.name));
		if (!m.flag && m.value != "") out.append(" " + m.value);
		shown = shown + 1;
	}
	return out.to_string();
}

string bskEffectModText(effect e, int most) {
	if (e == $effect[none]) return "";
	return bskModText(string_modifier("Effect:" + e, "Evaluated Modifiers"), most);
}

// An effect as one line of plain text: its name, then what it actually does.
//
// For the picker, and for the search, which matches against this -- so typing
// "Meat" finds the effects that GIVE meat rather than only the ones with Meat
// in their name.
//
// Four modifiers at most. An effect that does nine things makes an option wider
// than the list it sits in, and the first few are what you are choosing on.
string bskEffectLabel(effect e) {
	string mods = bskEffectModText(e, 4);
	return e.to_string() + (mods == "" ? "" : "  -  " + mods);
}

// --- Sorting by what you asked for ------------------------------------------

// The modifier a typed search is really about, or $modifier[none].
//
// "Meat" matches five of KoLmafia's 280 modifiers -- Drops Meat, Meat Bonus,
// Meat Drop, Meat Drop Penalty, Sporadic Meat Drop -- so this PICKS rather than
// guesses, and the page says which it picked so you can be more specific.
//
// Exact wins; then the shortest name that starts with what you typed, which
// takes "Meat Drop" over "Meat Bonus" and leaves "Meat Drop Penalty" alone;
// then the shortest that merely contains it.
modifier bskModifierFor(string wanted) {
	if (wanted == "") return $modifier[none];
	string want = wanted.to_lower_case();

	modifier starts = $modifier[none];
	modifier holds = $modifier[none];

	foreach m in $modifiers[] {
		string name = m.to_string().to_lower_case();
		if (name == want) return m;
		if (name.starts_with(want)) {
			if (starts == $modifier[none] || length(m.to_string()) < length(starts.to_string())) starts = m;
		} else if (name.contains_text(want)) {
			if (holds == $modifier[none] || length(m.to_string()) < length(holds.to_string())) holds = m;
		}
	}

	return starts != $modifier[none] ? starts : holds;
}

// numeric_modifier() BY NAME rather than by modifier value, because only some of
// KoLmafia's 280 modifiers are numeric and handing it one of the others -- Four
// Songs, Brimstone, anything boolean or string -- aborts the script with
// "numeric modifier required".
//
// In a relay script an abort is served as a bare 1-byte 404, indistinguishable
// from a missing file, so one search for a non-numeric modifier would kill the
// whole page.
//
// The string overload has no such edge: it answers 0.0 for a modifier that is
// not numeric and for a name that is not a modifier at all. A sort on one of
// those is a sort on zeroes, which is useless but harmless -- and the picker
// only ever offers modifiers the effects carry a value for, so it cannot
// happen from there.
float bskNumeric(effect e, modifier m) {
	return numeric_modifier(e, m.to_string());
}

// The modifiers your reachable effects actually carry a value for.
//
// Read out of each effect's own Evaluated Modifiers rather than by asking
// numeric_modifier about each of KoLmafia's 280 modifiers in turn. That scan is
// both slow and fatal: most of those modifiers are not numeric, and handing one
// of them over aborts the script -- which is the crash bskNumeric exists to
// avoid. Anything carrying a value here is numeric by construction, so the
// picker can only ever offer something sortable.
//
// Names come back in alphabetical order, ASH walking a string-keyed map in key
// order.
string [int] bskCarriedModifiers(boolean [effect] effects) {
	boolean [string] carried;

	foreach e in effects {
		foreach i, raw in bskSplitMods(string_modifier("Effect:" + e, "Evaluated Modifiers")) {
			bskMod m = bskReadMod(raw);
			// A flag has no number to sort on, and the noise ones are not shown
			// anywhere else either.
			if (m.name == "" || m.flag || m.value == "") continue;
			if (bskModIsNoise(m.name)) continue;
			carried[m.name] = true;
		}
	}

	string [int] names;
	foreach name in carried names[count(names)] = name;
	return names;
}

// How much of one modifier a busk hands you, counting every effect in it.
//
// SUMMED rather than taken at its best, because a busk giving +50% twice is
// worth more than one giving +50% once -- which is the whole question when you
// are picking a busk to do the Nuns with.
float bskMagnitude(int [effect] effects, modifier m) {
	if (m == $modifier[none]) return 0.0;
	float total = 0.0;
	foreach e in effects total = total + bskNumeric(e, m);
	return total;
}

// --- The same modifiers as a run of coloured boxes ---------------------------
//
// The text above is for a <select>; this is for a row. A busk hands you up to
// sixteen effects and the question is which busk to spend one of the day's five
// on, so the modifiers have to be scannable rather than merely present.
//
// A BOX IS NOT A BORDERED CHIP. It is the shortened name in a colour that says
// what KIND of thing it is, and the value in bold beside it. A row of them reads
// as one grey run -- "Mus +50%, Wpn Dmg +470, Init +50" -- and the numbers are
// what the eye is actually hunting for, so the numbers are what carry the
// weight.

// Which family a modifier belongs to, as a class the stylesheet colours.
//
// The five elements are matched by prefix, which catches Hot Damage, Hot
// Resistance and Hot Spell Damage without naming all fifteen.
string bskModElement(string name) {
	foreach el in $strings[hot, cold, spooky, stench, sleaze] {
		if (name.to_lower_case().starts_with(el)) return el;
	}
	switch (name) {
	case "Meat Drop":
		return "meat";
	case "Item Drop":
	case "Food Drop":
	case "Booze Drop":
	case "Candy Drop":
	case "Gear Drop":
	case "Hat Drop":
	case "Weapon Drop":
	case "Offhand Drop":
	case "Shirt Drop":
	case "Pants Drop":
	case "Accessory Drop":
	case "Hat / Pants Drop":
	case "Sprinkle Drop":
	case "Rubee Drop":
	case "Kruegerand Drop":
	case "Spleen Drop":
	case "Potion Drop":
	case "WarBear Item Drop":
		return "item";
	case "Monster Level":
	case "Monster Level Percent":
		return "ml";
	case "Muscle":
	case "Muscle Percent":
	case "Mysticality":
	case "Mysticality Percent":
	case "Moxie":
	case "Moxie Percent":
	case "All Attributes":
	case "All Attributes Percent":
	case "Experience":
	case "Muscle Experience":
	case "Mysticality Experience":
	case "Moxie Experience":
	case "Muscle Experience Percent":
	case "Mysticality Experience Percent":
	case "Moxie Experience Percent":
	case "Familiar Experience":
	case "Pasta Thrall Experience":
		return "stat";
	case "Maximum HP":
	case "Maximum HP Percent":
	case "Maximum MP":
	case "Maximum MP Percent":
	case "Maximum HP / MP":
	case "HP Regen Min":
	case "HP Regen Max":
	case "MP Regen Min":
	case "MP Regen Max":
	case "HP / MP Regen Min":
	case "HP / MP Regen Max":
		return "hpmp";
	case "Initiative":
		return "init";
	case "Damage Absorption":
	case "Damage Reduction":
	case "First Hit Damage Reduction":
		return "dadr";
	case "All Resistance":
	case "Prismatic Damage":
		return "prismatic";
	}
	return "";
}

// A value that reads as a number, and so should be bold.
//
// Ranges and thousands separators count: "5-10" and "+1,000" are numbers, and a
// leading sign is half of what the number is telling you. A name is not -- an
// effect that grants a skill carries its name here, and that is prose, which
// would read as shouting in bold.
boolean bskModIsNumber(string value) {
	matcher m = create_matcher("^[+-]?[0-9][0-9,]*(\\.[0-9]+)?(-[0-9][0-9,]*)?%?$", value);
	return m.find();
}

// WHETHER THIS NUMBER IS A PERCENTAGE, which KoLmafia does not say and which
// changes what the number means.
//
// "Weapon Damage Percent: +50" reads better as "Wpn Dmg +50%" than as a word
// nobody needs spelled out in a narrow column. And A DROP IS A PERCENTAGE TOO:
// "Item Drop: +10" means +10%, so a bare +10 beside a +5 that really is five
// points of Mysticality reads as the same kind of number when it is not.
//
// A flag is not a number, so it is never a percentage.
boolean bskModIsPercent(string name, boolean flag) {
	if (flag) return false;
	if (name.ends_with(" Percent")) return true;
	return name.ends_with(" Drop");
}

// A MODIFIER'S NAME AND VALUE ARE DATA, NOT MARKUP. Most are a word and a
// number, but KoLmafia hands back whatever KoL put there -- the legendary
// weapons keep a whole styled <span> in theirs -- so neither goes into the page
// as it arrives.
string bskModBox(string label, string value, string elem, boolean flag) {
	string cls = "bsk-m";
	if (elem != "") cls = cls + " bsk-m-" + elem;
	if (flag) cls = cls + " bsk-m-flag";

	buffer b;
	b.append("<span class=\"" + cls + "\">");
	b.append("<span class=\"bsk-m-l\">" + smsAttr(label) + "</span>");
	if (!flag && value != "") {
		string vcls = bskModIsNumber(value) ? "bsk-m-v bsk-m-num" : "bsk-m-v";
		b.append("<span class=\"" + vcls + "\">" + smsAttr(value) + "</span>");
	}
	b.append("</span>");
	return b.to_string();
}

// Where a name sits in a list of modifiers, or -1.
int bskIndexOfMod(bskMod [int] mods, string name) {
	foreach i, m in mods {
		if (m.name == name) return i;
	}
	return -1;
}

// The earliest place any of these names appears, for putting a fold where the
// first of the things it replaces was.
//
// `boolean [string]` because that is what a $strings[...] plural constant IS --
// a set keyed by the name, not a list. Declared as `string [int]` it compiles
// and then fails to resolve the call, naming a signature nobody wrote.
int bskFirstOf(bskMod [int] mods, boolean [string] names) {
	int at = -1;
	foreach name in names {
		int here = bskIndexOfMod(mods, name);
		if (here >= 0 && (at < 0 || here < at)) at = here;
	}
	return at;
}

// An Evaluated Modifiers string as boxes, WITHOUT THE RUN AROUND THEM, so that a
// caller showing several effects at once can put every box in one run -- which
// is what makes the comma between them work: the comma belongs to the box before
// it, so a box that ends its own run has none, and two runs side by side touch.
//
// THREE FOLDS, AND NO MORE. Where an effect grants all three stats, or all five
// resistances, by the same amount, KoLmafia states them separately and the row
// then carries "Mus +20, Mox +20, Mys +20" -- three boxes saying one fact. Those
// become "All Attr +20". The same for the percentage trio and for the five
// resistances.
//
// The folds matter because a ten-effect busk is being compared against another
// ten-effect busk at a glance, and three boxes where one would do is three times
// the width for the same information. They apply only when every member is
// present AND equal: an effect granting Muscle +20 and Moxie +10 is two
// different facts and stays two boxes.
//
// FOLDED ON THE NAME KoLMAFIA GAVE, not on the shortened one: "Muscle Percent"
// and "Muscle" shorten to the same label and are not the same modifier, so a
// fold keyed on the label would match one against the other.
string bskModBoxesBare(string evm) {
	bskMod [int] mods;
	// What each one will be drawn as, worked out once: the shortened label, the
	// value with its quotes off and its percent sign on, and the family.
	string [int] label;
	string [int] value;
	string [int] elem;

	int n = 0;
	foreach i, raw in bskSplitMods(evm) {
		bskMod m = bskReadMod(raw);
		if (m.name == "" || bskModIsNoise(m.name) || bskModIsZero(m)) continue;

		string name = m.name;
		boolean percent = bskModIsPercent(name, m.flag);
		if (name.ends_with(" Percent")) name = name.substring(0, name.length() - 8);

		// A QUOTED VALUE IS A NAME, NOT A NUMBER: the skill an item grants, or an
		// effect it gives on its own -- worth saying, not worth the quotes.
		string v = m.value;
		if (v.starts_with("\"") && v.ends_with("\"") && v.length() > 1) {
			v = v.substring(1, v.length() - 1);
		}

		mods[n] = m;
		label[n] = bskModShort(name);
		value[n] = v + (percent ? "%" : "");
		elem[n] = bskModElement(name);
		n = n + 1;
	}
	if (count(mods) == 0) return "";

	boolean [int] folded;
	string [int] foldbox;

	// Every member present, and all of them the same value.
	void foldSame(boolean [string] names, string said, string family) {
		string shared = "";
		foreach name in names {
			int at = bskIndexOfMod(mods, name);
			if (at < 0) return;
			if (shared == "") shared = value[at];
			else if (value[at] != shared) return;
		}
		int first = bskFirstOf(mods, names);
		if (first < 0) return;
		foreach name in names {
			folded[bskIndexOfMod(mods, name)] = true;
		}
		foldbox[first] = bskModBox(said, shared, family, false);
	}

	foldSame($strings[Muscle, Mysticality, Moxie], "All Attr", "stat");
	foldSame($strings[Muscle Percent, Mysticality Percent, Moxie Percent], "All Attr", "stat");
	foldSame($strings[Hot Resistance, Cold Resistance, Spooky Resistance,
		Stench Resistance, Sleaze Resistance], "All Res", "prismatic");

	buffer out;
	foreach i, m in mods {
		if (foldbox contains i) {
			out.append(foldbox[i]);
			continue;
		}
		if (folded contains i) continue;
		out.append(bskModBox(label[i], value[i], elem[i], m.flag));
	}
	return out.to_string();
}

// One effect's modifiers, as a run of their own.
string bskModBoxes(string evm) {
	string boxes = bskModBoxesBare(evm);
	if (boxes == "") return "";
	return "<span class=\"bsk-mods-run\">" + boxes + "</span>";
}

string bskEffectBoxes(effect e) {
	if (e == $effect[none]) return "";
	return bskModBoxes(string_modifier("Effect:" + e, "Evaluated Modifiers"));
}

// A turn count, in the one shape every row here uses.
string bskTurns(int turns) {
	return "(" + turns + ")";
}
