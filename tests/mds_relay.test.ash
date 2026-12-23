// Checks what the Moods page works out for itself, none of which KoLmafia tells it: how a
// trigger line comes apart, which skill a cast action names, what kind of trigger each line
// is, what a mood actually keeps up, and which names the `mood` command will refuse.
//
// Every fixture is a hand-built trigger line in mood_list()'s own format -- no saved page, no
// captured relay response, and no mood of yours is read or changed. Run it from KoLmafia's
// CLI:
//
//     call scripts/mds_relay.test.ash
//
// It reads KoLmafia's own skill and effect data and WRITES NOTHING, so it is safe to run
// inside the KoLmafia that is playing the day. That matters more here than it did for the
// other suites: the page this covers edits moods, and a test that made one, switched to one,
// or added a trigger would be changing what KoLmafia casts between your adventures. Nothing
// below calls cli_execute, so nothing below can.
//
// The two functions NOT covered here are the two that move `currentMood` -- mdsReadAll and
// mdsRestored. They are checked on the page against a mood made for the purpose, because
// there is no way to exercise them that does not write the setting.

import "relay/mds_relay.ash";

int mds_failures = 0;
int mds_skipped = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		mds_failures = mds_failures + 1;
	}
}

void skip(string what) {
	print("  skip " + what, "olive");
	mds_skipped = mds_skipped + 1;
}

// A trigger line as mood_list() writes one.
string line(string type, string name, string action) {
	return type + " | " + name + " | " + action;
}

