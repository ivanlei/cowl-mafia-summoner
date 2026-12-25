// tests/bsk.test.js -- the tokens the busking page and its script have to spell the same way.
//
// Run: node tests/bsk.test.js   (.github/check.py runs it too)
//
// None of this needs a browser, and none of it is about what the script DOES. It is about the
// names three files have to agree on, every one of which breaks in silence when they drift: a
// button that opens a box saying "Wear undefined", a description that never comes, a cast that
// works and then reloads a page that is not there.
//
// A name only one side spells wrong is exactly the bug a test is for. Nothing throws, nothing
// is logged, and the page looks finished.

const assert = require('assert');
const fs = require('fs');
const path = require('path');

const here = path.join(__dirname, '..');
const read = (f) => fs.readFileSync(path.join(here, f), 'utf8');

const page = read('relay/relay_Beret_Busking.ash');
const lib = read('relay/bsk_relay.ash');
const doer = read('relay/bsk_do.ash');
const js = read('relay/bsk.js');
const smsjs = read('relay/sms.js');

let failed = 0;
function check(ok, what) {
	console.log((ok ? 'ok   ' : 'FAIL ') + what);
	if (!ok) failed++;
}

// --- what the question is built out of -------------------------------------------------------

// The box over the row says what the cast will do, out of attributes the row wrote onto its own
// button. A name spelt one way in the ASH and another in the script does not fail: the attribute
// reads back null, the `|| ''` behind it turns that into nothing, and the question comes up
// having quietly dropped the part that says what it costs.
['power', 'wears', 'fetches', 'left', 'hatrack'].forEach((field) => {
	const attr = 'data-bsk-' + field;
	check(page.indexOf(attr) > 0, 'the button writes ' + attr);
	check(js.indexOf(attr) > 0, 'and the box reads ' + attr);
});

// --- `go` is what separates asking from acting -----------------------------------------------

// THE HREF MUST NOT CARRY IT. bsk_do.ash acts only on `go`, and the script adds it once the box
// has been answered — so a button whose href already had it would cast on a plain click, with
// the script not running and nobody asked.
const href = page.match(/href='bsk_do\.ash\?[^']*'/);
check(!!href, 'the button points at bsk_do.ash');
check(href && !/[?&](amp;)?go=/.test(href[0]),
	'and its href carries no go, so a click alone cannot cast');
check(/'GET',\s*link\.getAttribute\('href'\)\s*\+\s*'&go=1&ajax=1'/.test(js),
	'the script is what adds go, with ajax beside it');
check(/form_field\("go"\)\s*==\s*""/.test(doer),
	'and bsk_do.ash refuses to act without it');

// --- the reload target ------------------------------------------------------------------------

// A successful cast replaces the page, because every row below is drawn for a cast that is now
// over. The script names the page in a string; the ASH names it in BSK_PAGE. They are the same
// file, and the rename that stage four does would otherwise leave a cast landing on a 404 — with
// the busk already spent, which is the one failure here that cannot be taken back.
const named = lib.match(/string BSK_PAGE = "([^"]+)"/);
check(!!named, 'bsk_relay.ash names the page in BSK_PAGE');
check(named && js.indexOf("'" + named[1] + "?busked='") > 0,
	'and the script reloads exactly that file, got BSK_PAGE=' + (named && named[1]));

// The receipt the reload asks for is a parameter the page actually reads.
check(/form_field\("busked"\)/.test(page), 'the page reads the busked parameter it is sent');

// --- describing an effect ----------------------------------------------------------------------

// The description box was written for items and now serves both. Which kind a descid belongs to
// is not in the descid, so the icon says — and an icon that says nothing is an item, which is
// what keeps every item icon on the two older pages exactly as it was.
check(/data-desc-kind='effect'/.test(lib),
	'an effect icon says which kind of description it wants');
check(/kind === 'effect'/.test(smsjs), 'and sms.js knows that spelling');
check(/desc_effect\.php\?whicheffect=/.test(smsjs), 'asking KoL the effect page');
check(/desc_item\.php\?whichitem=/.test(smsjs), 'and the item page is still the default');

// An icon with no kind must still be an item: the two older pages write none.
check(!/data-desc-kind/.test(read('relay/relay_Meowster_Thief.ash')),
	'Meowster Thief writes no kind, so it must go on meaning item');

// --- the confirmation page is gone ---------------------------------------------------------------

// It was two navigations away from the list you were reading, to be told what the row you pressed
// already said. What replaces it is the box, so nothing should be left drawing the old question.
check(doer.indexOf('bskPlanRow') < 0, 'bsk_do.ash draws no plan table any more');
check(doer.indexOf('Dress, Busk, and Put It All Back') < 0, 'and no second button of its own');
check(/form_field\("ajax"\)/.test(doer), 'it answers the box over ajax instead');

