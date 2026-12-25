// tests/fax.test.js -- the Fax page wears the house widgets, and asks before it spends.
//
// Run: node tests/fax.test.js   (.github/check.py runs it too)
//
// A SOURCE TEST, because this is a DOM page and there is no DOM here. What it pins is one
// ordering that cannot be seen by reading either file alone, and a handful of facts that would
// otherwise drift back now that the page has moved onto the shared widgets.
//
// THE ORDERING IS WHY THIS FILE EXISTS. combo() does select.parentNode.insertBefore(), so calling
// it on a select that is not in the document yet is a TypeError -- and the call sits at the top
// level of an IIFE, so the throw takes drawStatus() and draw() with it and the page comes up as two
// empty boxes with nothing in the console. That happened. It is exactly the shape of failure a
// screenshot catches and a reading does not.

const fs = require('fs');
const path = require('path');

const here = path.join(__dirname, '..');
const read = (f) => fs.readFileSync(path.join(here, f), 'utf8');

const page = read('relay/relay_Fax.ash');
const lib = read('relay/fax_relay.ash');
const doer = read('relay/fax_request.ash');
const js = read('relay/fax.js');
const css = read('relay/sms.css');

// Without the comments: every one of these files explains itself at length, and most of the words
// below appear in their prose as well as in their code.
const pageCode = page.replace(/^[ \t]*\/\/.*$/gm, '');
const jsCode = js.replace(/^[ \t]*\/\*[\s\S]*?\*\//gm, '').replace(/^[ \t]*\/\/.*$/gm, '');

let failed = 0;
function check(ok, what) {
	if (ok) { console.log('ok   ' + what); return; }
	failed++;
	console.error('FAIL ' + what);
}

// --- the ordering that broke the page ---------------------------------------------------------

const attached = jsCode.indexOf('root.appendChild(controls)');
const comboCall = jsCode.indexOf('window.smsCombo(pick)');
check(attached >= 0, 'the controls are put in the document');
check(comboCall >= 0, 'the combo is asked for');
check(attached >= 0 && comboCall > attached,
	'and asked for only after the select is in the document');

// sms_match.js before sms_combo.js before the page's own script: the combo wants the flattening,
// and the page wants the function to exist by the time it calls it itself.
const order = [...pageCode.matchAll(/smsScriptTag\("([a-z_.]+)"\)/g)].map((m) => m[1]);
check(order.join(',') === 'sms.js,sms_match.js,sms_combo.js,fax.js',
	'the scripts load in an order that works, got ' + order.join(', '));

// --- the two sections -------------------------------------------------------------------------

check(/smsBoxStart\(out, "fax-head", "Fax Machine", true, true\)/.test(pageCode),
	'the machine has a section, and it is the one that names the page');
check(/smsBoxStart\(out, "fax-monsters", "Monsters", true, false\)/.test(pageCode),
	'the list has a section, and it does not name the page again');
check((pageCode.match(/smsBoxEnd\(out\)/g) || []).length === 2, 'and both are closed again');

// The first bar IS the page's name -- smsBoxStart's last argument makes it the <h1> -- so a
// heading written above it is the page named twice.
check(!/<h1>/.test(pageCode), 'the page writes no heading of its own');

// Each section is filled by the script, so both have to be addressable.
check(/id='fax-machine'/.test(pageCode), 'the machine section is addressable');
check(/id='fax-root'/.test(pageCode), 'the list section is addressable');
check(/machineRoot\.appendChild\(status\)/.test(jsCode),
	'and the script draws the status into the machine one');

// --- nothing acts without being asked -----------------------------------------------------------

// THE WHOLE POINT OF THE PAGE'S CAUTION. Every act here spends something that cannot be got back
// in the same day, so each one goes through smsAsk and none of them calls act() directly from a
// click. This checks the three call sites rather than the count, because the failure to catch is
// one of them losing its question while the others keep theirs.
const asks = (jsCode.match(/window\.smsAsk\.show\(/g) || []).length;
check(asks === 2, 'both kinds of act ask first (the machine, and a row), got ' + asks);
const clickHandlers = [...jsCode.matchAll(/addEventListener\('click', function \([^)]*\) \{([\s\S]{0,400}?)\n\t\t\t\}\)/g)]
	.map((m) => m[1]);
clickHandlers.forEach(function (body, i) {
	if (body.indexOf('act(') < 0) return;
	check(body.indexOf('smsAsk.show') >= 0 && body.indexOf('smsAsk.show') < body.indexOf('act('),
		'click handler ' + (i + 1) + ' reaches act() only through the question');
});
// Never "OK": the word on the button is the act, so a reader answering it knows what they said
// yes to without reading back up.
check(!/'OK'/.test(jsCode) && !/"OK"/.test(jsCode), 'and the word that acts is never "OK"');
check(/'sms-ask-go'/.test(jsCode), 'the word that spends is painted as the loss it is');
check(/\.sms-ask-go \{[^}]*--sms-bad/.test(css.replace(/\/\*[\s\S]*?\*\//g, '')),
	'and the stylesheet paints it');

// --- what it must never carry onto a public page ------------------------------------------------

// A bot's list names a player's handle in two of its rows, and the command is the only place that
// handle legitimately goes -- see smsBotRows in sms_data.ash. The page must therefore show
// `shown` and send `command`, and never show the command.
check(/row\.appendChild\(wikiLink\(m\.name\)\)/.test(jsCode),
	'a row is titled by the name a reader should see');
check(/command: m\.bots\[bot\]/.test(jsCode), 'and the command is what gets sent');
check(!/textContent = m\.bots\[bot\]/.test(jsCode) && !/el\('span', 'fax-cat', m\.bots/.test(jsCode),
	'and the command is never drawn into the row');
// The ASH half reads the fields apart for the same reason.
check(/faxJson\(mon\.shown\)/.test(lib) && /faxJson\(mon\.command\)/.test(lib),
	'the JSON carries the two fields apart');

// --- the widgets it wears -----------------------------------------------------------------------

// One stylesheet for the project. A file of this page's own would hold a second copy of the same
// tokens and the same geometry, and the copy nobody is looking at is the one that drifts.
check(/smsStyleLink\("sms.css"\)/.test(pageCode), 'the page links the project stylesheet');
check((pageCode.match(/smsStyleLink\(/g) || []).length === 1, 'and only that one');
check(!/images\/styles\.css/.test(pageCode),
	"and not KoL's own, which no page of ours links");
check(/<div id='fax'>/.test(pageCode), 'the page div is addressable by the stylesheet');

// Every control is the house button, so none of them is the browser's.
check(!/el\('button', 'fax-/.test(jsCode), 'no button is left wearing only a class of its own');
check((jsCode.match(/el\('button', 'sms-btn/g) || []).length === 2,
	'both kinds of button are the house one');

// The shared placeholder is "type to find an item", and these are categories.
check(/data-sms-ask', 'every category'/.test(jsCode), 'the category box says what it is');

// --- the wiki link is the shared one --------------------------------------------------------------

// The names on this page are the bots' own rather than KoLmafia's, so some are not wiki titles at
// all: the search fallback matters more here than anywhere else it is used.
check(/smsPure\.wikiHref\(name\)/.test(jsCode), 'a monster links to the wiki by search');
check(/'sms-wiki fax-name'/.test(jsCode), 'and does it as every other wiki link on every page');
check(/SMS_WIKI_WINDOW/.test(jsCode), 'into the one window they all share');
check(/referrerpolicy/.test(jsCode) && !/rel = 'noreferrer'/.test(jsCode),
	'with the Referer kept off by the attribute that does not cancel the reuse');
// The click is sms.js's, delegated. A listener here would be a second one on the same anchor.
check(!/cowlOpenWiki|smsOpenWiki/.test(jsCode),
	'and no click handler of its own, since the shared one already has it');

// --- the endpoint -----------------------------------------------------------------------------

// The page sends these three verbs and nothing else; the endpoint answers these three and refuses
// the rest by name. A verb spelt two ways is a button that is simply inert.
['receive', 'send', 'request'].forEach(function (verb) {
	check(jsCode.indexOf("act: '" + verb + "'") >= 0 || jsCode.indexOf("act: triple[0]") >= 0,
		'the page can send ' + verb);
	// Either sense: the first two are matched and returned on, the last is the one the endpoint
	// guards with `act != "request"` before reading the fields only a request has.
	check(new RegExp('act [=!]= "' + verb + '"').test(doer), 'and the endpoint knows ' + verb);
});
check(/fax_request\.ash\?/.test(jsCode), 'and it is asked at the endpoint the repository ships');

if (failed) {
	console.error('\n' + failed + ' check(s) FAILED');
	process.exit(1);
}
console.log('all checks passed');