void main() {
	print("mds relay:");

	// --- cutting a line into three --------------------------------------------------------

	string [int] three = mdsCut(line("lose_effect", "Ode to Booze", "cast 1 The Ode to Booze"));
	check(count(three) == 3, "a trigger line comes apart into three fields");
	check(three[0] == "lose_effect", "the type is the first");
	check(three[1] == "Ode to Booze", "the effect's name the second");
	check(three[2] == "cast 1 The Ode to Booze", "and the action the third");

	// THE REASON THE CUT IS A CUT AND NOT A SPLIT. An action may itself contain " | " -- it is
	// arbitrary command text -- and splitting on the separator would hand back four fields and
	// silently truncate the action at the first one.
	string [int] piped = mdsCut(line("unconditional", "null", "if x | then y | else z"));
	check(count(piped) == 3, "an action holding the separator still gives three fields");
	check(piped[2] == "if x | then y | else z", "with the whole action intact");

	// A line with fewer separators than expected does not throw away what it does have.
	check(count(mdsCut("lose_effect | Ode to Booze")) == 2, "two fields when there are two");
	check(count(mdsCut("nonsense")) == 1, "and one when there is one");

	// --- which skill a cast names ---------------------------------------------------------

	check(mdsCastSkill("cast 1 The Ode to Booze") == $skill[The Ode to Booze],
		"a cast action names its skill");
	check(mdsCastSkill("cast The Ode to Booze") == $skill[The Ode to Booze],
		"with or without the count");
	check(mdsCastSkill("cast 5 The Ode to Booze") == $skill[The Ode to Booze],
		"whatever the count is");

	// The marker says which effect was wanted when a skill's name and its effect's differ.
	// It is not part of the skill's name.
	check(mdsCastSkill("cast 1 Empathy of the Newt ^ Empathy") == $skill[Empathy of the Newt],
		"the \" ^ effect\" marker is not part of the skill's name");

	// KoLmafia writes this when the effect comes from somewhere that is not a skill -- familiar
	// equipment, an item -- and there was no skill to name. The trigger is real and can never
	// fire, which is what the broken kind exists to say.
	check(mdsCastSkill("cast 1 null") == $skill[none], "\"cast 1 null\" names no skill");
	check(mdsCastSkill("uneffect Ode to Booze") == $skill[none], "and a non-cast action names none");

	// --- what kind of trigger a line is ---------------------------------------------------

	mdsTrigger unc = mdsParse(line("unconditional", "null", "restore hp"));
	check(unc.kind == "other", "an unconditional trigger is other");
	check(unc.name == "", "and its name is empty rather than the four letters KoLmafia wrote");

	mdsTrigger broken = mdsParse(line("lose_effect", "Ode to Booze", "cast 1 null"));
	check(broken.kind == "broken", "a cast that names no skill is broken");
	check(broken.why.contains_text("can never fire"), "and says why");

	mdsTrigger noeffect = mdsParse(line("lose_effect", "Definitely Not An Effect", "cast 1 null"));
	check(noeffect.kind == "broken", "so is a trigger on an effect that does not exist");

	mdsTrigger gain = mdsParse(line("gain_effect", "Ode to Booze", "uneffect Ode to Booze"));
	check(gain.kind == "uneffect", "a gain_effect trigger is an uneffect");

	// The one kind the page offers to add and to remove: a lose_effect trigger whose action
	// casts a skill you actually know. Taken from the picker rather than named here, because
	// which skills are known is an account's business and this file does not have opinions
	// about that.
	mdsSpell [int] castable = mdsCastable();
	if (count(castable) == 0) {
		skip("a lose_effect trigger casting a known skill is a spell (no castable skills)");
	} else {
		mdsSpell first = castable[0];
		mdsTrigger spell = mdsParse(
			line("lose_effect", to_string(first.eff), "cast 1 " + to_string(first.sk)));
		check(spell.kind == "spell", "a lose_effect trigger casting a known skill is a spell");
		check(spell.sk == first.sk, "and carries the skill it names");
	}

	// --- what a mood keeps up -------------------------------------------------------------

	// A gain_effect trigger exists to take an effect AWAY, so counting it among what the mood
	// gives you would be exactly backwards. That is the check worth having here; it would read
	// as a plausible mood summary either way.
	mdsInfo m;
	m.name = "test";
	m.triggers[0] = mdsParse(line("lose_effect", "Ode to Booze", "cast 1 The Ode to Booze"));
	m.triggers[1] = mdsParse(line("gain_effect", "Beaten Up", "uneffect Beaten Up"));
	m.triggers[2] = mdsParse(line("unconditional", "null", "restore hp"));

	int [effect] kept = mdsEffects(m);
	check(count(kept) == 1, "a mood keeps up only what its lose_effect triggers name");
	check(kept contains $effect[Ode to Booze], "which is the lose_effect one");
	check(!(kept contains $effect[Beaten Up]),
		"and not the gain_effect one, which exists to take an effect away");

	// What it has a trigger FOR is the other question, and both kinds count: the picker uses
	// this to say an add would really be a replace, and KoLmafia replaces silently either way.
	boolean [effect] has = mdsHas(m);
	check(has contains $effect[Ode to Booze], "but both kinds count as having a trigger");
	check(has contains $effect[Beaten Up], "including the gain_effect one");
	check(count(has) == 2, "and the unconditional one, naming no effect, counts for neither");

	// --- the name KoLmafia will actually store --------------------------------------------

	check(mdsCanonical("My Mood") == "mymood", "a name loses its spaces and its capitals");
	check(mdsCanonical("a, b") == "ab", "and its commas");
	check(mdsCanonical("plain") == "plain", "a name with none of those is left alone");
	check(mdsCanonical("") == "", "and an empty one stays empty");

	// --- the names the mood command will not give you --------------------------------------

	check(mdsReserved("") != "", "a mood needs a name");
	check(mdsReserved("clear") != "", "\"clear\" is the command's own word");
	check(mdsReserved("autofill") != "", "so is \"autofill\"");
	check(mdsReserved("list") != "", "and \"list\"");
	check(mdsReserved("listall") != "", "and \"listall\"");

	// exec and repeat are PREFIX matches in MoodCommand, so a name that merely starts with one
	// is taken as the subcommand too. A check that only tried the bare words would pass while
	// the page offered to make a mood you cannot select.
	check(mdsReserved("exec") != "", "\"exec\" is matched as a prefix");
	check(mdsReserved("execute") != "", "so \"execute\" is refused as well");
	check(mdsReserved("executioner") != "", "and so is anything else starting with it");
	check(mdsReserved("repeat") != "", "\"repeat\" the same");
	check(mdsReserved("repeating") != "", "and anything starting with that");

	check(mdsReserved("mymood") == "", "an ordinary name is allowed");
	check(mdsReserved("clearance") == "",
		"and a name that merely starts with a non-prefix word is not refused");

	// --- trimming ---------------------------------------------------------------------------

	check(mdsTrim("  both ends  ") == "both ends", "whitespace comes off both ends");
	check(mdsTrim("none") == "none", "and a value with none is left alone");

	// --- moods made of several moods --------------------------------------------------------

	check(!mdsCompound("familiarweight"), "a plain name is not a combination");
	check(mdsCompound("+item,familiarweight"), "a name with a comma is");
	check(mdsCompound("+item, familiarweight"), "with or without the space after it");

	string [int] lone = mdsParents("familiarweight");
	check(count(lone) == 1 && lone[0] == "familiarweight",
		"a plain name names lone mood: itself");
	check(count(mdsParents("")) == 0, "and an empty setting names none");

	string [int] trio = mdsParents("+item, familiarweight, shanty:familiar");
	check(count(trio) == 3, "a trio-part name names trio moods");
	check(trio[0] == "+item" && trio[1] == "familiarweight" && trio[2] == "shanty:familiar",
		"each part canonicalised and in order, the spaces after the commas gone");

	// Mood.getName strips every space and comma and lowercases the rest, so the page has to
	// compare a row against what KoLmafia resolved the part to, not against what was typed.
	string [int] shouty = mdsParents("  +ITEM , Familiar Weight ");
	check(count(shouty) == 2 && shouty[0] == "+item" && shouty[1] == "familiarweight",
		"a part is lowercased and has its spaces taken out, as Mood.getName does it");

	// Mood.getName answers "default" for an empty part or lone of the command's own words, and
	// so does this -- it is mafia's answer, not a guess made here.
	string [int] odd = mdsParents("+item,,clear");
	check(count(odd) == 3 && odd[1] == "default" && odd[2] == "default",
		"an empty part and a reserved word both resolve to default, as mafia does");

	// THE JOIN HAS NO SPACES, and that is load-bearing rather than tidy: MoodCommand reads the
	// text after the last space as a repeat count when it is numeric, so ", " would drop a
	// mood named "3" off the end and cast the rest trio times. See mdsJoin.
	string [int] names;
	names[0] = "+item";
	names[1] = "familiarweight";
	check(mdsJoin(names) == "+item,familiarweight", "a set of moods joins with a bare comma");
	check(mdsJoin(names).index_of(" ") < 0, "and carries no space anywhere");

	string [int] numbered;
	numbered[0] = "+item";
	numbered[1] = "3";
	check(mdsJoin(numbered) == "+item,3",
		"a numerically named mood joins on with nothing between it and the comma");
	check(mdsJoin(numbered).index_of(" ") < 0,
		"so MoodCommand has no last space to read it as a repeat count after");

	// A round trip: whatever is joined has to come back apart into the same moods, or the
	// ticks on the page would not match what the page just set.
	check(count(mdsParents(mdsJoin(names))) == 2, "a joined pair parses back into two moods");
	string [int] back = mdsParents(mdsJoin(names));
	check(back[0] == names[0] && back[1] == names[1], "as the same two, in the same order");

	string [int] single;
	single[0] = "ode";
	check(!mdsCompound(mdsJoin(single)),
		"lone mood joins to a plain name, not a combination of lone");

	// --- the same moods, whatever the punctuation -------------------------------------------

	// The Swing window rewrites currentMood on its own: setMood ends by selecting the combo
	// item, whose listener sets the mood back from Mood.toString(), which joins parents with
	// ", ". So the page can send "a,b" and read "a, b" moments later, through a window it
	// never touched. Comparing strings raised the restore alarm -- the loudest thing on the
	// page -- over two spaces, in a real client. These are the cases that caused it.
	check(mdsSameMoods("+item,familiarweight", "+item, familiarweight"),
		"the same moods with and without the spaces are the same moods");
	check(mdsSameMoods("ODE", "ode"), "and so are the same moods in a different case");
	check(mdsSameMoods("ode", "ode"), "a plain name matches itself");

	check(!mdsSameMoods("+item,familiarweight", "+item"),
		"a combination is not the same as one of its parts");
	check(!mdsSameMoods("+item", "+item,familiarweight"),
		"nor the other way about");

	// Order is part of it, and not pedantry: the order of the parents decides which one wins a
	// duplicate trigger (Mood.getTriggers removes and re-adds as it walks), so two orderings
	// really are two different moods.
	check(!mdsSameMoods("+item,familiarweight", "familiarweight,+item"),
		"the same parts in a different order are not the same mood");

	if (mds_failures == 0) {
		print("mds relay: all checks passed (" + mds_skipped + " skipped)", "green");
	} else {
		print("mds relay: " + mds_failures + " FAILED", "red");
	}
}