// --- window.confirm is never the question ---------------------------------------------------------

// A WKWebView whose host app implements no runJavaScriptConfirmPanel delegate does not show a
// dialog and does not block: the call returns false at once, and a control guarded by one does
// nothing at all there, silently. These pages are read on an iPad.
//
// THE BOX IS SHARED NOW, in sms.js, since a second page has something to ask before doing. So
// what is checked here is that this page still goes through it and has not grown a confirm of
// its own back; the box itself is checked in tests/sms.test.js, once, for every page.
const shared = read('relay/sms.js');

// COMMENTS STRIPPED BEFORE LOOKING. Both files have a note explaining why window.confirm is not
// used, and a check that merely searched the text found the warning and called it the crime --
// which it did, on the first run after the box moved.
const code = (src) => src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '');
check(code(js).indexOf('window.confirm') < 0, 'nothing here asks through window.confirm');
check(code(shared).indexOf('window.confirm') < 0,
	'and nothing in the shared script does either');
check(js.indexOf('window.smsAsk.show(') > 0, 'the question goes through the shared box');
check(shared.indexOf("className = 'sms-ask'") > 0, 'which is a box of our own');
check(read('relay/sms.css').indexOf('.sms-ask {') > 0, 'and which the stylesheet draws');

// The words are what stays this page's own, and they are the part that must be true: a busk
// cannot be taken back, so the question has to say so before the button that does it.
check(/Spends one of your/.test(js), 'the question still says what pressing it spends');
check(js.indexOf("'Busk'") > 0, 'and the word that acts is the word for the act');

// --- no button is left to the platform -------------------------------------------------------------

