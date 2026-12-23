// tests/mxr.test.js -- the Maximizer page's look, and the names its four files have to spell
// the same way.
//
// Run: node tests/mxr.test.js   (.github/check.py runs it too)
//
// WHY THIS IS A TEST OF THE SOURCE. The page draws itself in the browser from a JSON blob, so
// there is no rendering to assert against without a DOM and a running KoLmafia, and the checker
// has neither. What can be pinned here is every decision that produced the look -- how many
// sections it opens and which holds what, that the expression is one free box rather than a
// field with a dropdown beside it, that the action buttons sit on both sides of the list -- and
// every name the ASH and the script have to agree on.
//
// Each of those is a thing somebody could undo while the file still parsed, and every one of
// them breaks in silence: a fold that never comes back, a box that turns into a thousand-option
// dropdown, a save posting a field no endpoint reads.

const fs = require('fs');
const path = require('path');

const here = path.join(__dirname, '..');
const read = (f) => fs.readFileSync(path.join(here, f), 'utf8');

const page = read('relay/relay_Maximizer_New.ash');
const lib = read('relay/mxr_relay.ash');
const runner = read('relay/mxr_run.ash');
const execer = read('relay/mxr_exec.ash');
const prefs = read('relay/mxr_prefs.ash');
const js = read('relay/mxr.js');
const combo = read('relay/sms_combo.js');
const css = read('relay/sms.css');

// Without the comments, for the checks about what a file WRITES rather than what it says: these
// files explain themselves at length, and a sentence mentioning a tag is not the same as
// drawing one.
const code = (text) => text.replace(/^[ \t]*\/\/.*$/gm, '');

let failed = 0;
function check(ok, what) {
	console.log((ok ? 'ok   ' : 'FAIL ') + what);
	if (!ok) failed++;
}

function same(what, got, want) {
	const a = JSON.stringify(got), b = JSON.stringify(want);
	check(a === b, what + (a === b ? '' : ` -- got ${a}, wanted ${b}`));
}

// --- two sections, and which is which ---------------------------------------------------------

