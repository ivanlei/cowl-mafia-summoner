// mds_do.ash -- the four things the Moods page can change, and nothing else.
//
//   add     a castable buff spell to a mood
//   remove  one trigger from a mood
//   create  a mood
//   switch  which mood is current
//
// There is no delete and no empty. KoLmafia's own delete is GUI-only --
// MoodManager.deleteCurrentMood has no CLI or ASH caller at all -- and the two
// ways round that are not worth what they cost: one leans on a gap in
// DataFileCache's guard over settings/, the other on relogin. Both were looked
// at and both declined, so the question is not reopened from scratch here.
//
// EVERY CHANGE IS A CLI COMMAND, because no ASH function writes a mood.
//
// A COMMAND THAT FAILS SAYS SO BY RETURNING FALSE AND NOTHING ELSE, and in
// KoLmafia its reason would go to the gCLI, which nothing in ASH reads. For
// these particular commands that costs nothing, which took reading mafia's
// source to be sure of: gCLI red text is written only for MafiaState.ERROR or
// ABORT (RequestLogger), MoodCommand and EditMoodCommand never call
// updateDisplay at all -- their own "Invalid command:" refusal goes through
// plain printLine -- and MoodManager.java sets no error state anywhere. So no
// mood command can print red, and since none of them sets an error state,
// cli_execute does not return false for one either. What protects you is the
// checking this file does itself, below, and not a reason read back out of a
// log.
//
// EVERYTHING IS CURRENT-MOOD-SCOPED. MoodManager.addTrigger and removeTriggers
// act on whatever mood is current and neither CLI command takes a mood name,
// so every action here is: remember currentMood, switch, act, switch back,
// check it went back.
import "relay/mds_relay.ash";
import "relay/sms_data.ash";

string MDS_BACKUP = "mds_moods_backup.txt";

string mdsQuoted(string value) {
	return "\"" + smsJson(value) + "\"";
}

void answer(boolean ok, string error, string note) {
	write("{\"ok\":" + (ok ? "true" : "false")
		+ ",\"error\":" + mdsQuoted(error)
		+ ",\"note\":" + mdsQuoted(note) + "}");
}

// One command, naming itself if it somehow refuses. See the header for why
// there is no reason to read back.
string mdsRun(string command) {
	return cli_execute(command) ? "" : ("\"" + command + "\" failed.");
}

// SWITCHING, AND CHECKING THAT IT SWITCHED.
//
// `mood <name>` does not fail on a name it does not like -- it reads some names
// as its own subcommands (an empty one is "list", and so are clear, autofill,
// exec... and repeat...) and quietly does that instead, leaving the mood that
// was current still current. Every verb below acts on "the current mood", so a
// switch that silently did nothing would send an edit into somebody else's
// mood. Hence this, rather than trusting cli_execute's true.
string mdsSwitch(string name) {
	string bad = mdsRun("mood " + name);
	if (bad != "") return bad;
	// The moods it named, not the string it sent: the Swing window may already have rewritten
	// the preference's punctuation by now. See mdsSameMoods.
	if (!mdsSameMoods(get_property("currentMood"), name)) {
		return "KoLmafia would not select \"" + name + "\": it reads that as one of the"
			+ " mood command's own words rather than as a mood name.";
	}
	return "";
}

// --- The remove sequence ---------------------------------------------------

