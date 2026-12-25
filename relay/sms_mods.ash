// sms_mods.ash -- what an effect does, as a line of text, and which modifier a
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
record smsMod {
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
boolean smsModIsNoise(string name) {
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
boolean smsModIsZero(smsMod m) {
	if (m.flag) return false;
	string v = m.value;
	if (v.starts_with("\"")) return false;
	return v.to_float() == 0.0 && v != "" && !v.contains_text("/");
}

// KoLmafia separates modifiers with ", " and ALSO puts ", " inside quoted
// values -- `Familiar Effect: "atk, MP regen, cap 25"` is one modifier, not
// three -- so this walks the string and only splits outside the quotes.
// split_string(evm, ", ") gets that wrong on every effect that carries one.
string [int] smsSplitMods(string evm) {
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
smsMod smsReadMod(string text) {
	smsMod m;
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
string smsModShort(string name) {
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
string smsModText(string evm, int most) {
	smsMod [int] mods;
	int n = 0;
	foreach i, raw in smsSplitMods(evm) {
		smsMod m = smsReadMod(raw);
		if (m.name == "" || smsModIsNoise(m.name) || smsModIsZero(m)) continue;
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
		// DECODED BUT NOT ESCAPED: this is text, and its callers put it into a
		// title or an option where they escape it themselves. The decode belongs
		// here all the same -- the search matches against this string, and a
		// reader typing the real character would never match the entity.
		out.append(smsPlain(smsModShort(m.name)));
		if (!m.flag && m.value != "") out.append(" " + smsPlain(m.value));
		shown = shown + 1;
	}
	return out.to_string();
}

string smsEffectModText(effect e, int most) {
	if (e == $effect[none]) return "";
	return smsModText(string_modifier("Effect:" + e, "Evaluated Modifiers"), most);
}

// An effect as one line of plain text: its name, then what it actually does.
//
// For the picker, and for the search, which matches against this -- so typing
// "Meat" finds the effects that GIVE meat rather than only the ones with Meat
// in their name.
//
// Four modifiers at most. An effect that does nine things makes an option wider
// than the list it sits in, and the first few are what you are choosing on.
string smsEffectLabel(effect e) {
	string mods = smsEffectModText(e, 4);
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
modifier smsModifierFor(string wanted) {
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
float smsNumeric(effect e, modifier m) {
	return numeric_modifier(e, m.to_string());
}

// The modifiers your reachable effects actually carry a value for.
//
// Read out of each effect's own Evaluated Modifiers rather than by asking
// numeric_modifier about each of KoLmafia's 280 modifiers in turn. That scan is
// both slow and fatal: most of those modifiers are not numeric, and handing one
// of them over aborts the script -- which is the crash smsNumeric exists to
// avoid. Anything carrying a value here is numeric by construction, so the
// picker can only ever offer something sortable.
//
// Names come back in alphabetical order, ASH walking a string-keyed map in key
// order.
string [int] smsCarriedModifiers(boolean [effect] effects) {
	boolean [string] carried;

	foreach e in effects {
		foreach i, raw in smsSplitMods(string_modifier("Effect:" + e, "Evaluated Modifiers")) {
			smsMod m = smsReadMod(raw);
			// A flag has no number to sort on, and the noise ones are not shown
			// anywhere else either.
			if (m.name == "" || m.flag || m.value == "") continue;
			if (smsModIsNoise(m.name)) continue;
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
float smsMagnitude(int [effect] effects, modifier m) {
	if (m == $modifier[none]) return 0.0;
	float total = 0.0;
	foreach e in effects total = total + smsNumeric(e, m);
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
string smsModElement(string name) {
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
boolean smsModIsNumber(string value) {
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
boolean smsModIsPercent(string name, boolean flag) {
	if (flag) return false;
	if (name.ends_with(" Percent")) return true;
	return name.ends_with(" Drop");
}

// A MODIFIER'S NAME AND VALUE ARE DATA, NOT MARKUP. Most are a word and a
// number, but KoLmafia hands back whatever KoL put there -- the legendary
// weapons keep a whole styled <span> in theirs -- so neither goes into the page
// as it arrives.
string smsModBox(string label, string value, string elem, boolean flag) {
	string cls = "sms-m";
	if (elem != "") cls = cls + " sms-m-" + elem;
	if (flag) cls = cls + " sms-m-flag";

	buffer b;
	b.append("<span class=\"" + cls + "\">");
	// smsName, NOT smsAttr. A modifier's value is often a NAME -- the effect an
	// item grants, the skill it gives, a familiar's effect -- and KoLmafia stores
	// a good few of those with their entities in. Escaped without decoding, the
	// row said "L'instinct F&eacute;lin" in as many words. The label goes the same
	// way for the same reason and because one rule here is easier to keep than two.
	b.append("<span class=\"sms-m-l\">" + smsName(label) + "</span>");
	if (!flag && value != "") {
		string vcls = smsModIsNumber(value) ? "sms-m-v sms-m-num" : "sms-m-v";
		b.append("<span class=\"" + vcls + "\">" + smsName(value) + "</span>");
	}
	b.append("</span>");
	return b.to_string();
}

// Where a name sits in a list of modifiers, or -1.
int smsIndexOfMod(smsMod [int] mods, string name) {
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
int smsFirstOf(smsMod [int] mods, boolean [string] names) {
	int at = -1;
	foreach name in names {
		int here = smsIndexOfMod(mods, name);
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
string smsModBoxesBare(string evm) {
	smsMod [int] mods;
	// What each one will be drawn as, worked out once: the shortened label, the
	// value with its quotes off and its percent sign on, and the family.
	string [int] label;
	string [int] value;
	string [int] elem;

	int n = 0;
	foreach i, raw in smsSplitMods(evm) {
		smsMod m = smsReadMod(raw);
		if (m.name == "" || smsModIsNoise(m.name) || smsModIsZero(m)) continue;

		string name = m.name;
		boolean percent = smsModIsPercent(name, m.flag);
		if (name.ends_with(" Percent")) name = name.substring(0, name.length() - 8);

		// A QUOTED VALUE IS A NAME, NOT A NUMBER: the skill an item grants, or an
		// effect it gives on its own -- worth saying, not worth the quotes.
		string v = m.value;
		if (v.starts_with("\"") && v.ends_with("\"") && v.length() > 1) {
			v = v.substring(1, v.length() - 1);
		}

		mods[n] = m;
		label[n] = smsModShort(name);
		value[n] = v + (percent ? "%" : "");
		elem[n] = smsModElement(name);
		n = n + 1;
	}
	if (count(mods) == 0) return "";

	boolean [int] folded;
	string [int] foldbox;

	// Every member present, and all of them the same value.
	void foldSame(boolean [string] names, string said, string family) {
		string shared = "";
		foreach name in names {
			int at = smsIndexOfMod(mods, name);
			if (at < 0) return;
			if (shared == "") shared = value[at];
			else if (value[at] != shared) return;
		}
		int first = smsFirstOf(mods, names);
		if (first < 0) return;
		foreach name in names {
			folded[smsIndexOfMod(mods, name)] = true;
		}
		foldbox[first] = smsModBox(said, shared, family, false);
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
		out.append(smsModBox(label[i], value[i], elem[i], m.flag));
	}
	return out.to_string();
}

// One effect's modifiers, as a run of their own.
string smsModBoxes(string evm) {
	string boxes = smsModBoxesBare(evm);
	if (boxes == "") return "";
	return "<span class=\"sms-mods-run\">" + boxes + "</span>";
}

string smsEffectBoxes(effect e) {
	if (e == $effect[none]) return "";
	return smsModBoxes(string_modifier("Effect:" + e, "Evaluated Modifiers"));
}

// A turn count, in the one shape every row here uses.
string smsTurns(int turns) {
	return "(" + turns + ")";
}

// --- Several effects at once ----------------------------------------------
//
// Everything above answers for ONE evaluated-modifier string. A mood is a set
// of effects kept up together, and what it comes to is their sum -- not one
// run of boxes per effect, which would say "+20% Item" three times and leave
// the reader to add up. So the strings are summed first and the sum is then
// drawn through exactly the same box code, which is why none of the drawing
// above had to change to serve a second page.

// Whether a value is a number this can add, rather than a name or a word.
boolean smsModValueAdds(string value) {
	matcher m = create_matcher("^[+-]?[0-9]+(\\.[0-9]+)?$", value);
	return m.find();
}

// Two values of the same modifier, combined the way KoLmafia itself combines
// them -- which for several of them is not addition.
//
// EVERY CASE HERE IS A REAL RULE FROM MAFIA'S OWN CODE, not a guess at what
// seems fair, and each one would otherwise overstate what a mood does:
//
//   Mana Cost              floors at -3: mafia caps the discount there, so
//                          three casts of a -1 effect is -3 and a fourth is
//                          still -3.
//   Familiar Weight Percent  does NOT stack. Every source of it in the game is
//                          NEGATIVE (-wt%), they do not combine, and the most
//                          negative one applies -- which mafia implements as
//                          "keep whichever is smaller". Mafia's own comment on
//                          that case reads "this seems extremely fragile", and
//                          a POSITIVE value is a case it does not handle: it
//                          falls through and leaves the running total alone.
//                          Reproduced exactly rather than improved on, because
//                          a page showing a number mafia will not use would be
//                          wrong in the more convincing direction.
//   the three Limits       a limit of 0 means "no limit", and two real limits
//                          mean the LOWER one binds.
//   Familiar Action Bonus  caps at 100, being a percentage chance.
//
// Anything not named here adds, which is the ordinary case.
float smsCombineMod(string name, float running, float next) {
	switch (name) {
	case "Mana Cost":
		return (running + next) < -3.0 ? -3.0 : running + next;
	case "Familiar Weight Percent":
		return running > next ? next : running;
	case "Muscle Limit":
	case "Mysticality Limit":
	case "Moxie Limit":
		return next <= 0.0 ? running
			: ((running == 0.0 || running > next) ? next : running);
	case "Familiar Action Bonus":
		return (running + next) > 100.0 ? 100.0 : running + next;
	}
	return running + next;
}

// A summed value as text. Whole numbers lose the ".0" ASH would otherwise
// write, and a sum keeps its leading "+" only if the parts carried one --
// "+20" and "20" mean the same number but not the same thing to a reader.
string smsModValueText(float sum, boolean signed) {
	int whole = sum.to_int();
	string body = (sum == whole.to_float()) ? whole.to_string() : sum.to_string();
	return (signed && sum > 0.0) ? "+" + body : body;
}

// Several evaluated-modifier strings as one, in first-seen order.
//
// Nothing is filtered here: noise and zeroes are dropped by smsModBoxesBare
// when the result is drawn, the same as for a single effect. Summing first and
// filtering later is deliberate -- two effects whose values cancel to zero
// should disappear, and they only can if the zero is reached before the filter
// runs.
//
// A modifier whose value is NOT a number (a skill name, a granted effect) is
// kept as it is, and a second, different one of the same name goes to the tail
// rather than overwriting the first -- a mood granting two different skills
// should say both.
string smsSumMods(string [int] evms) {
	string [int] order;
	int n = 0;

	float [string] total;
	boolean [string] signed;
	string [string] raw;
	boolean [string] flag;

	string [int] tail;
	int t = 0;

	foreach i, evm in evms {
		foreach j, piece in smsSplitMods(evm) {
			smsMod m = smsReadMod(piece);
			if (m.name == "") continue;

			// A flag is either there or not; a second one says nothing more.
			if (m.flag) {
				if (flag contains m.name) continue;
				flag[m.name] = true;
				order[n] = m.name;
				n = n + 1;
				continue;
			}

			if (!(total contains m.name) && !(raw contains m.name)) {
				order[n] = m.name;
				n = n + 1;
				if (smsModValueAdds(m.value)) {
					total[m.name] = smsCombineMod(m.name, 0.0, m.value.to_float());
					signed[m.name] = m.value.starts_with("+");
				} else {
					raw[m.name] = m.value;
				}
				continue;
			}

			if (total contains m.name && smsModValueAdds(m.value)) {
				total[m.name] = smsCombineMod(m.name, total[m.name], m.value.to_float());
				continue;
			}
			if (raw contains m.name && raw[m.name] == m.value) continue;

			tail[t] = m.name + ": " + m.value;
			t = t + 1;
		}
	}

	buffer out;
	boolean first = true;
	foreach i, name in order {
		if (!first) out.append(", ");
		if (flag contains name) out.append(name);
		else if (total contains name) {
			out.append(name + ": " + smsModValueText(total[name], signed[name]));
		} else out.append(name + ": " + raw[name]);
		first = false;
	}
	foreach i, piece in tail {
		if (!first) out.append(", ");
		out.append(piece);
		first = false;
	}
	return out.to_string();
}

// --- What an effect says that its modifiers do not -------------------------

// An effect's enchantment text with the markup taken out, for the part of it
// that is prose rather than a modifier.
//
// Some effects do something no modifier can state -- "Regenerate 10-20 HP per
// Adventure", "Your familiar will occasionally pay attention". The boxes
// above show nothing for those, so a mood built on them would come out blank
// and look like it did nothing.
//
// THE FIRST REPLACE IS NOT REDUNDANT: a tag sitting between two words with no
// space, as KoLmafia's own enchantment text often has, becomes a space rather
// than nothing, so "<b>Muscle</b>and" does not come out as "Muscleand".
string smsNoteText(string note) {
	if (note == "") return "";

	matcher joins = create_matcher("(?<=\\S)<[^>]*>(?=\\w)", note);
	string plain = joins.replace_all(" ");

	matcher tags = create_matcher("<[^>]*>", plain);
	plain = tags.replace_all("");

	matcher gap = create_matcher("\\s+", plain);
	plain = gap.replace_all(" ");

	while (plain.starts_with(" ")) plain = plain.substring(1, plain.length());
	while (plain.ends_with(" ")) plain = plain.substring(0, plain.length() - 1);
	return plain;
}

// That prose as a box of its own, shaped like the modifier boxes beside it: a
// flag box, since there is no number to put in a value slot.
string smsProseBox(string text, string elem) {
	if (text == "") return "";
	string cls = "sms-m sms-m-flag sms-m-prose";
	if (elem != "") cls = cls + " sms-m-" + elem;
	return "<span class=\"" + cls + "\"><span class=\"sms-m-l\">"
		+ smsAttr(smsPlain(text)) + "</span></span>";
}

// Every modifier of several effects, summed, as one run of boxes -- with each
// effect's prose said once however many of them say it.
//
// Keyed on the note's TEXT and not on the effect, because two effects
// commonly carry the same sentence and a mood holding both should say it once.
string smsEffectsBoxes(int [effect] effects) {
	string [int] evms;
	int n = 0;
	buffer notes;
	boolean [string] said;

	foreach e in effects {
		if (e == $effect[none]) continue;
		evms[n] = string_modifier("Effect:" + e, "Evaluated Modifiers");
		n = n + 1;

		string note = smsNoteText(e.enchantment_text);
		if (note == "" || said contains note) continue;
		said[note] = true;

		string elem = "";
		foreach el in $strings[hot, cold, spooky, stench, sleaze] {
			if (note.to_lower_case().contains_text(el + " damage")) { elem = el; break; }
		}
		notes.append(smsProseBox(note, elem));
	}

	string boxes = smsModBoxesBare(smsSumMods(evms));
	if (boxes == "" && notes.to_string() == "") return "";
	return "<span class=\"sms-mods-run\">" + notes.to_string() + boxes + "</span>";
}

// The same boxes, running on from what precedes them instead of taking a line.
//
// A row's lead is one line of text that happens to hold modifier boxes, so a
// prose box taking a line of its own there breaks the lead in half. Inline, the
// prose reads as one more item in the list and gets the comma every other pair
// of modifiers has. The boxes themselves stay nowrap, so a wrap still lands
// between modifiers wherever it can.
//
// A SWAP OF THE WRAPPER'S CLASS, not a second renderer: what differs is three
// rules in the stylesheet, and anything more would be two ways of drawing the
// same boxes that have to be kept agreeing.
string smsInline(string boxes) {
	if (boxes == "") return "";
	return boxes.replace_string("class=\"sms-mods-run\"",
		"class=\"sms-mods-run sms-mods-inline\"");
}

// --- One ITEM's row, rather than one effect's --------------------------------
//
// Everything above answers for an effect: a run of boxes built from one
// Evaluated Modifiers string. An item's row wants three things at once, and a
// line built only from modifiers drops the most useful of them.

// What an item costs and gives as a consumable.
//
// NONE OF THIS IS A MODIFIER. Fullness, inebriety, spleen, the level it asks
// for and the adventures it yields are fields on the item, so "Evaluated
// Modifiers" says nothing whatsoever about any of them -- which is why a food's
// boxes have to be built here rather than parsed like the rest.
//
// NO WINE OR MARTINI ARITHMETIC, and that is a decision rather than an omission.
// The place this came from tints a drink's boxes and carries a second reading
// for the Ode to Booze, because a pinky ring is worth 12.5% more adventures on
// a wine and a tuxedo shirt 1-3 more on a martini. Every one of those is a
// BOOZE rule, and the page that wanted this draws candy: measured against
// KoLmafia's items.txt, of the 261 items carrying a candy flag, 27 are food and
// NOT ONE is booze. Carrying the arithmetic would be carrying a branch nothing
// here can reach, and a reader would have to work that out for themselves.
string smsConsBoxes(item it) {
	boolean food = it.fullness > 0;
	boolean booze = it.inebriety > 0;
	boolean spleen = it.spleen > 0;
	boolean adv = it.adventures != "" && it.adventures != "0";
	if (!(food || booze || spleen || adv)) return "";

	buffer b;
	if (it.levelreq > 1) b.append(smsModBox("Lvl", it.levelreq.to_string(), "", false));
	if (food) b.append(smsModBox("Food", it.fullness.to_string(), "", false));
	if (booze) b.append(smsModBox("Drink", it.inebriety.to_string(), "", false));
	if (spleen) b.append(smsModBox("Spleen", it.spleen.to_string(), "", false));
	if (adv) b.append(smsModBox("Adv", it.adventures, "", false));
	return b.to_string();
}

// Everything one item's row should say, in one run of boxes: what it costs and
// gives, then its own enchantments, then what the effect it grants does, then
// whatever its enchantment text says that no modifier carries.
//
// THE EFFECT IS THE POINT on a page about spending consumables. Of the 88 kinds
// of candy on the account this was measured against, 74 are potions with an
// effect of their own, so
// synthesising one destroys that potion -- and a row that showed only the
// candy's own modifiers would say nothing at all about 74 of them, because a
// potion's modifiers live on the effect it grants rather than on the item.
//
// BARE PIECES, WRAPPED ONCE. smsModBoxesBare() is the reason this is eleven
// lines: the version this was taken from built three wrapped runs and then
// spliced the wrappers back out of each other with replace_string, because the
// only entry point it had returned wrapped markup. Composing bare and wrapping
// at the end cannot produce a stray wrapper at all.
//
// NO CACHE, DELIBERATELY, and the numbers are the argument rather than the
// feeling. The library this came from memoises the answer against a character
// stamp, because the clan stash asks it for 2,934 items at once. Measured here
// instead, over 88 candies, three passes in one session: 111 ms, then 46, then
// 28. KoLmafia does its own caching underneath -- the cost falls by a factor of
// four on its own -- so a page load pays something between 30 ms and, once
// after a restart, 110. A 249-candy pass -- which is what candy_for_tier(2)
// answers with no flags, and so 12 short of every spaded candy -- is 97 ms warm.
//
// A stamped static would take the warm case to nothing and buy back about
// 30 ms, and it would bring with it the bug the stamp exists to prevent.
// Evaluated Modifiers is evaluated against the CHARACTER, not the item: the
// same item is worth +208 Moxie at level 52 and +4 at level 1. A cache that
// holds yesterday's numbers until the character happens to level up looks
// exactly like the change not working, and that is a poor trade for 30 ms.
// An Evaluated Modifiers string with the named modifiers taken out, put back
// together exactly as KoLmafia wrote it: smsSplitMods keeps each piece's own
// quotes and the leading space KoLmafia's ", " separator leaves, so joining on a
// bare comma reproduces the original. Dropping the first piece leaves the next
// one holding a leading space, which smsReadMod trims anyway.
//
// Here rather than in smsModIsNoise, which drops a name EVERYWHERE: "Effect" and
// "Effect Duration" are noise only on the item that grants the effect, because
// that is the one place something else is about to say them properly.
string smsEvmWithout(string evm, boolean [string] drop) {
	buffer out;
	boolean first = true;
	foreach i, raw in smsSplitMods(evm) {
		if (drop contains smsReadMod(raw).name) continue;
		if (!first) out.append(",");
		out.append(raw);
		first = false;
	}
	return out.to_string();
}

// THE EFFECT AN ITEM GRANTS, named rather than boxed.
//
// KoLmafia hands "Effect" and "Effect Duration" over as two ordinary modifiers,
// and a box each is what they had been getting: "Effect Sugar Rush, Duration 100"
// sitting in the same grey run as "Lvl 2" and "Food 1", reading as two more
// numbers among the stats. It is the one item on that row that is a THING -- it
// has a wiki page, it has a length, and the boxes after it are ITS modifiers
// rather than the item's.
//
// So it takes the shape Beret Busking already gives an effect: the name, linked,
// then its turns in parentheses through smsTurns, then what it does. One shape
// for an effect wherever an effect is drawn.
//
// smsPlain for the name, because KoLmafia stores a good few of them HTML-encoded
// in statuseffects.txt ("L'instinct F&eacute;lin") and a box's value is escaped
// rather than decoded, so the entity had been showing literally on the page. The
// raw name still goes to the caller's lookups; only what a reader sees is decoded.
string smsEffectGiven(string name, int turns) {
	if (name == "") return "";
	string plain = smsPlain(name);

	buffer b;
	b.append("<span class=\"sms-m-eff\">");
	// NOT BOLD, which is where this parts company with Beret Busking. There the
	// effect IS the row and bold is right; here the row is an item, whose name is
	// already a bold wiki link one line up, and a second bold blue name directly
	// under it reads as a second item rather than as what the first one gives you.
	// The link colour alone is enough to mark it as a name among the numbers.
	b.append("<a class=\"sms-wiki\" target=\"_blank\" referrerpolicy=\"no-referrer\""
		+ " href=\"" + smsAttr(smsWikiSearch(plain)) + "\">" + smsAttr(plain) + "</a>");
	if (turns > 0) {
		b.append(" <span class=\"sms-turns\">" + smsTurns(turns) + "</span>");
	}
	b.append("</span>");
	return b.to_string();
}

string smsBoxesFor(item it) {
	if (it == $item[none]) return "";

	string gives = string_modifier(it, "Effect");

	buffer b;
	b.append(smsConsBoxes(it));

	// The item's own modifiers, minus the pair smsEffectGiven is about to say
	// properly -- and minus them only when there IS an effect to name.
	//
	// AN "Effect Duration" WITH NO "Effect" IS NOT A GAP IN THE DATA. Nine items
	// in KoLmafia carry one, and they are the items that do not grant an effect at
	// all: the thyme jelly donut and Temps Tempranillo extend one of your current
	// effects, randomly chosen, by five turns, and the Vintner wine and chaos
	// popcorn give something KoLmafia cannot name in advance. So the lone box
	// stays, saying the number KoLmafia actually recorded, rather than being
	// dressed up as a grant that is not happening.
	string own = string_modifier("Item:" + it, "Evaluated Modifiers");
	if (gives != "") own = smsEvmWithout(own, $strings[Effect, Effect Duration]);
	b.append(smsModBoxesBare(own));

	if (gives != "") {
		b.append(smsEffectGiven(gives, numeric_modifier(it, "Effect Duration").to_int()));
		b.append(smsModBoxesBare(string_modifier("Effect:" + gives, "Evaluated Modifiers")));
	}

	// Last, and prose: it is what the item says about itself in words, which is
	// where the things no modifier carries end up.
	b.append(smsProseBox(smsNoteText(it.enchantment_text), ""));

	if (b.length() == 0) return "";
	return "<span class=\"sms-mods-run\">" + b.to_string() + "</span>";
}

// --- A consumable's quality --------------------------------------------------
//
// The class that colours a name, and the number that orders a column by it.
//
// WORTH KNOWING BEFORE YOU LOOK FOR IT: most candy has no quality at all.
// Quality belongs to food, booze and spleen items, and most candy is a potion.
// Counted through KoLmafia itself over every spaded candy -- candy_for_tier(2,
// 6), which is 261 of them: 235 carry no quality, 16 are good, 6 EPIC, 2
// awesome, 1 crappy and 1 decent. So this answers "" for nine rows in ten,
// correctly. That is not a reason to leave it out -- the 26 that do carry one
// are exactly the candies where spending it costs you a meal as well as a
// spleen.
//
// THE FLAGS ARGUMENT IS NOT OPTIONAL IN PRACTICE. candy_for_tier(2) with no
// flags answers 249 rather than 261, because its default quietly drops the 12
// chocolates -- and an earlier draft of this comment counted that subset and
// called it every candy. If a count here ever has to be taken again, pass the 6.
//
// THREE TIERS NO CANDY HAS, checked rather than assumed, so the next reader
// knows they were seen: KoLmafia also reports "???" (9 items), "drippy" (5) and
// "quest" (2), and not one of them is a candy. They fall through to "", which
// is right for the two that are not a quality judgement at all and is at worst
// a missing colour for drippy.
string smsQualityClass(item it) {
	switch (it.quality) {
	case "EPIC":    return "sms-q-epic";
	case "awesome": return "sms-q-awesome";
	case "good":    return "sms-q-good";
	case "crappy":  return "sms-q-crappy";
	}

	// DECENT GETS NO COLOUR, because KoL gives it none: it is the unremarkable
	// middle, and painting it would say something the game does not.

	// Above EPIC, KoL keeps piling the word on -- super EPIC (26 items), super
	// ultra EPIC (20), super ultra mega EPIC (14) and super ultra mega turbo
	// EPIC (17). One more purple for all of them would say exactly what EPIC
	// already says, so they get the prismatic treatment the modifier boxes
	// already use. Matched on the ending rather than listed, so a fifth helping
	// of the adjective arrives looking right without this being edited.
	//
	// NO CANDY IS ANY OF THEM, so the page this was written for cannot reach
	// this line. It stays because this is a shared library and the next page to
	// use it may draw food, where 77 items are.
	if (it.quality.ends_with("EPIC")) return "sms-q-superepic";
	return "";
}

// Worst to best, as a number a column can sort on. 0 for anything with no
// quality, which puts the 234 candies that are not consumables together at one
// end rather than scattered through the order.
int smsQualityRank(item it) {
	switch (it.quality) {
	case "crappy": return 1;
	case "decent": return 2;
	case "good": return 3;
	case "awesome": return 4;
	}
	if (!it.quality.ends_with("EPIC")) return 0;
	// "EPIC" is 5; each extra word above it is one more, so the ranks beyond
	// EPIC order themselves without this needing to know their names.
	return 5 + count(it.quality.split_string(" ")) - 1;
}