// IN ORDER, because which section a thing is in is the whole of the arrangement: the controls in
// the first, the results in the second.
const boxes = [...page.matchAll(/smsBoxStart\(out, "([^"]+)", "([^"]+)"/g)];
same('the page opens exactly two sections', boxes.map((m) => m[2]),
	['Modifier Maximizer', 'Results']);
check((page.match(/smsBoxEnd\(out\)/g) || []).length === 2, 'and closes both');

// Each section's body is the div the script fills, and the first holds the controls -- a page
// that wrote them the other way round would still have two bars with the right names on them.
const order = [...page.matchAll(/smsBoxStart\(out, "[^"]+", "([^"]+)"|id='mxr-(controls|results)'/g)]
	.map((m) => m[1] || m[2]);
same('each section holds the div the script fills', order,
	['Modifier Maximizer', 'controls', 'Results', 'results']);

// The first bar carries the page's name, so a heading above it would be the page named twice.
check(!/<h1/.test(code(page)), 'no heading of its own above the bars');

// --- the folds --------------------------------------------------------------------------------

// Three names, four files. The page writes the ids, the script reads them to know what to post,
// and the endpoint writes a preference per field; a name spelt one way in one of them does not
// fail, it just stops remembering.
const boxesBlock = (js.match(/var BOXES = \{([^}]*)\}/) || [, ''])[1];
const foldFields = [...boxesBlock.matchAll(/(\w+): '([^']+)'/g)].map((p) => [p[1], p[2]]);
same('the script knows two sections', foldFields.map((f) => f[0]), ['controls', 'results']);
for (const [field, id] of foldFields) {
	check(page.includes(`"${id}"`), `the page draws the ${field} section as ${id}`);
	check(new RegExp(`mxrSaveFold\\(f, "${field}"`).test(prefs),
		`and the endpoint reads a field called ${field}`);
}

// The groups inside the results are the other kind of fold, and they go to the same endpoint.
check(/mxr_prefs\.ash\?collapsed=/.test(js), 'the script posts which groups are shut');
check(/f contains "collapsed"/.test(prefs), 'and the endpoint reads that too');

// NOTHING TAKES A PREFERENCE NAME FROM THE REQUEST. A relay script answers any page in the
// browser, so an endpoint reading name= and value= would let anything write any setting this
// install has. Every preference this endpoint writes is a constant declared in the library.
// Every name reaching set_property is either a library constant or mxrSaveFold's own parameter,
// which its callers below are then checked to pass a constant to. What must never appear is a
// name read out of the request.
const written = [...code(prefs).matchAll(/set_property\(([^,]+),/g)].map((m) => m[1].trim());
check(written.length > 0, 'the endpoint writes at least one preference');
check(written.every((n) => /^MXR_PREF_[A-Z_]+$|^pref$/.test(n)),
	'every name it writes is a constant or the helper\u2019s own parameter');
check(!/set_property\(\s*(form_field|f\[)/.test(code(prefs)),
	'and never a name taken from the request');

// What the helper is handed, which is where the constants actually enter.
const handed = [...code(prefs).matchAll(/mxrSaveFold\(f, "[^"]+", ([^)]+)\)/g)].map((m) => m[1].trim());
check(handed.length === foldFields.length, 'each section is saved through the helper');
check(handed.every((n) => /^MXR_PREF_[A-Z_]+$/.test(n)),
	'and handed a constant every time');

for (const name of new Set(written.concat(handed).filter((n) => n !== 'pref'))) {
	check(new RegExp(`string ${name} = "`).test(lib), `${name} is spelled in the library`);
}

// And it is sent no password hash, for the reason its header gives: the sibling pages' save
// endpoints read none either, and sending one writes the session hash to the gCLI log per fold.
check(!/pwd/.test(code(prefs)), 'the save endpoint neither wants nor reads a pwd');
check(!/mxr_prefs\.ash[^']*pwd/.test(js), 'and the script sends it none');

// --- one box, not a field and a dropdown -------------------------------------------------------

// The select is still there -- it is the list the box offers -- but it is the combo's source
// rather than a control of its own, and data-sms-free is what says the typed text is the answer.
check(/data-sms-free', 'on'/.test(js), 'the expression is a free combo');
check(/element\('select', 'mxr-recent'\)/.test(js), 'over the select of recent expressions');
check(/window\.smsCombo \? window\.smsCombo\(recent\)/.test(js),
	'and the page asks for its box there and then');

// THE TEXT FIELD IS GONE. Leaving one beside the combo is exactly the two-controls-for-one-
// question this undid.
check(!/expr\.type = 'text'/.test(code(js)), 'no second text field for the expression');

// sms_combo.js has to exist by the time that call runs, and it wants sms_match.js before it.
// The order is the whole assertion.
const scripts = [...page.matchAll(/smsScriptTag\("(sms_match\.js|sms_combo\.js|mxr\.js)"\)/g)]
	.map((m) => m[1]);
same('the combo is loaded before the page script', scripts,
	['sms_match.js', 'sms_combo.js', 'mxr.js']);

// The free box's three departures from a picker, each of which is why a <datalist> was the wrong
// tool here: the box carries the field's name, focus shows the whole list, and Enter is the
// page's unless you arrowed into the list.
check(/if \(free && name\)/.test(combo), 'a free box takes the field name off the select');
check(/narrow\(free\)/.test(combo), 'focus shows the whole list rather than what matches');
check(/if \(free && !moved\)/.test(combo), 'and Enter stays the page\u2019s until you arrow');

// --- the buttons above the list as well as below -----------------------------------------------

// Built once and used twice, so the two rows cannot drift apart.
check((js.match(/function actionRow\(\)/g) || []).length === 1, 'one row of buttons is defined');
check((js.match(/results\.appendChild\(actionRow\(\)\)/g) || []).length === 2, 'and drawn twice');

// WITH THE LIST BETWEEN THEM. Taken from the order the three are appended rather than from the
// count, since two rows appended one after the other would also be "twice".
const built = [...js.matchAll(/results\.appendChild\((actionRow\(\)|list)\)/g)].map((m) => m[1]);
same('with the suggestions between them', built, ['actionRow()', 'list', 'actionRow()']);

check(/function refreshActions\(\)/.test(js), 'both rows are enabled together');
check(!/(equipAll|execSelected)\.disabled =/.test(code(js)),
	'and nothing sets a button disabled on its own');

// --- the house button --------------------------------------------------------------------------

// Every <button> the script makes wears a class the stylesheet draws. The group heading is the
// one that must NOT be the house button: a heading that looks like Equip All reads as something
// to do rather than as a fold, and eight of them turn one list into eight panels.
const madeButtons = [...js.matchAll(/element\('button', '([^']*)'/g)].map((m) => m[1]);
check(madeButtons.length > 0, 'the script makes buttons');
for (const cls of madeButtons) {
	const drawn = cls === 'mxr-groupname'
		? /\.mxr-rows button\.mxr-groupname \{/.test(css)
		: /\bsms-btn\b/.test(cls);
	check(drawn, `a button classed '${cls}' is one the stylesheet draws`);
}
check(/\.mxr-rows button\.mxr-groupname \{[^}]*appearance: none;/.test(css),
	'the group heading resets the browser\u2019s own button');

// AND THE PAGE WRITES NONE OF ITS OWN. Every button here is built by the script, so a <button>
// in the ASH is one nothing above has looked at -- the sibling pages' sweep walks a list of
// files this page is not on, and a control that looks like it came from somewhere else is
// exactly what nothing reports.
const markup = page.match(/<button[^>]*>/g) || [];
for (const b of markup) {
	check(/\bsms-btn\b/.test(b), `the page draws its button: ${b.trim()}`);
}

// The labels are title case, like the bars above them.
const labels = [...js.matchAll(/element\('button', '[^']*', '([^']+)'\)/g)].map((m) => m[1]);
same('the buttons are titled like the bars', labels.filter((l) => /^[a-z]/.test(l)), []);
same('and these are them', labels, ['Maximize', 'All', 'None', 'Equip All', 'Exec Selected']);

// --- no gCLI surface -----------------------------------------------------------------------------

// A refused command's reason is deliberately not read here: KoLmafia keeps one mirror for the
// whole process, so a page that opened its own would take it from anything else using it. This
// pins that decision rather than leaving it to a comment, because the way back in is one line.
for (const [name, text] of [['the library', lib], ['the run endpoint', runner],
		['the exec endpoint', execer], ['the page', page], ['the script', js]]) {
	// THE MACHINERY, not the word: "The gCLI says why." is the message these files
	// deliberately DO carry, so a bare /gcli/ matches the very thing being kept.
	check(!/gcliEnsureMirror|gcliWhy|gcliMirrorLength|["']mirror\b|cli_execute\("mirror/
		.test(code(text)), `${name} opens no gCLI mirror`);
}

// What it says instead, in both places a refusal can come from.
check(/The gCLI says why\./.test(runner) || /The gCLI says why\./.test(js),
	'a refused maximize says where the reason is');
check(/The gCLI says why\./.test(execer), 'and so does a command that would not run');

// --- the rows the browser may ask to run ----------------------------------------------------------

// THE BROWSER SENDS ROW NUMBERS, NEVER COMMANDS, so the most any page can get out of the exec
// endpoint is a suggestion the maximizer already made.
check(!/form_field\("command"\)/.test(execer), 'the exec endpoint takes no command from the page');
check(/file_to_map\(MXR_LAST_FILE/.test(execer), 'it runs what the last answer wrote');
check(/form_field\("pwd"\) != my_hash\(\)/.test(execer), 'and only with the password hash');
check(/form_field\("pwd"\) != my_hash\(\)/.test(runner), 'as does maximizing');

// --- the README names the preferences this page really writes -----------------------------------
//
// A README that names a preference the code never writes is worse than one that names none: it
// is a name somebody will go looking for in their settings file, or set by hand expecting it to
// do something. The sibling pages' suite pins their names the same way, and that check only
// matches a `bsk` prefix.
//
// KoLmafia's OWN preferences are deliberately not in this set. The README names them -- they are
// what this page falls through to -- and they are the window's to declare, not this repository's.
const readme = read('README.md');
const theirs = /^maximizer/;
const claimed = [...new Set((readme.match(/`(relayMxr|mxr)[A-Za-z]+`/g) || [])
	.map((m) => m.replace(/`/g, '')))].filter((n) => !theirs.test(n));
check(claimed.length > 0, 'the README names this page\u2019s preferences');
const real = new Set((lib.match(/string MXR_PREF_[A-Z_]+ = "([^"]*)"/g) || [])
	.map((m) => m.replace(/.*"([^"]*)"/, '$1')));
const unreal = claimed.filter((n) => !real.has(n));
check(unreal.length === 0,
	'and every one of them is a name the code writes' + (unreal.length ? ' -- not: ' + unreal.join(', ') : ''));

console.log(failed === 0 ? 'all checks passed' : failed + ' check(s) FAILED');
process.exit(failed === 0 ? 0 : 1);