// A bare <button> is the platform's, which inside the relay browser is a blue rounded pill
// beside the game's own chunky square ones. KoL states its shape outright in styles.css --
// `input.button { border: 2px black solid; ... -webkit-appearance: none }` -- and
// appearance:none is the load-bearing line: without it Safari keeps drawing the pill and
// ignores most of the rest.
//
// Every <button> on every page of this project, and the one <a> drawn as one. A class missing
// here is a control that looks like it came from somewhere else, which nothing reports.
const css = read('relay/sms.css');
const drawn = ['sms-btn', 'sms-tab', 'sms-close', 'bsk-go'];
[
	['relay/relay_Beret_Busking.ash', page],
	['relay/relay_Meowster_Thief.ash', read('relay/relay_Meowster_Thief.ash')],
	['relay/relay_Summon_my_Summoner.ash', read('relay/relay_Summon_my_Summoner.ash')],
	['relay/sms.js', smsjs],
	['relay/mt.js', read('relay/mt.js')],
	['relay/bsk.js', js]
].forEach(([name, text]) => {
	const buttons = text.match(/<button[^>]*>/g) || [];
	buttons.forEach((b) => {
		check(drawn.some((c) => b.indexOf(c) > 0), name + ' draws its button: ' + b.trim());
	});
});
// The two the shared box builds as elements rather than as markup -- the same class as every
// button these pages draw, so the question's buttons are not a second kind of button.
check((shared.match(/className = 'sms-btn/g) || []).length === 2,
	'and the question box builds both of its buttons out of the same class');

// --- the folds are remembered under one set of names ------------------------------------------

// Three spellings have to agree for a fold to survive a reload: the id the page writes on the
// <details>, the field the script sends, and the field the endpoint reads. None of them fails
// loudly -- a box whose id the script cannot find is simply never wired, and a field the
// endpoint does not know is written nowhere, so the fold just quietly stops being remembered.
const foldFields = (js.match(/var BOXES = \{([^}]*)\}/) || [, ''])[1]
	.split(',').map((bit) => bit.split(':')[0].trim()).filter(Boolean);
const foldIds = (js.match(/var BOXES = \{([^}]*)\}/) || [, ''])[1]
	.split(',').map((bit) => (bit.split(':')[1] || '').trim().replace(/'/g, '')).filter(Boolean);
const prefs = read('relay/bsk_prefs.ash');

check(foldFields.length === 3, 'the script remembers three boxes, got ' + foldFields.length);
const unread = foldFields.filter((f) => !prefs.includes('"' + f + '"'));
check(unread.length === 0, 'and the endpoint reads every field it sends'
	+ (unread.length ? ' -- not: ' + unread.join(', ') : ''));
const undrawn = foldIds.filter((id) => !page.includes('"' + id + '"'));
check(undrawn.length === 0, 'and the page draws a box with every id it looks for'
	+ (undrawn.length ? ' -- not: ' + undrawn.join(', ') : ''));

// The receipt is not remembered on purpose: it exists only on the load after a cast, so a
// reader who shut it would be shutting the next one too.
check(!foldIds.includes('bsk-busked'), 'and the receipt box is not among them');

// The names themselves live in the library, not on the page, because the endpoint has a main()
// of its own and so cannot import the page. Spelled in two places they drift.
['BSK_PREF_HEAD', 'BSK_PREF_RESULTS', 'BSK_PREF_OUTFIT'].forEach((name) => {
	check(new RegExp('string ' + name + ' =').test(lib), name + ' is declared in the library');
	check(!new RegExp('string ' + name + ' =').test(page), 'and not again on the page');
	check(prefs.includes(name), 'and the endpoint writes it by that name');
});

// --- the README names the preferences the code actually writes ---------------------------------

// A reader looks these up to find a setting in their own settings file, so a name here that the
// code never writes sends them looking for a line that does not exist. Five of the eight were
// wrong -- written relayBsk*, where BSK_PREF_PREFIX makes them bsk* -- and nothing said so,
// because a README cannot be run.
const readme = read('README.md');
const prefix = (lib.match(/string BSK_PREF_PREFIX = "([^"]*)"/) || [, ''])[1];
check(prefix !== '', 'the library declares a preference prefix, got ' + JSON.stringify(prefix));

// Every name the README puts in backticks that looks like one of this page's.
const claimed = Array.from(new Set((readme.match(/`(relayBsk|bsk)[A-Za-z]+`/g) || [])
	.map((m) => m.replace(/`/g, ''))));
check(claimed.length === 8, 'the README names eight of them, got ' + claimed.length);

// A name the code writes: a literal in the library, or the prefix with a suffix it builds on.
const built = (read('relay/bsk_gear.ash').match(/prefix \+ "([A-Za-z]+)"/g) || [])
	.map((m) => prefix + m.replace(/.*"([A-Za-z]+)"/, '$1'));
const real = new Set(built.concat(
	(lib.match(/string BSK_PREF_[A-Z]+ = "([^"]*)"/g) || [])
		.map((m) => m.replace(/.*"([^"]*)"/, '$1'))));
const wrong = claimed.filter((n) => !real.has(n));
check(wrong.length === 0, 'and every one of them is a name the code writes'
	+ (wrong.length ? ' -- not: ' + wrong.join(', ') : ''));

// No pwd: the two siblings send one and neither reads it, and a fold should not write the
// session's hash into the gCLI log.
check(!/pwd/.test(js), 'the fold save sends no session hash');

check(/-webkit-appearance: none/.test(css), 'the stylesheet turns the platform button off');
check(/border: 2px solid var\(--sms-btn-edge\)/.test(css), 'and gives it KoL\u2019s 2px edge');
check(!/\.sms-btn[^{]*\{[^}]*border-radius: [1-9]/.test(css), 'with no radius on it');

// --- the long lists are boxes you can type at --------------------------------------------------

// sms_combo.js converts every select on a page that loads it. This page has both kinds in one
// form -- gear scope out of three, a modifier out of 92 -- and three options is a dropdown, not
// a list you type at. So the short ones opt OUT by name, and the long ones say what they hold.
(function () {
	const head = read('relay/bsk_relay.ash');
	const order = [...head.matchAll(/smsScriptTag\("([a-z_]+\.js)"\)/g)].map((m) => m[1]);
	check(
		order.indexOf('sms_match.js') >= 0 && order.indexOf('sms_combo.js') > order.indexOf('sms_match.js'),
		'the head loads sms_match.js before sms_combo.js (loads: ' + order.join(', ') + ')'
	);

	const src = read('relay/relay_Beret_Busking.ash');
	// Found by walking back from the field name to the <select that opens the tag, rather than
	// by a regex built from the name: the field written as `" + field + "` is not a literal, and
	// escaping it for a pattern is how an earlier version of this check matched \s inside the
	// word "scope" and reported a tag it had never found.
	function tagFor(field) {
		const at = src.indexOf("name='" + field + "'");
		if (at < 0) return '';
		const open = src.lastIndexOf('<select', at);
		return open < 0 ? '' : src.slice(open, at + field.length + 8);
	}
	[['scope', 'off'], ['priceLevel', 'off'], ['mod', 'ask'], ['" + field + "', 'ask']].forEach(function (pair) {
		const want = pair[1] === 'off' ? "data-sms-combo='off'" : 'data-sms-ask';
		const tag = tagFor(pair[0]);
		check(tag !== '', 'the ' + pair[0] + ' select is found at all');
		check(tag.indexOf(want) >= 0, 'the ' + pair[0] + ' select carries ' + want);
	});

	// The wording is the caller's, because "type to find a pants" is not a sentence.
	check(
		/"type to find a hat"/.test(src) && /"type to find pants"/.test(src),
		'and each outfit slot says its own, rather than one built from the label'
	);
})();

console.log(failed === 0 ? 'all checks passed' : failed + ' check(s) FAILED');
process.exit(failed === 0 ? 0 : 1);
