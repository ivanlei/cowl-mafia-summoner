// fax_relay.ash -- what the Fax page is built from.
//
// KoLmafia has a whole window for this in the Swing client: pick a bot, pick a
// category, pick a monster, ask for it. In the relay browser there is nothing,
// so getting a fax means leaving the game to go and drive the desktop client,
// or remembering the CLI spelling of a monster's name.
//
// Everything the window uses is on disk already. KoLmafia keeps the list of
// bots in data/faxbots.txt and downloads each bot's monster list to
// data/<bot>.xml when it configures them, so this reads the same two files
// rather than asking the bots again. Both readers are sms_data.ash's, shared
// with the catalogue the other pages are built from: smsBots() for the bots and
// smsBotRows() for one bot's list, whole.
//
// Asking for a monster is KoLmafia's own business: faxbot() sends the request,
// waits for the reply and puts the photocopy in your inventory. See
// fax_request.ash, which is the only file here that acts.

import <sms_data.ash>

// A quoted JSON string, safe inside the <script> element the page writes it
// into.
//
// smsJson() escapes the contents and nothing else, so the quotes are added
// here. It already turns every "<" into \u003c, which is exactly what makes a
// command safe to carry: easyfax hides a monster's id in an HTML comment inside
// the command -- "Adventurer echo<!-- monsterid: 1595 -->" -- which the bot
// needs and which has to survive the trip, while a comment opener or a "</"
// left raw in a script element ends the script early. JSON.parse turns the
// escape back, so what reaches the bot is unchanged.
string faxJson(string value) {
	return "\"" + smsJson(value) + "\"";
}

// Whether the machine will take a fax right now, and what is already in hand.
//
// Two separate things that both stop a request being useful: the clan's machine
// is once a day, and a photocopy you are already carrying has to be used or
// thrown away before another will fit. Which is the whole of what decides
// whether any of the list below is worth clicking, so it is drawn first and
// above.
string faxStateJson() {
	item copy = $item[photocopied monster];
	buffer out;
	out.append("{");
	out.append("\"usedToday\":" + (get_property("_photocopyUsed") == "true"));
	out.append(",\"holding\":" + faxJson(get_property("photocopyMonster")));
	out.append(",\"haveCopy\":" + (copy.available_amount() > 0));
	out.append("}");
	return out.to_string();
}

// The state and every bot's list, as the page reads it.
//
// `name` is what a reader sees and `command` is what the bot is sent, and they
// are not always the same string -- see smsBotRows() in sms_data.ash, which is
// where that is explained and where the difference turns out to matter for more
// than spelling. An entry KoLmafia can make nothing of is carried anyway, with
// its command, so the page can offer the string to ask by hand instead of
// quietly having nine fewer monsters than the bot does.
string faxPageJson() {
	buffer out;
	out.append("{\"state\":" + faxStateJson() + ",\"bots\":[");

	// Once, not once per bot. The old copy of this called the bot reader again
	// inside its own loop, which re-read data/faxbots.txt from disk on every
	// turn of it.
	smsBot [int] bots = smsBots();

	boolean firstBot = true;
	foreach i, bot in bots {
		if (!firstBot) out.append(",");
		firstBot = false;
		out.append("{\"name\":" + faxJson(bot.id));
		out.append(",\"monsters\":[");

		boolean firstMonster = true;
		foreach j, mon in smsBotRows(bot.id) {
			if (!firstMonster) out.append(",");
			firstMonster = false;
			out.append("{\"name\":" + faxJson(mon.shown));
			out.append(",\"command\":" + faxJson(mon.command));
			out.append(",\"category\":" + faxJson(mon.category) + "}");
		}
		out.append("]}");
	}
	out.append("]}");
	return out.to_string();
}
