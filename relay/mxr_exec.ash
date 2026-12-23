// mxr_exec.ash -- runs rows the Maximizer page's last answer suggested: the
// window's "exec selected" and "equip all".
//
// THE BROWSER SENDS ROW NUMBERS, NEVER COMMANDS. The commands come from
// data/mxr_last.txt, written by mxr_run.ash from what maximize() suggested, so
// the most any page can get out of this is a suggestion the maximizer already
// made -- and only with the password hash, which only a page KoLmafia drew for
// you has.
//
// Each command goes through the CLI, as the window's buttons send it. The first
// one to fail stops the rest, as it does there. The page then maximizes again,
// as the window does after either button, since what was suggested has changed.
//
// WHY A FAILURE SAYS SO LITTLE. A command that fails says so by returning false
// and nothing else, and KoLmafia's reason for it goes to the gCLI alone -- not
// to the session log, and not to anything ASH can ask. So this names the command
// it stopped at and leaves the reason where it is; see mxr_relay.ash's header.
import "relay/mxr_relay.ash";

void answer(boolean ok, string error, int ran) {
	write("{\"ok\":" + (ok ? "true" : "false")
		+ ",\"error\":" + mxrQuoted(error) + ",\"ran\":" + ran + "}");
}

void main() {
	if (form_field("pwd") != my_hash()) {
		answer(false, "This page is out of date. Reload it.", 0);
		return;
	}

	mxrRunnable [int] last;
	file_to_map(MXR_LAST_FILE, last);

	int [int] chosen;
	if (form_field("equipAll") == "1") {
		foreach i, r in last
			if (r.equipment && r.command != "") chosen[count(chosen)] = i;
	} else {
		foreach n, part in split_string(form_field("rows"), ",") {
			if (!part.is_integer()) continue;
			int i = part.to_int();
			if (!(last contains i)) {
				answer(false, "That suggestion is out of date. Maximize again.", 0);
				return;
			}
			if (last[i].command != "") chosen[count(chosen)] = i;
		}
	}

	if (count(chosen) == 0) {
		answer(false, "Nothing to run.", 0);
		return;
	}

	int ran = 0;
	foreach n, i in chosen {
		string command = last[i].command;
		if (!cli_execute(command)) {
			// The command as it is worth reading, not as it was run: KoLmafia
			// writes an item as an id behind a pilcrow, which is right to run
			// and wrong to show somebody.
			answer(false, "Stopped at \"" + command.mxrReadable() + "\"."
				+ " The gCLI says why.", ran);
			return;
		}
		ran += 1;
	}
	answer(true, "", ran);
}
