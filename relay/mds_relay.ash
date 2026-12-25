// mds_relay.ash -- what is in KoLmafia's moods, and what you could put in one.
//
// A mood is a list of triggers KoLmafia runs between adventures to keep buffs
// up. The only places to see or change one are the Swing window and the gCLI,
// neither of which is reachable from a browser, so this file is the reading
// half of a page that is: the moods, their triggers, what each trigger's effect
// actually does, and which of your spells you could add.
//
// NOTHING IS IMPORTED HERE, and that is not an accident worth losing: every
// answer below comes out of KoLmafia's own tables through stock ASH. The page
// that draws this needs a stylesheet and the modifier boxes; the thinking does
// not, so it can be read, tested and argued with on its own.
//
// EVERYTHING HERE IS SHAPED BY WHAT KOLMAFIA EXPOSES, which is very little.
// The four facts this file is built on:
//
//   get_moods()    names only. No triggers, and no "extends" parents.
//   mood_list()    the CURRENT mood's triggers, and only those.
//   the file       settings/<user>_moods.txt is refused by DataFileCache:
//                  a read of anything whose parent is settings/ returns empty,
//                  on purpose. There is no reading round mood_list().
//   writing        no ASH function writes a mood. Everything is cli_execute.
//
// So reading every mood means walking them with `mood <name>`, which moves
// `currentMood` -- a real setting that decides what KoLmafia does between
// adventures. mdsReadAll() below puts it back and checks that it did.

// ASH has no trim(). A matcher that eats leading and trailing whitespace in one
// pass, which is this repo's idiom for it.
string mdsTrim(string s) {
	return create_matcher("^\\s+|\\s+$", s).replace_all("");
}

// --- The model -------------------------------------------------------------

// One trigger, as mood_list() gives it and as this page needs it.
//
// `kind` is this file's classification, not KoLmafia's: KoLmafia has three
// trigger TYPES and says nothing about whether an action is a spell you could
// have picked from a list. The page edits spells and shows everything else, so
// that distinction has to exist somewhere, and it is here rather than in the
// page so the page cannot disagree with the endpoint about it.
record mdsTrigger {
	string type;      // lose_effect | gain_effect | unconditional
	string name;      // the effect's name, "" for unconditional
	string action;    // the action text, exactly as KoLmafia holds it
	effect eff;       // name resolved, or $effect[none]
	skill sk;         // the skill a "cast" action names, or $skill[none]
	string kind;      // spell | uneffect | other | broken
	string why;       // for broken: what is wrong with it
};

record mdsInfo {
	string name;
	boolean current;
	// Whether `mood <name>` actually selected it, and so whether the triggers
	// below are this mood's. See mdsReadAll for why that is a question.
	boolean readable;
	mdsTrigger [int] triggers;
};

// A spell worth offering: one you know, that is not a combat skill, and that
// grants an effect. One of these per EFFECT, not per skill -- see mdsCastable.
record mdsSpell {
	skill sk;
	effect eff;
	int mp;
	int turns;
	// This skill grants more than one effect, so which one a cast gives you
	// depends on what you have equipped. The page says so once rather than
	// per option, because it cannot tell which of the pair is the bare one.
	boolean variant;
};

// --- Parsing a trigger -----------------------------------------------------

// mood_list() formats a trigger as "<type> | <name> | <action>", joined with
// " | " in RuntimeLibrary. The action is the only field that could itself
// contain that sequence, so the line is cut at the FIRST two separators and
// everything after the second is the action -- rather than splitting on " | "
// and hoping for three pieces.
//
// An unconditional trigger has no effect, and RuntimeLibrary writes Java's
// null through to the string, so the name arrives as the four letters "null".
string [int] mdsCut(string line) {
	string [int] out;
	int a = line.index_of(" | ");
	if (a < 0) {
		out[0] = line;
		return out;
	}
	int b = line.index_of(" | ", a + 3);
	out[0] = line.substring(0, a);
	if (b < 0) {
		out[1] = line.substring(a + 3);
		return out;
	}
	out[1] = line.substring(a + 3, b);
	out[2] = line.substring(b + 3);
	return out;
}