// KOLMAFIA CANNOT REMOVE ONE TRIGGER. MoodManager.removeTriggers has no CLI
// caller at all -- only `trigger clear`, which takes the lot. So removing one
// means clearing the mood and putting the rest back, and the whole care in this
// function is about that being safe to do to a real mood.
//
// THE CLEAR IS ALSO HOW WE LEARN WHAT IS INHERITED. A mood can extend another;
// mood_list() returns the parents' triggers mixed in with its own, while
// `trigger clear` removes only the local ones. So the list read AFTER the clear
// is exactly the inherited set -- and re-adding those would turn a parent's
// trigger into a local copy, which is a change nobody asked for and which the
// parent would then stop controlling. Reading it is cheaper than being wrong
// about it, so it is read rather than assumed, even where no mood in the file
// uses extends.
//
// THE ACTION TEXT IS PUT BACK AS IT WAS, never recomposed. A real familiarweight
// mood holds "cast 1 null" -- a trigger KoLmafia itself wrote, for an effect
// that comes from familiar equipment rather than a skill, and which can never
// fire. A rebuild that worked out what the action "should" be would silently
// rewrite it. Putting back exactly what was there means an unrelated edit
// leaves every other trigger byte for byte as it found them, broken ones
// included.
string mdsRemove(string mood, string type, string name) {
	string [int] before = mood_list();

	// A destructive step with no undo in KoLmafia, so what is about to be
	// cleared goes to a file first. data/ is a directory buffer_to_file may
	// write; settings/ is not, which is the whole reason the moods file itself
	// is off limits.
	buffer backup;
	backup.append("# " + now_to_string("yyyy-MM-dd HH:mm:ss") + "  mood: " + mood + "\n");
	backup.append("# about to remove: " + type + " | " + name + "\n");
	foreach i, line in before backup.append(line + "\n");
	buffer_to_file(backup, MDS_BACKUP);

	string bad = mdsRun("trigger clear");
	if (bad != "") return bad;

	// What survived the clear is what this mood does not own.
	boolean [string] inherited;
	foreach i, line in mood_list() inherited[line] = true;

	// Put back every local trigger except the one asked for.
	int back = 0;
	foreach i, line in before {
		if (inherited contains line) continue;

		mdsTrigger t = mdsParse(line);
		if (t.type == type && t.name == name) continue;

		// The command's three fields are comma-separated, and an action may
		// legitimately contain a comma -- it is the last field, so the rest of
		// the line is taken as the action and nothing has to be escaped.
		// unconditional triggers carry no name, and the empty field between the
		// commas is how EditMoodCommand expects that said.
		//
		// THE ACTION GOES BACK VERBATIM, CARET AND ALL. mood_list() hands over
		// MoodTrigger.getAction(), and for a cast that string carries a display
		// suffix mafia appends itself (MoodTrigger.java:97): the action comes
		// out as "cast 1 empathy of the newt ^ Empathy", not as the command you
		// would type. Feeding that back looks wrong and is not: both places that
		// read an action truncate at the first " ^ " -- MoodTrigger.java:81 when
		// the trigger command is parsed, MoodManager.java:562 when the action is
		// run -- so the suffix is stripped on the way in and re-added on the way
		// out, and the round trip is stable. Observed as well as read: removing
		// the middle of three triggers put the other two back byte-for-byte
		// identical in KoLmafia's own moods file.
		//
		// So do not "clean" this string. Trimming the caret here would be a
		// change that looks tidier, tests the same, and quietly makes the page's
		// put-back differ from what mafia wrote.
		string command = "trigger " + t.type + ", " + t.name + ", " + t.action;
		bad = mdsRun(command);
		if (bad != "") {
			return "Put back " + back + " of " + (count(before) - count(inherited) - 1)
				+ " triggers, then stopped: " + bad
				+ " The list as it was is in data/" + MDS_BACKUP + ".";
		}
		back = back + 1;
	}

	// Did the mood end up as it should have? Asked, not assumed: this is the
	// one operation here that can lose data, and the check costs a list read.
	int want = count(before) - 1;
	int got = count(mood_list());
	if (got != want) {
		return "The mood now holds " + got + " triggers where it should hold " + want
			+ ". The list as it was is in data/" + MDS_BACKUP + ".";
	}
	return "";
}

// --- The page's four verbs -------------------------------------------------

