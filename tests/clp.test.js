#!/usr/bin/env node
// tests/clp.test.js -- Summon Clip Art: the decisions in the browser, and the contract between the
// page and its script.
//
//     node tests/clp.test.js
//
// WHAT IS WORTH PINNING here, and it is not the page's looks:
//
//  * THAT THE SORT TOKEN SURVIVES THE PREFERENCE. The script writes it, sms_prefs.ash checks it
//    against a shape before storing it, and a token the checker refuses is stored as nothing -- so
//    the page would forget its sort with no error anywhere to explain it. This was not a
//    hypothetical: the first draft wrote "name asc" with a space against a checker that wants
//    "name:asc" with a colon, and every sort would have been forgotten silently. The regex is read
//    out of the ASH rather than copied here, so the two cannot drift apart again.
//  * THAT THE TICK TOKENS SURVIVE IT TOO. The same endpoint holds the ticks to [a-z0-9 -], which is
//    why a token with a dot in it would be thrown away -- the page this one sits beside had exactly
//    that problem when its filters were first written.
//  * WHICH WAY A COLUMN OPENS. A number column that opens A-Z is a column nobody wanted, and the
//    reader cannot tell a deliberate direction from a forgotten one.
//  * THAT EVERY WORD OF THE FIND BOX HAS TO MATCH. "clock food" is a reasonable way to ask, and a
//    plain indexOf of the joined query matches nothing at all.
//  * THE CONTRACT BETWEEN THE TWO FILES. The script reads elements and attributes the page writes,
//    and nothing tells it when one is renamed.

'use strict';

const fs = require('fs');
const path = require('path');

const clpPure = require('../relay/clp.js');

let failed = 0;
function check(ok, what) {
	if (ok) {
		console.log('  ok   ' + what);
		return;
	}
	failed += 1;
	console.error('  FAIL ' + what);
}

function read(file) {
	return fs.readFileSync(path.join(__dirname, '..', 'relay', file), 'utf8');
}