// The skill a "cast" action names, if it names one.
//
// MoodTrigger normalises every cast action into "cast <count> <Skill Name>",
// optionally followed by " ^ <Effect Name>" to say which effect was wanted when
// a skill's name and its effect's differ. So the skill is what sits between the
// count and that marker.
//
// IT CAN NAME NOTHING, and a real mood in the wild does: a trigger reading
// "lose_effect best pals => cast 1 null", because Best Pals comes from familiar
// equipment and KoLmafia had no skill to write there. That is what the broken
// kind below is for -- the trigger is real, it is in the file, and it can never
// fire. A page that quietly dropped it would be hiding a line you would have to
// go to the gCLI to find.
skill mdsCastSkill(string action) {
	if (!action.starts_with("cast ")) return $skill[none];

	string rest = action.substring(5);
	int caret = rest.index_of(" ^ ");
	if (caret >= 0) rest = rest.substring(0, caret);

	// The count, when there is one. "cast 1 X" and "cast X" are both legal to
	// type; what comes back from mood_list() always has the count.
	int space = rest.index_of(" ");
	if (space > 0 && rest.substring(0, space).is_integer()) {
		rest = rest.substring(space + 1);
	}

	rest = mdsTrim(rest);
	if (rest == "" || rest == "null") return $skill[none];
	return rest.to_skill();
}

mdsTrigger mdsParse(string line) {
	mdsTrigger t;
	string [int] parts = mdsCut(line);

	t.type = count(parts) > 0 ? mdsTrim(parts[0]) : "";
	t.name = count(parts) > 1 ? mdsTrim(parts[1]) : "";
	t.action = count(parts) > 2 ? mdsTrim(parts[2]) : "";
	if (t.name == "null") t.name = "";

	t.eff = t.name == "" ? $effect[none] : t.name.to_effect();
	t.sk = mdsCastSkill(t.action);

	if (t.type == "unconditional") {
		t.kind = "other";
		return t;
	}

	if (t.action.starts_with("cast ") && t.sk == $skill[none]) {
		t.kind = "broken";
		t.why = "no such skill: KoLmafia wrote \"" + t.action + "\", which can never fire";
		return t;
	}

	if (t.eff == $effect[none]) {
		t.kind = "broken";
		t.why = "no such effect: \"" + t.name + "\"";
		return t;
	}

	if (t.type == "gain_effect") {
		t.kind = "uneffect";
		return t;
	}

	// A lose_effect trigger whose action casts a skill you know is the one kind
	// this page offers to add and to take away.
	t.kind = (t.sk != $skill[none] && have_skill(t.sk)) ? "spell" : "other";
	return t;
}

// --- Names -----------------------------------------------------------------

// A mood name as KoLmafia will store it, which is not what you typed.
//
// Mood.getName strips every space and comma and lowercases the rest, and the
// `mood` command lowercases its argument before that. So "My Mood" is the mood
// "mymood", and a page that showed one and acted on the other would be two
// different moods to the reader. Normalised here, once, so the page shows what
// it is about to make.
string mdsCanonical(string given) {
	string lower = given.to_lower_case();
	if (lower.length() == 0) return "";

	buffer out;
	for i from 0 to lower.length() - 1 {
		string c = lower.char_at(i);
		if (c == " " || c == "," || c == "\t") continue;
		out.append(c);
	}
	return out.to_string();
}

// The names the `mood` command will not let you have, because it reads them as
// its own subcommands. Worth refusing in the page with a reason rather than
// letting KoLmafia quietly give you `default` instead.
//
// MoodCommand checks these before treating the argument as a name; `exec` and
// `repeat` are prefix matches there, hence the starts_with.
string mdsReserved(string name) {
	if (name == "") return "a mood needs a name";
	if (name == "clear" || name == "autofill" || name == "list" || name == "listall") {
		return "\"" + name + "\" is one of the mood command's own words";
	}
	if (name.starts_with("exec") || name.starts_with("repeat")) {
		return "\"" + name + "\" is one of the mood command's own words";
	}
	return "";
}

// --- A mood made of several moods -------------------------------------------

