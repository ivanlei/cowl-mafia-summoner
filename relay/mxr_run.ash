// mxr_run.ash -- runs the maximizer for the Maximizer page, and answers with
// what it suggests.
//
// ASH's maximize() in its five-argument form is the window's "maximize" button:
// an expression, a price limit, a price level, an equipment scope and the
// filters. With a scope of 0 to 2 it SPECULATES ONLY, so nothing is equipped,
// cast or bought here; the rows come back for the page to show, and running any
// of them is mxr_exec.ash's job.
//
// The settings the page sent are saved on the way (see mxr_relay.ash for which
// are the window's and which are this page's own), and the rows are kept in
// data/mxr_last.txt for the exec endpoint to run from.
import "relay/mxr_relay.ash";

record maximizer_result {
	string display;
	string command;
	float score;
	effect effect;
	item item;
	skill skill;
	string afterdisplay;
};

void refuse(string why) {
	write("{\"ok\":false,\"error\":" + mxrQuoted(why) + "}");
}

// Only the names maximize() knows, in the window's order, whatever order or
// spelling they arrived in.
string cleanFilters(string asked) {
	boolean [string] wanted;
	foreach i, name in split_string(asked.to_lower_case(), ",")
		wanted[name.mxrTrim()] = true;
	string out = "";
	foreach i, name in mxrFilterNames() {
		if (!(wanted contains name)) continue;
		out += (out == "" ? "" : ",") + name;
	}
	return out;
}

string rowJson(int i, maximizer_result r) {
	string image = "";
	if (r.effect != $effect[none]) image = r.effect.image;
	else if (r.item != $item[none]) image = r.item.image;
	return "{" +
		"\"index\":" + i + "," +
		"\"display\":" + mxrQuoted(r.display) + "," +
		"\"after\":" + mxrQuoted(r.afterdisplay) + "," +
		"\"command\":" + mxrQuoted(r.command) + "," +
		"\"score\":" + r.score.to_string("%.2f") + "," +
		"\"equipment\":" + (mxrIsEquipment(r.effect, r.command) ? "true" : "false") + "," +
		"\"kind\":" + mxrQuoted(mxrKind(r.effect, r.item, r.skill, r.command)) + "," +
		"\"image\":" + mxrQuoted(image) +
		"}";
}

void main() {
	if (form_field("pwd") != my_hash()) {
		refuse("This page is out of date. Reload it.");
		return;
	}

	string expr = form_field("expr").mxrTrim();
	if (expr == "") {
		refuse("Nothing to maximize.");
		return;
	}

	// A SET, so one loop variable gives the keys. With two, the second would
	// bind to the boolean a set holds rather than to the name.
	foreach name in $strings[scope, priceLevel, maxPrice] {
		if (!form_field(name).is_integer()) {
			refuse("Not a number: " + name);
			return;
		}
	}
	int scope = form_field("scope").to_int();
	int priceLevel = form_field("priceLevel").to_int();
	int maxPrice = form_field("maxPrice").to_int();
	// -1 is EquipScope.EQUIP_NOW, which equips as it goes. Not from a button
	// labelled maximize.
	if (scope < 0 || scope > 2 || priceLevel < 0 || priceLevel > 2 || maxPrice < 0) {
		refuse("A setting is out of range.");
		return;
	}
	string filters = cleanFilters(form_field("filters"));

	set_property(MXR_PREF_SCOPE, scope);
	set_property(MXR_PREF_PRICE_LEVEL, priceLevel);
	set_property(MXR_PREF_MAX_PRICE, maxPrice);
	// The window's own, shared on purpose: it reads this when it opens and
	// writes it on every change, so the two stay in step.
	set_property("maximizerLastFilters", filters);

	// With no filter at all maximize() returns before doing anything, which
	// would read as "nothing helps". Say what is actually wrong.
	if (filters == "") {
		refuse("Every filter is off, so there is nothing for the maximizer to suggest.");
		return;
	}

	maximizer_result [int] rows = maximize(expr, maxPrice, priceLevel, scope, filters);

	mxrRunnable [int] runnable;
	foreach i, r in rows {
		runnable[i].command = r.command;
		runnable[i].equipment = mxrIsEquipment(r.effect, r.command);
	}
	map_to_file(runnable, MXR_LAST_FILE);

	buffer out;
	out.append("{\"ok\":true,\"error\":\"\",");
	out.append("\"expr\":" + mxrQuoted(expr) + ",");
	out.append("\"current\":" + current_maximizer_score(expr).to_string("%.2f") + ",");
	// False after an expression KoLmafia could not parse, or one whose
	// constraints nothing met. WHAT IT SAID ABOUT IT does not come with it: see
	// mxr_relay.ash's header for why the gCLI keeps that to itself here.
	out.append("\"succeeded\":" + (last_maximizer_succeeded() ? "true" : "false") + ",");
	out.append("\"settings\":" + mxrSettingsNow().mxrSettingsJson() + ",");
	out.append("\"rows\":[");
	boolean first = true;
	foreach i, r in rows {
		if (!first) out.append(",");
		first = false;
		out.append(rowJson(i, r));
	}
	out.append("]}");
	out.write();
}