// WITHOUT THE COMMENTS, for any check about what the code DOES. The files here explain themselves
// at length, so a check for a thing the code must not contain matches the paragraph saying it does
// not contain it -- which is how this very test first reported that clp_do.ash posts a clip number.
function code(file) {
	return read(file)
		.replace(/\/\*[\s\S]*?\*\//g, ' ')
		.split('\n')
		.map(function (line) { return line.replace(/(^|\s)\/\/.*$/, '$1'); })
		.join('\n');
}

const page = read('relay_Summon_Clip_Art.ash');
const js = read('clp.js');
const data = read('sms_data.ash');
const prefs = read('sms_prefs.ash');

// --- the sort token, against the checker that will store it ---------------------------------

// Read out of sms_data.ash rather than written here. A copy would pass this file forever while the
// ASH moved on, which is the one failure a pinning test must not have.
const sortLine = data.match(/create_matcher\("(\^\(cat-\)\?[^"]+)",\s*raw\)/);
check(sortLine !== null, 'smsCleanSort\u2019s shape was found in sms_data.ash');
const sortShape = sortLine ? new RegExp(sortLine[1]) : /$^/;

['name', 'kind', 'held', 'worth'].forEach(function (key) {
	[false, true].forEach(function (down) {
		const token = clpPure.sortToken(key, down);
		check(sortShape.test(token),
			'the token for ' + key + (down ? ' descending' : ' ascending')
			+ ' (' + token + ') is one sms_prefs.ash will store');
		const back = clpPure.readSortToken(token);
		check(back.key === key && back.down === down,
			'and it reads back as ' + key + (down ? ' descending' : ' ascending'));
	});
});

check(clpPure.sortToken('', false) === '', 'no column sorted writes an empty token');
check(clpPure.readSortToken('').key === '', 'and an empty token reads back as no column');
check(clpPure.readSortToken('worth').down === false,
	'a token with no direction reads as ascending rather than as undefined');

// --- the tick tokens, against the same endpoint ----------------------------------------------

const ticksLine = data.match(/create_matcher\("(\^\[a-z0-9[^"]+)",\s*raw\)/);
check(ticksLine !== null, 'smsCleanTicks\u2019s alphabet was found in sms_data.ash');
const ticksShape = ticksLine ? new RegExp(ticksLine[1]) : /$^/;

// The tokens this page actually writes, taken from the three prefixes the page uses and the words
// it uses them with. A dot or a capital anywhere in here is thrown away by the endpoint.
['p-donut', 'p-snowflake', 'k-food', 'k-combat-item', 'k-accessory', 'h-have', 'h-none']
	.forEach(function (token) {
		check(ticksShape.test(token), 'the tick token ' + token + ' is one sms_prefs.ash will store');
	});
check(ticksShape.test('p-donut k-food h-none'),
	'and several of them joined by spaces, which is how the preference holds them');

// --- which way a column opens ------------------------------------------------------------------

check(clpPure.opensDescending('held') === true, 'Have opens with the most on hand first');
check(clpPure.opensDescending('worth') === true, 'Worth opens with the valuable one first');
check(clpPure.opensDescending('name') === false, 'Item opens A to Z');
check(clpPure.opensDescending('kind') === false, 'Type opens A to Z');

// --- the Find box -------------------------------------------------------------------------------

const hay = 'borrowed time usable clock clock clock';
check(clpPure.findMatches(hay, '') === true, 'an empty query matches everything');
check(clpPure.findMatches(hay, 'clock') === true, 'one word matches');
check(clpPure.findMatches(hay, 'clock usable') === true,
	'two words in the other order still match, which is the point of splitting them');
check(clpPure.findMatches(hay, 'clock donut') === false, 'a word that is not there does not match');
check(clpPure.findMatches(hay, 'CLOCK') === true, 'case is ignored');
check(clpPure.findMatches(hay, '   clock   ') === true, 'and so is padding around the words');
check(clpPure.findMatches('', 'clock') === false, 'an empty row matches nothing');

// --- the tally ------------------------------------------------------------------------------

check(clpPure.tallyText(60, 60) === '', 'nothing narrowing says nothing at all');
check(clpPure.tallyText(12, 60).indexOf('12 of 60') >= 0, 'a narrowed table says how many of how many');
check(clpPure.tallyText(0, 60).indexOf('Nothing matches') >= 0,
	'and an empty one says so rather than showing a bare zero');

// --- the contract between the page and the script -----------------------------------------------

[
	['clp', 'the page div the script hangs off'],
	['clp-body', 'the table body it moves rows within'],
	['clp-find', 'the Find box'],
	['clp-tally', 'the tally line'],
	['clp-said', 'the line a summon reports to'],
	['clp-left', 'the summons-left line a summon rewrites']
].forEach(function (pair) {
	check(page.indexOf("'" + pair[0] + "'") >= 0, 'the page writes #' + pair[0] + ', ' + pair[1]);
	check(js.indexOf("'" + pair[0] + "'") >= 0, 'and the script asks for it');
});

[
	['data-item', 'the item id the summon sends'],
	['data-plain', 'the exact name, for the question and for the endpoint to check'],
	['data-name', 'the lower-cased name the Item column sorts by'],
	['data-kind', 'the type word the Type column sorts by'],
	['data-held', 'the count the Have column sorts by'],
	['data-worth', 'the price the Worth column sorts by'],
	['data-f', 'the facets the ticks match against'],
	['data-s', 'the text the Find box matches against']
].forEach(function (pair) {
	check(page.indexOf(pair[0]) >= 0, 'a row carries ' + pair[0] + ', ' + pair[1]);
	check(js.indexOf(pair[0]) >= 0, 'and the script reads it');
});

check(page.indexOf('clp-held') >= 0 && js.indexOf("td.clp-held") >= 0,
	'the Have cell is found by class, not by counting columns');

// The endpoint is named in one place, and the password goes with every request to it.
check(js.indexOf('/clp_do.ash?pwd=') >= 0, 'the summon carries the password');
check(js.indexOf('/sms_prefs.ash?pwd=') >= 0, 'and so does remembering a tick');
check(prefs.indexOf('clpticks') >= 0 && prefs.indexOf('clpsort') >= 0,
	'sms_prefs.ash takes this page\u2019s two settings as named fields');
check(prefs.indexOf('f["name"]') < 0,
	'and still never takes a preference name from the request');

// The one thing that must stay true of the summon: the pictures are never sent.
const doAsh = read('clp_do.ash');
check(doAsh.indexOf('create(1, it)') >= 0, 'the summon is create(), so KoLmafia posts the pictures');
check(code('clp_do.ash').indexOf('clip1') < 0 && code('clp.js').indexOf('clip1') < 0,
	'and nothing here posts a clip number itself');
check(doAsh.indexOf('craft_type(it) != "Summon Clip Art"') >= 0,
	'the endpoint refuses an item KoLmafia does not summon with clip art');

// THE NAME CHECK COMPARES DECODED ON BOTH SIDES. The row carries the name a reader can see
// and KoLmafia answers in its own spelling, and whether those two agree character for
// character depends on whether the item happens to be one of the 371 KoLmafia keeps encoded.
// Written against one spelling, this guard would start refusing good requests the day a clip
// art item with an accent in it arrives -- and refusing them is how a reader finds out.
check(/smsPlain\(want\) != smsPlain\(it\.to_string\(\)\)/.test(code('clp_do.ash')),
	'the endpoint compares the name decoded on both sides');
check(code('relay_Summon_Clip_Art.ash').indexOf('smsPlain(row.it.to_string())') >= 0,
	'and the Find box is built from the decoded name, which is what a reader types');

check(js.indexOf("a.className = 'sms-desc'") < 0 && page.indexOf("class='sms-desc'") >= 0,
	"the icon's description anchor is written by the page, since the page writes every row");
check(js.indexOf('smsDescribe.wire(root)') >= 0, 'and the script wires the description box over it');

// THE NAME IS A WIKI LINK, and the icon beside it is the description: two links on a row
// answering two different questions. Pinned together, because losing one and keeping the other
// is the failure that looks fine -- every row still has a blue link in it.
// THE SHARED RUN STYLE. A modifier run is 12px and unbold wherever one is drawn; left to
// inherit, this one came out 16px bold -- .sms-name is bold and the run sits in that same cell
// -- so every row's modifiers were drawn at exactly the size and weight of its own name.
check(/<div class='sms-mods clp-does'/.test(page),
	"the row's modifiers ride the shared .sms-mods run");
check(/<div class='sms-mods clp-does clp-silent'/.test(page),
	'and so does the note on the rows KoLmafia has nothing for');

check(/<td class='sms-name'><a class='sms-wiki'/.test(page),
	'the name cell opens with the wiki anchor');
check(page.indexOf('smsWikiSearch(name)') >= 0,
	'and takes its href from the shared helper, which decodes the entities KoLmafia stores');
check(!/wiki\.kingdomofloathing/.test(code('relay_Summon_Clip_Art.ash')),
	'rather than spelling a wiki URL out here, where the plain-ampersand rule would be re-learnt');
check(/class='sms-wiki' target='_blank'[\s\S]{0,40}referrerpolicy='no-referrer'/.test(page),
	'the wiki link opens in its own tab and sends no referrer, as the other pages do');

if (failed === 0) {
	console.log('clp: all checks passed');
} else {
	console.error('clp: ' + failed + ' FAILED');
	process.exit(1);
}