// KoLmafia's compound moods: the one thing its own window cannot do.
//
// A mood name with a comma in it is not a name at all. Mood's constructor
// (Mood.java:32) sets the name to the empty string and makes each
// comma-separated part a PARENT, and the mood's triggers become the union of
// those parents' -- Mood.getTriggers walks them in order, removing and
// re-adding each parent's list so a later parent wins a duplicate, then adds
// its own triggers last.
//
// Three consequences the page is built on:
//
//   IT IS NEVER IN THE MOODS FILE. Mood.toSettingString returns "" for an empty
//   name, so a combination is never written as a mood. It survives anyway,
//   because `currentMood` is a preference and MoodManager rebuilds the
//   combination from it at load (MoodManager.java:72-75). Persistent without
//   ever being stored as a mood.
//
//   get_moods() RETURNS AN EMPTY NAME while one is current, because setMood
//   puts the nameless Mood into availableMoods. That is the nameless mood this
//   page used to draw a row for and call unreadable: not a corrupt setting, not
//   a mood somebody made by accident -- the combination itself.
//
//   KOLMAFIA'S WINDOW CANNOT BUILD ONE. MoodOptionsPanel picks from a
//   single-select JComboBox<Mood>, so it can select a combination that already
//   exists but has no way to make a new one. The gCLI can, and so can this.

boolean mdsCompound(string name) {
	return name.index_of(",") >= 0;
}

// The moods a name names: one for a plain name, several for a compound one.
//
// Each part is canonicalised the way Mood's constructor does it, so the page
// compares a row against the string KoLmafia actually resolved the parent to
// rather than against the raw text between two commas. A part that is empty or
// one of the command's own words becomes "default", which is Mood.getName's own
// answer for those and not a guess made here.
string [int] mdsParents(string name) {
	string [int] out;
	int n = 0;

	if (!mdsCompound(name)) {
		string one = mdsCanonical(name);
		if (one != "") out[0] = one;
		return out;
	}

	foreach i, part in name.split_string(",") {
		string p = mdsCanonical(part);
		if (p == "" || mdsReserved(p) != "") p = "default";
		out[n] = p;
		n = n + 1;
	}
	return out;
}

// The name to send for a set of moods. JOINED WITH A BARE COMMA, NEVER ", ".
//
// MoodCommand reads the text after the LAST SPACE in its argument and, if that
// is numeric, takes it as a repeat count and cuts it off the name:
//
//     int spaceIndex = parameters.lastIndexOf(" ");
//     if (StringUtilities.isNumeric(parameters.substring(spaceIndex + 1))) {
//       multiplicity = ...; parameters = parameters.substring(0, spaceIndex);
//     }
//
// A mood may legitimately be called "3" -- Mood.getName strips spaces and
// commas and lowercases what is left, which does nothing to a digit -- so
// joining with ", " would mean a numerically named mood in LAST position is
// silently dropped from the combination and the rest cast that many times
// instead. With no space anywhere in the string there is no last space, and
// that branch cannot run at all.
//
// Nothing is given up for it: mafia splits on \s*,\s* (StringUtilities's
// COMMA_DELIMITED_PATTERN), so a bare comma parses exactly as a comma and a
// space would.
string mdsJoin(string [int] names) {
	buffer b;
	boolean first = true;
	foreach i, n in names {
		if (!first) b.append(",");
		b.append(n);
		first = false;
	}
	return b.to_string();
}

// Do two settings name the same moods? NOT whether they are the same string.
//
// THE SWING WINDOW REWRITES currentMood BEHIND THIS PAGE'S BACK, which took a live client to
// find and could not have been found without one. The last thing MoodManager.setMood does is
// availableMoods.setSelectedItem(currentMood), and that fires MoodOptionsPanel's combo-box
// listener, which calls setMood(mood.toString()) straight back -- and Mood.toString joins a
// composite's parents with ", ". So a combination sent as "a,b,c" is in the preference as
// "a, b, c" moments later, through a window this page never touched and cannot see.
//
// Comparing the strings therefore means comparing this page's punctuation with the Swing
// window's, which is a race nobody can win: it made mdsRestored raise its alarm -- the loudest
// thing on the page, the one that says the wrong mood is selected -- over a pair of spaces,
// and would have made mdsSwitch report a failed switch that had in fact worked, intermittently,
// depending on which got there first.
//
// What both actually mean to ask is "are these the same moods, in the same order", so that is
// what this asks. Order is kept in the comparison because the order of parents decides which
// one wins a duplicate trigger (Mood.getTriggers), so two orderings are genuinely two moods.
boolean mdsSameMoods(string a, string b) {
	string [int] pa = mdsParents(a);
	string [int] pb = mdsParents(b);
	if (count(pa) != count(pb)) return false;
	foreach i, name in pa if (pb[i] != name) return false;
	return true;
}