void main() {
	if (form_field("pwd") != my_hash()) {
		answer(false, "This page is out of date. Reload it.", "");
		return;
	}

	string what = form_field("what");
	string mood = form_field("mood");

	// Before anything that moves it, so every path below can put it back.
	string was = get_property("currentMood");

	if (what == "switch") {
		if (mood == "") {
			answer(false, "No mood named.", "");
			return;
		}
		string bad = mdsSwitch(mood);
		answer(bad == "", bad, bad == "" ? ("Mood is now " + mood + ".") : "");
		return;
	}

	if (what == "create") {
		string wanted = mdsCanonical(form_field("name"));
		string no = mdsReserved(wanted);
		if (no != "") {
			answer(false, no, "");
			return;
		}
		foreach i, existing in get_moods() {
			if (existing == wanted) {
				answer(false, "There is already a mood called " + wanted + ".", "");
				return;
			}
		}

		string bad = mdsSwitch(wanted);
		if (bad != "") {
			answer(false, bad, "");
			return;
		}
		// CREATING IS NOT CHOOSING. `mood <name>` is the only way to make a
		// mood and it switches to it as a side effect, which would quietly
		// change what KoLmafia casts between your adventures because you typed
		// a name into a box. So it is put back, and the row's own "use" button
		// is how you choose one on purpose.
		// By moods and not by string: the Swing window rewrites the
		// preference's punctuation on its own, so a combination put back
		// correctly can still fail a character-for-character comparison a
		// moment later. See mdsSameMoods.
		cli_execute("mood " + was);
		if (!mdsSameMoods(get_property("currentMood"), was)) {
			answer(false, "Made " + wanted + ", but your current mood is now "
				+ get_property("currentMood") + " where it was " + was
				+ ". Put it back before adventuring.", "");
			return;
		}

		// `mood <name>` does NOT call saveSettings -- MoodCommand saves for
		// clear and autofill and not for a plain switch -- so a mood created
		// and left alone is in memory and not in the file. Said rather than
		// hidden, because a mood that vanishes at next login with no
		// explanation is worse than a sentence.
		answer(true, "", "Made " + wanted + ". Your mood is still " + was
			+ " -- press use on the new row to switch. It is not written to"
			+ " KoLmafia's file until it has a trigger.");
		return;
	}

	if (mood == "") {
		answer(false, "No mood named.", "");
		return;
	}

	string bad = mdsSwitch(mood);
	if (bad != "") {
		answer(false, bad, "");
		return;
	}

	string result = "";
	string note = "";

	if (what == "add") {
		// The effect is resolved here, not trusted from the page.
		// MoodManager.addTrigger hands MoodTrigger.constructNode's result
		// straight to Mood.addTrigger and only null-checks it afterwards, so an
		// effect name KoLmafia cannot resolve is an exception rather than a
		// message. One lookup here turns that into a sentence.
		effect e = form_field("effect").to_effect();
		if (e == $effect[none]) {
			result = "No effect called \"" + form_field("effect") + "\".";
		} else if (to_string(e).contains_text(",")) {
			// REFUSED RATHER THAN MIS-WRITTEN. EditMoodCommand splits its
			// parameter on commas, so an effect whose NAME has one in it would
			// be written as a trigger on a different effect with the rest as
			// its action. Of the effects whose default action is a skill cast
			// -- the ones this page can offer -- exactly one has a comma:
			// Frenzied, Bloody. "trigger lose_effect, Frenzied, Bloody" would
			// name "Frenzied" and take "Bloody" as what to do about it.
			result = "\"" + e + "\" has a comma in its name, and KoLmafia's"
				+ " mood command splits on commas before it reads the name."
				+ " Add it from the gCLI instead.";
		} else {
			// The action is deliberately omitted. MoodManager.getDefaultAction
			// composes it -- including the " ^ <effect>" marker it adds when a
			// skill's name and its effect's differ -- and it knows that better
			// than this page can guess it.
			result = mdsRun("trigger lose_effect, " + e);
			if (result == "") note = e + " added to " + mood + ".";
		}
	} else if (what == "remove") {
		result = mdsRemove(mood, form_field("type"), form_field("effect"));
		if (result == "") note = form_field("effect") + " removed from " + mood + ".";
	} else {
		result = "Don't know how to " + what + ".";
	}

	// Back where it was, whatever happened above -- and checked, because
	// leaving the wrong mood selected would quietly change what KoLmafia does
	// between every adventure from here on.
	cli_execute("mood " + was);
	if (!mdsSameMoods(get_property("currentMood"), was)) {
		answer(false, "Your current mood was " + was + " and is now "
			+ get_property("currentMood") + ". Put it back before adventuring.", note);
		return;
	}

	answer(result == "", result, note);
}
