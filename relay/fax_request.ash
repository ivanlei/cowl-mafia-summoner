// fax_request.ash -- ask a bot for a monster, or work the clan's machine.
//
// THE ONLY FILE HERE THAT ACTS, and every one of these spends something: a
// request uses the clan machine's one fax for the day, sending puts your
// photocopy in and takes it out of your inventory, and receiving takes whatever
// is in the machine. Which is why the page asks before reaching any of it, and
// why nothing on the page reaches it by itself.
//
// Which string identifies a monster depends on the bot. onlyfax writes the
// disambiguated "[1650]name", which KoLmafia reads directly, and all 248 of its
// monsters resolve that way. easyfax writes the plain name with the id hidden in
// an HTML comment, which KoLmafia cannot read, but its plain name resolves for
// 418 of 427. So both are tried, command first.

import <fax_relay.ash>

void answer(boolean ok, string message) {
	buffer out;
	out.append("{\"ok\":" + ok + ",\"message\":" + faxJson(message) + "}");
	out.write();
}

monster faxMonsterNamed(string command, string name) {
	monster m = command.to_monster();
	if (m != $monster[none]) return m;
	return name.to_monster();
}

void main() {
	string act = form_field("act");

	if (act == "receive") {
		receive_fax();
		answer(true, "Took whatever was in the machine.");
		return;
	}

	if (act == "send") {
		send_fax();
		answer(true, "Put your photocopy in the machine.");
		return;
	}

	if (act != "request") {
		answer(false, "Not something this does: " + act);
		return;
	}

	string bot = form_field("bot");
	string command = form_field("command");
	string name = form_field("name");

	if (bot == "") {
		answer(false, "No bot named.");
		return;
	}

	monster want = faxMonsterNamed(command, name);
	if (want == $monster[none]) {
		// Nine of easyfax's monsters answer to neither spelling. Saying so, with
		// the string to use, beats sending the bot something it will not
		// understand -- and beats leaving them off the list, which is what
		// pretending they are not there would amount to.
		answer(false, "KoLmafia does not know a monster by that name. Ask "
			+ bot + " by hand for: " + command);
		return;
	}

	if (!can_faxbot(want, bot)) {
		answer(false, bot + " cannot fax " + want + ".");
		return;
	}

	// faxbot() sends the request, waits for the reply, and leaves the photocopy
	// in your inventory. Its false is the bot's no, not an error.
	if (!faxbot(want, bot)) {
		answer(false, "Asked " + bot + " for " + want + " and did not get it.");
		return;
	}

	answer(true, "Got " + want + " from " + bot + ".");
}