// What the current mood actually casts, whether that is one mood or several.
//
// Nothing is merged here, because mafia has already merged it: mood_list() is
// the CURRENT mood's triggers, and for a combination the current mood IS the
// nameless composite, so the list arrives as the union its parents come to,
// de-duplicated by Mood.getTriggers before ASH ever sees it. Re-implementing
// that merge here would be a second opinion about somebody's settings, and the
// wrong one the first time mafia's rule changed.
//
// Safe to call before or after mdsReadAll: the walk puts currentMood back when
// it finishes, so either way this reads the mood that was current on arrival.
mdsTrigger [int] mdsNowTriggers() {
	mdsTrigger [int] out;
	int n = 0;
	foreach i, line in mood_list() {
		if (mdsTrim(line) == "") continue;
		out[n] = mdsParse(line);
		n = n + 1;
	}
	return out;
}

// --- Reading every mood ----------------------------------------------------

// The walk, and the setting it moves.
//
// There is no call that reads another mood's triggers, so the only way to see
// them all is to make each one current in turn. That writes `currentMood` --
// the setting that decides which buffs KoLmafia keeps up between adventures --
// so the original is taken first, put back last, and CHECKED. A page that
// quietly left the wrong mood selected would be the worst thing this file could
// do, and it would do it invisibly.
//
// No server request is involved: setMood is a list lookup and a preference
// write. The cost is the preference writes, which is why this happens once per
// page load rather than once per mood the reader opens.
mdsInfo [int] mdsReadAll() {
	string was = get_property("currentMood");
	string [int] names = get_moods();

	mdsInfo [int] out;
	int n = 0;

	foreach i, name in names {
		mdsInfo m;
		m.name = name;
		m.current = (name == was);

		cli_execute("mood " + name);

		// THE SWITCH IS CHECKED, NOT ASSUMED, and this is not theoretical.
		//
		// mood_list() always answers -- it returns whatever mood is current --
		// so a switch that did not happen does not fail, it quietly hands back
		// the PREVIOUS mood's triggers to be drawn under this one's name.
		//
		// A mood whose name is the empty string is enough to cause it, and
		// get_moods() can return one: `mood ` with nothing after it is
		// MoodCommand's own "list" subcommand rather than a name, so the switch
		// is a no-op and the mood that was current stays current. Before this
		// check the page drew the nameless mood holding a copy of the previous
		// one's triggers, which is a lie about somebody's settings.
		//
		// Anything the `mood` command reads as one of its own words -- clear,
		// autofill, exec..., repeat... -- would do the same, which is why this
		// asks the preference rather than special-casing the empty name.
		m.readable = mdsSameMoods(get_property("currentMood"), name);

		if (m.readable) {
			int t = 0;
			foreach j, line in mood_list() {
				if (mdsTrim(line) == "") continue;
				m.triggers[t] = mdsParse(line);
				t = t + 1;
			}
		}

		out[n] = m;
		n = n + 1;
	}

	cli_execute("mood " + was);
	return out;
}

// Did the walk put the setting back? Called after mdsReadAll, by the page,
// which says so on the page rather than this file printing to a log nobody is
// reading.
boolean mdsRestored(string was) {
	return mdsSameMoods(get_property("currentMood"), was);
}

// --- What a mood comes to ---------------------------------------------------

// The effects a mood keeps up, for the summary line.
//
// Only the ones it maintains -- a gain_effect trigger exists to take an effect
// AWAY, so counting what it does among what the mood gives you would be exactly
// backwards. The int values are unused by the modifier-box builder, which reads
// the keys; zero rather than a turn count because a mood has no duration to
// state.
int [effect] mdsEffectsOf(mdsTrigger [int] triggers) {
	int [effect] out;
	foreach i, t in triggers {
		if (t.type != "lose_effect") continue;
		if (t.eff == $effect[none]) continue;
		out[t.eff] = 0;
	}
	return out;
}

// The same question asked of a whole mood. Split from the above so the current
// combination -- which is a list of triggers and not a mood, having no name and
// no row -- can ask it too, rather than this being written twice and drifting.
int [effect] mdsEffects(mdsInfo m) {
	return mdsEffectsOf(m.triggers);
}

// --- The spells you could add ----------------------------------------------

// Known, not a combat skill, and it grants an effect -- one option per EFFECT,
// because a skill can grant more than one and the better of the pair was
// unofferable while this counted skills.
//
// to_effects(skill), NOT to_effect(skill). Both read KoLmafia's own
// skill-to-effect mapping rather than effect_modifier(skill, "Effect"), which
// comes back none for every skill tried. But the singular one answers with what
// a cast would grant RIGHT NOW: UneffectRequest.skillToEffect is a switch on
// what you have equipped, so Empathy of the Newt reads as Empathy or as
// Thoughtful Empathy depending on whether the April Shower Thoughts shield
// happens to be in your off-hand as the page loads. Built on that, the picker
// offered a different set of spells after you changed clothes, and the better
// half of each pair could only be added while already wearing the thing that
// makes it. The plural one reads UneffectRequest.EFFECT_SKILL, built once at
// startup from every effect's own default action in statuseffects.txt, so it
// does not depend on your gear and answers with every effect the skill can
// ever grant.
//
// NOTHING HERE NAMES THE ITEM A VARIANT NEEDS, on purpose. KoLmafia knows which
// one (UseSkillRequest.replaceEffects and additionalEffects), and casting for
// that effect equips it, casts, and puts your gear back -- optimizeEquipment
// runs inside a Checkpoint, so the swap is KoLmafia's business and not
// something a trigger has to arrange. Those two tables are not exposed to ASH,
// and a copy of them here would be a second list to keep in step for no gain:
// a trigger states the effect it wants, and a variant whose item you cannot
// get fails at cast time with KoLmafia's own "Cannot acquire: <item>."
//
// NOR WHICH HALF OF A PAIR IS THE BARE ONE. The " ^ <effect>" marker on an
// effect's default action looks like it would say, and does not: Empathy's own
// action carries it (cast 1 Empathy of the Newt ^ Empathy) while Seal Clubbing
// Frenzy's does not, so the marker means "one of several", not "needs gear".
// Hence `variant` on the record and one sentence under the page, rather than a
// per-option label this cannot honestly write.
mdsSpell [int] mdsCastable() {
	mdsSpell [int] out;
	int n = 0;

	foreach s in $skills[] {
		if (!have_skill(s)) continue;
		if (s.combat) continue;

		effect [int] es = s.to_effects();
		foreach i, e in es {
			if (e == $effect[none]) continue;

			mdsSpell sp;
			sp.sk = s;
			sp.eff = e;
			sp.mp = mp_cost(s);
			sp.turns = turns_per_cast(s);
			sp.variant = count(es) > 1;
			out[n] = sp;
			n = n + 1;
		}
	}

	// Skill first, then effect. to_effects hands back a Java HashSet, so the
	// order of a skill's own pair is not stable from one load to the next, and a
	// picker whose options move about is one you cannot learn the shape of.
	sort out by to_lower_case(to_string(value.sk)) + "\t" + to_lower_case(to_string(value.eff));
	return out;
}

// Which effects a mood already has a trigger for, so the picker can say so
// rather than offering an add that is really a replace.
//
// KoLmafia keys a trigger on (type, effect) and REPLACES silently when you add
// a second for the same pair -- MoodTrigger.equals, and Mood.addTrigger which
// removes before it adds. An option that looked like an add and was a replace
// would be the page lying about what the button does.
boolean [effect] mdsHas(mdsInfo m) {
	boolean [effect] out;
	foreach i, t in m.triggers {
		if (t.eff != $effect[none]) out[t.eff] = true;
	}
	return out;
}
