/* mt.js -- Meowster Thief: the take- ticks, the four numbers, sorting, and the panel.
 *
 * Loaded after sms.js, which carries smsPure: both pages read a packed drop, price it and write
 * a number of Meat through exactly the same code, so they cannot come to different views of the
 * same drop. sms.js's own page script stands down when it cannot find the sibling page's table.
 *
 * What is HERE rather than there is everything a heist changes: a chance that +item does not
 * always move, a ranking that wants rare and expensive at once, and a tick rule that is the
 * opposite of the filter rule.
 *
 * The rule worth stating is the sibling's: with 4,659 rows, anything that touches every row on
 * every keystroke has to be cheap. Filtering is two substring tests and a short loop per row; it
 * is not a re-render, and no row is ever rebuilt.
 */
/* smsPure comes in as an argument rather than being read off the page, so that node can require
 * this file on its own: in a browser sms.js has already run and left the global behind, and under
 * node nothing is global and the module has to be asked for by name. Written as one expression
 * because the alternative -- reading a global from inside the functions -- is a ReferenceError
 * the moment a test calls one of them, which is how it read before tests/mt.test.js existed. */
var mtPure = (function (smsPure) {
	'use strict';

	/* The take- ticks, and they are ANDed.
	 *
	 * This is the opposite of the filter rule next door (smsPure.matches: any tick within a
	 * group, all across groups), and the difference is what the ticks MEAN. A filter tick says
	 * "show only these", so two ticks in one group widen the answer. A take- tick says "a cat
	 * can take these too", so a row that leans on two doubts needs both of them ticked before
	 * the page is willing to claim it -- a quest item that is also pickpocket-only is a guess
	 * twice over, and showing it because one of the two was ticked would be the page claiming
	 * more than the reader asked it to.
	 *
	 * A row with no doubts is always shown; `ticked` is a plain object of token -> true. */
	function allowed(doubts, ticked) {
		if (!doubts) return true;
		var list = doubts.split(' ');
		for (var i = 0; i < list.length; i += 1) {
			if (list[i] !== '' && !ticked[list[i]]) return false;
		}
		return true;
	}

	/* The chance of one drop landing on one kill, which is NOT smsPure.dropChance.
	 *
	 * Two flags part company with the sibling page, and both for the same reason: that page is
	 * asking what a batch of kills hands you, and this one is asking how long you would be
	 * farming if you did not steal it.
	 *
	 *   p  pickpocket-only. smsPure.dropChance answers null, correctly: you never get one by
	 *      killing the thing, so it is no part of what a batch of kills is worth. But you do
	 *      get one by POCKETING it, which is a per-fight chance like any other, and a heist is
	 *      saving you exactly those fights. So it counts here, at its own rate -- and +item is
	 *      left out of it, because +pickpocket and not +item is what moves it, and this page
	 *      has no +pickpocket to offer.
	 *   f  fixed rate. The same answer as the sibling, for the same reason: mafia prints
	 *      "(no modifiers)" beside these and scaling them by +item would overstate the richest
	 *      rows on the page by whatever +item happens to be set to.
	 *
	 * null means nobody has measured it. A rate of 0 in KoLmafia's data is not a rate of
	 * nothing, which is why it cannot be folded in as zero and quietly counted as worthless. */
	function heistChance(flag, rate, itemPct) {
		if (!(rate > 0)) return null;
		if (flag === 'f' || flag === 'p') return Math.min(rate, 100) / 100;
		return Math.min(rate * Math.max(0, 100 + itemPct) / 100, 100) / 100;
	}

	/* How many fights one heist saves you: the fights it would take to get one of the item the
	 * hard way.
	 *
	 * `each` is how many of it one dropping kill gives -- 3 for Krakrox the Barbarian's time
	 * residue, the midpoint for a range written 8-12 -- so the items you expect per fight are
	 * chance * each and the fights per item are its reciprocal. It belongs on THIS side of the
	 * comparison and not on the other: a heist takes one named item off a list, and whether a
	 * multidrop hands over several is not something the game has ever said. One is the honest
	 * reading of what you get; several is the honest reading of what you would have got by
	 * fighting. */
	function turnsSaved(chance, each) {
		var per = chance * (each > 0 ? each : 1);
		return per > 0 ? 1 / per : null;
	}

	/* The ranking the page opens on, and the only number here that is not a quantity.
	 *
	 * A heist is a scarce resource -- the first costs 10 wins, the second 20, the sixth 320 --
	 * so the question is never "what is this drop worth" on its own. An expensive thing that
	 * falls every time is not worth a heist, because you can simply fight the monster; a rare
	 * thing worth nothing is not worth one either. What a heist is FOR is the overlap, and
	 * price x fights-saved is the smallest honest way to be high in both at once.
	 *
	 * Its units are Meat x fights, which is not a thing anybody holds, and the column says so
	 * in its own title. Two separate columns were the alternative and they answer half the
	 * question each: sorted by price the top of the page is 100% drops you could just farm, and
	 * sorted by fights-saved every 0.1% drop in the game ties with every other.
	 *
	 * 0 for a drop nobody has measured and for one worth no Meat, so both sort to the bottom
	 * rather than above everything on an undefined comparison. */
	function worthStealing(price, chance, each) {
		if (chance === null || !(price > 0)) return 0;
		var saved = turnsSaved(chance, each);
		return saved === null ? 0 : price * saved;
	}

	/* Whether last week's sales cover what a heist leaves you holding.
	 *
	 * The denominator is the whole point, and it is the one thing this does not share with the
	 * sibling page. There the question is "will the N kills' worth sell", so the comparison is
	 * the likely count over those kills. Here you walk away with exactly one of the item per
	 * heist you spend, so it is the heists figure in the toolbar: three sold in a week is
	 * plenty for the one heist you have banked and nothing at all for the twelve you were
	 * saving up. Getting that wrong would mark the wrong half of the page green, which is a
	 * mistake nobody can see by looking -- hence a named function with its own test.
	 *
	 * Four answers, not a boolean: "untold" is Irrat having no row for the item at all, which
	 * is nobody COUNTING rather than nobody buying, and "" is having no heists to spend, where
	 * there is nothing to sell and so nothing to judge the figure against. */
	function sellsEnough(sold, heists) {
		if (!(heists > 0)) return '';
		if (sold === null || sold === undefined) return 'untold';
		return smsPure.dropLiquid(sold, heists) ? 'yes' : 'no';
	}

	/* A count of fights, written the way the reader will say it. Below ten, one decimal, since
	 * "3 fights" and "3.5 fights" are different plans; above it, whole numbers with separators,
	 * because nobody cares about the half fight in 1,000. */
	function savedText(saved) {
		if (saved === null) return '';
		if (saved < 10) return String(Number(saved.toFixed(1)));
		return smsPure.meatText(saved);
	}

	return {
		allowed: allowed,
		heistChance: heistChance,
		turnsSaved: turnsSaved,
		worthStealing: worthStealing,
		sellsEnough: sellsEnough,
		savedText: savedText
	};
}(typeof smsPure !== 'undefined' ? smsPure
	: (typeof require === 'function' ? require('./sms.js') : null)));

if (typeof module !== 'undefined' && module.exports) module.exports = mtPure;

if (typeof document !== 'undefined' && document.getElementById('mt-body')) (function () {
	'use strict';

	var body = document.getElementById('mt-body');
	var rows = Array.prototype.slice.call(body.querySelectorAll('.sms-row'));
	var find = document.getElementById('mt-find');
	var found = document.querySelector('.sms-found');
	var empty = document.getElementById('mt-empty');
	var modal = document.getElementById('mt-modal');
	var modalBody = document.getElementById('mt-modal-body');
	var itemIn = document.getElementById('mt-item');
	var heistsIn = document.getElementById('mt-heists');
	var mafiaIn = document.getElementById('mt-mafia-prices');

	/* The four boxes, by the field each one is remembered in. */
	var BOXES = {
		head: 'mt-header', takes: 'mt-takes', filters: 'mt-filters', drops: 'mt-drops'
	};

	var esc = smsPure.esc;

	/* Which cell is which. Up here rather than beside the sorting, because the four numbers are
	 * written into their cells as well as sorted on. */
	var COLUMN = {
		item: 1, name: 2, zone: 3, rate: 4, each: 5, worth: 6, score: 7
	};

	/* The monsters, parsed once and only when a row is opened. One block for the whole
	 * catalogue rather than a copy per row: there are 4,659 rows across 1,674 monsters, and a
	 * monster's picture, numbers, zones and whole drop list written into every row of its own
	 * is the same monster spelt out three times over. */
	var mons = null;
	function monFor(tr) {
		if (mons === null) {
			var tag = document.getElementById('mt-mons');
			try {
				mons = JSON.parse(tag.textContent);
			} catch (err) {
				mons = [];
			}
		}
		return mons[Number(tr.getAttribute('data-m'))] || null;
	}

	/* Read once per row and kept on it. The numbers are seeded rather than left undefined: an
	 * undefined compares false against every number in both directions, so a row carrying one
	 * would tie with everything, and a comparator that reports a tie between two rows it has
	 * already ordered differently makes the whole sort arbitrary rather than those rows merely
	 * misplaced. The sibling page learnt that on 127 rows with no drops. */
	rows.forEach(function (tr) {
		tr._f = ' ' + (tr.getAttribute('data-f') || '') + ' ';
		tr._s = tr.getAttribute('data-s') || '';
		tr._h = tr.getAttribute('data-h') || '';
		/* One drop, packed exactly as the sibling packs a whole row's worth, so unpack is the
		 * same function reading the same format. */
		tr._d = smsPure.unpack(tr.getAttribute('data-d') || '')[0] || null;
		tr._rate = 0;
		tr._each = 0;
		tr._worth = 0;
		tr._score = 0;
	});

	/* --- what the reader set --------------------------------------------------------------- */

	function options() {
		var item = Number(itemIn.value);
		var heists = Number(heistsIn.value);
		return {
			item: isFinite(item) ? item : 0,
			heists: isFinite(heists) && heists > 0 ? Math.floor(heists) : 0,
			source: mafiaIn.checked ? 'mafia' : 'irrat'
		};
	}

	/* The take- ticks as a set, for mtPure.allowed. */
	function ticked() {
		var on = {};
		Array.prototype.forEach.call(document.querySelectorAll('.mt-take'), function (box) {
			if (box.checked) on['hr-' + box.getAttribute('data-field')] = true;
		});
		/* The tick's field and the row's token are spelt the same but for the prefix, which is
		 * what tests/mt.test.js pins: the page writes hr-fixed on a row and data-field="fixed"
		 * on the tick, and a drifting pair would hide every row of a category in silence. */
		return on;
	}

	/* --- the four numbers ------------------------------------------------------------------- */

	/* Worked out in the browser rather than drawn by the server, because all four move with the
	 * toolbar and the server has no idea what the reader will type. The prices and rates behind
	 * them came with the page, so changing +item or heists costs no request. */
	function value() {
		var opt = options();
		for (var i = 0; i < rows.length; i += 1) {
			var tr = rows[i];
			var d = tr._d;
			if (!d) continue;
			var chance = mtPure.heistChance(d.flag, d.rate, opt.item);
			var each = d.each > 0 ? d.each : 1;
			var price = smsPure.priceAt(d, opt.source);
			var saved = chance === null ? null : mtPure.turnsSaved(chance, each);

			tr._rate = chance === null ? -1 : chance * 100;
			tr._each = price;
			tr._worth = price * opt.heists;
			tr._score = mtPure.worthStealing(price, chance, each);

			/* A rate nobody has measured reads as an em dash, never as 0: 0% says "this never
			 * falls", and the truth is that nobody has counted. */
			tr.cells[COLUMN.rate].innerHTML = chance === null
				? '<span class="sms-none" title="KoLmafia has no measured rate for this.">'
					+ '&mdash;</span>'
				: esc(smsPure.rateText(chance * 100)) + '%';
			tr.cells[COLUMN.each].innerHTML = price > 0
				? esc(smsPure.meatText(price))
				: '<span class="sms-none">&mdash;</span>';
			tr.cells[COLUMN.worth].innerHTML = tr._worth > 0
				? esc(smsPure.meatText(tr._worth))
				: '<span class="sms-none">&mdash;</span>';
			/* The score carries the fights it saves you in its own title, because the number
			 * itself is a ranking and the fights are the fact behind it. */
			if (tr._score > 0) {
				tr.cells[COLUMN.score].innerHTML = '<span title="'
					+ esc(smsPure.meatText(price)) + ' Meat, and '
					+ esc(mtPure.savedText(saved)) + ' fights saved">'
					+ esc(smsPure.meatText(tr._score)) + '</span>';
			} else {
				tr.cells[COLUMN.score].innerHTML = '<span class="sms-none">&mdash;</span>';
			}
		}
	}

	/* --- filtering -------------------------------------------------------------------------- */

	function wanted() {
		var groups = {};
		var n = 0;
		Array.prototype.forEach.call(document.querySelectorAll('.sms-f'), function (box) {
			if (!box.checked) return;
			var g = smsPure.groupOf(box.value);
			if (!groups[g]) groups[g] = [];
			groups[g].push(box.value);
			n += 1;
		});
		return { groups: groups, n: n };
	}

	function apply() {
		var want = wanted();
		var on = ticked();
		var needle = find.value.trim().toLowerCase();
		var shown = 0;
		var hiddenByTick = 0;

		for (var i = 0; i < rows.length; i += 1) {
			var tr = rows[i];
			/* The take- ticks first, and counted separately: they decide whether the page is
			 * willing to CLAIM the row at all, where the filters only decide whether this
			 * reader wants to look at it. An empty table means something different depending
			 * on which of the two emptied it, and the line below says which. */
			var ok = mtPure.allowed(tr._h, on);
			if (!ok) hiddenByTick += 1;
			if (ok) ok = want.n === 0 || smsPure.matches(tr._f, want.groups);
			if (ok && needle !== '') ok = tr._s.indexOf(needle) >= 0;
			/* The hidden property, not a class: one assignment the browser can skip entirely
			 * when the value has not changed, which is most rows on most keystrokes. */
			tr.hidden = !ok;
			if (ok) shown += 1;
		}

		if (want.n > 0 || needle !== '' || hiddenByTick > 0) {
			found.textContent = shown + ' shown.';
			found.hidden = false;
		} else {
			found.hidden = true;
		}
		empty.hidden = shown > 0;
		if (shown === 0) {
			empty.textContent = hiddenByTick > 0
				? 'Nothing matches that. ' + hiddenByTick + ' row'
					+ (hiddenByTick === 1 ? ' is' : 's are')
					+ ' hidden by What A Cat Can Take \u2014 those are the rules this page is '
					+ 'unsure of, not a filter on what you are looking for.'
				: 'Nothing matches that.';
		}
		stripe();
	}

	/* nth-child cannot see hidden rows, so the stripes would come out in pairs and gaps as soon
	 * as anything is filtered. Painted by hand over the rows actually showing. */
	function stripe() {
		var n = 0;
		for (var i = 0; i < rows.length; i += 1) {
			if (rows[i].hidden) continue;
			rows[i].classList.toggle('sms-odd', n % 2 === 1);
			n += 1;
		}
	}

	/* --- remembering ------------------------------------------------------------------------ */

	/* In KoLmafia's own preferences, one per control, which is where the sibling page's settings
	 * live too: a preference follows the CHARACTER rather than the browser, so the page opens
	 * the way it was left in a second window and in KoLmafia's own, and a person can read and
	 * change it in KoLmafia itself.
	 *
	 * NOTHING IS READ HERE. Every remembered value is already in the HTML -- the ticks ticked,
	 * the numbers in their fields, each box open or shut -- written in by the page as it drew,
	 * which is what keeps the reader from watching the page change its mind a moment after it
	 * appears.
	 *
	 * Coalesced, because a save is a request and a reader ticking five places in a row is five
	 * changes with one answer. */
	var saving = null;
	function saveSoon() {
		if (saving) clearTimeout(saving);
		saving = setTimeout(saveNow, 400);
	}

	function tickedNow() {
		var on = [];
		Array.prototype.forEach.call(document.querySelectorAll('.sms-f'), function (box) {
			if (box.checked) on.push(box.value);
		});
		return on.join(' ');
	}

	function saveNow() {
		var opt = options();
		var url = '/mt_prefs.ash?pwd=' + encodeURIComponent(mtPwd)
			+ '&ticks=' + encodeURIComponent(tickedNow())
			+ '&item=' + encodeURIComponent(String(opt.item))
			+ '&heists=' + encodeURIComponent(String(opt.heists))
			+ '&source=' + encodeURIComponent(opt.source);
		Array.prototype.forEach.call(document.querySelectorAll('.mt-take'), function (box) {
			url += '&' + encodeURIComponent(box.getAttribute('data-field'))
				+ '=' + (box.checked ? '1' : '0');
		});
		Object.keys(BOXES).forEach(function (field) {
			var box = document.getElementById(BOXES[field]);
			if (box) url += '&' + field + '=' + (box.open ? '1' : '0');
		});
		/* A save that does not happen costs the memory and nothing else. There is nothing worth
		 * telling a reader about a settings file, and nothing to retry that their next change
		 * will not retry anyway. */
		try {
			fetch(url, { credentials: 'same-origin' }).catch(function () {});
		} catch (err) {
			/* No fetch, no memory. */
		}
	}

	/* --- sorting ----------------------------------------------------------------------------- */

	/* Sorted by moving the existing rows, never by rebuilding them: a row holds its unpacked
	 * drop and its four numbers, and a rebuild would throw both away. */
	var sortKey = '';
	var sortDown = false;

	function cellText(tr, n) {
		var td = tr.cells[n];
		return td ? td.textContent.trim().toLowerCase() : '';
	}

	function valueOf(tr, key) {
		/* Off the row, not off the cell: the cell says "1,000,000" and the number behind it is
		 * already to hand. */
		if (key === 'rate') return tr._rate;
		if (key === 'each') return tr._each;
		if (key === 'worth') return tr._worth;
		if (key === 'score') return tr._score;
		return cellText(tr, COLUMN[key] || COLUMN.item);
	}

	/* Reorder on the key and direction already chosen. Split from sortBy because the toolbar
	 * re-sorts without choosing anything: +item changes every rate on the page, so a column
	 * sorted on the old numbers is a column in the wrong order -- and calling sortBy for that
	 * would flip the direction under the reader. */
	function sortRows() {
		var key = sortKey;
		if (key === '') return;
		var sorted = rows.slice().sort(function (a, b) {
			var x = valueOf(a, key);
			var y = valueOf(b, key);
			if (x < y) return sortDown ? 1 : -1;
			if (x > y) return sortDown ? -1 : 1;
			/* The item's name breaks every tie, so two runs of the same sort give the same
			 * order -- and the 0.1% drops, which all tie on Rate, come out alphabetically
			 * rather than arbitrarily. */
			return cellText(a, COLUMN.item) < cellText(b, COLUMN.item) ? -1 : 1;
		});
		var frag = document.createDocumentFragment();
		sorted.forEach(function (tr) { frag.appendChild(tr); });
		body.appendChild(frag);
		rows = sorted;
		Array.prototype.forEach.call(document.querySelectorAll('.sms-th'), function (th) {
			var arrow = th.querySelector('.sms-arrow');
			var mine = th.getAttribute('data-sort') === key;
			if (arrow) arrow.textContent = mine ? (sortDown ? '▼' : '▲') : '';
			th.setAttribute('aria-sort', mine ? (sortDown ? 'descending' : 'ascending') : 'none');
		});
		stripe();
	}

	function sortBy(key) {
		if (sortKey === key) {
			sortDown = !sortDown;
		} else {
			sortKey = key;
			/* The three money columns open richest first. Rate opens COMMONEST first, so that
			 * one more click gives the rarest -- which is the question this page was asked for
			 * in the first place, and a reader who wants it should get there by clicking the
			 * column rather than by knowing to click it twice. */
			sortDown = key === 'each' || key === 'worth' || key === 'score';
		}
		sortRows();
	}

	/* --- the panel ----------------------------------------------------------------------------- */

	/* How many of the item moved last week, and what the last one went for -- the two columns
	 * next door has, measured against what a HEIST leaves you holding rather than what a
	 * farming session would.
	 *
	 * That is the whole difference, and it is the reason this is not a lift of the sibling's
	 * cells. There the comparison is the likely count over N kills; here you walk away with
	 * exactly one of the item per heist you spend, so the number that decides whether the price
	 * is real is the heists figure in the toolbar. Three sold in a week is plenty for the one
	 * heist you have banked and nothing at all for the twelve you were saving up.
	 *
	 * Zero sold is the POINT of the column rather than a gap in it, so it reads as a plain 0:
	 * those are exactly the prices worth distrusting. A dash means something else entirely --
	 * Irrat's file has no row for the item, so nobody counted rather than nobody bought. */
	function soldCells(d, opt) {
		var counted = typeof d.sv === 'number';
		/* The verdict, and the heists it is measured against, are mtPure's -- see
		 * sellsEnough for why the denominator is the heists and not a count of kills. With no
		 * heists to spend the number still shows, uncoloured, because it is a fact about the
		 * item either way. */
		var verdict = mtPure.sellsEnough(counted ? d.sv : null, opt.heists);
		var mark = verdict === '' ? '' : ' sms-sv-' + verdict;
		var why = verdict === '' ? ''
			: (verdict === 'untold'
				? ' title="Irrat\u2019s file has no row for this item, so nobody counted."'
				: ' title="' + esc(smsPure.countText(d.sv)) + ' sold last week against the '
					+ esc(smsPure.countText(opt.heists))
					+ ' a heist would leave you holding."');
		return '<td class="sms-num sms-aside' + mark + '"' + why + '>'
			+ (counted ? esc(smsPure.countText(d.sv))
				: '<span class="sms-none">&mdash;</span>') + '</td>'
			+ '<td class="sms-num sms-aside">'
			+ (counted && d.sl > 0 ? esc(smsPure.meatText(d.sl))
				: '<span class="sms-none">&mdash;</span>') + '</td>';
	}

	/* KoL's own item description, in KoL's own little window.
	 *
	 * The game opens these with descitem(descid), a function its pages define and this one
	 * does not have, so the window is opened here the same way the game opens it: the same
	 * address, the same name, so a second picture reuses the one window rather than littering
	 * the screen, and the game's own size. Keyed by the descid rather than the item id or the
	 * name -- see the page's own comment where it writes the field.
	 *
	 * The relay server hands desc_item.php straight to KoL, so this is the real description,
	 * enchantments and all, and not a second-hand copy of one. */
	/* THE ITEM'S DESCRIPTION, IN A BOX THIS PAGE DRAWS.
	 *
	 * The game opens these in a bare browser window, 400x200, with its own chrome and its own
	 * place on the screen. That is a worse answer than it looks: it is a second window to find
	 * and close for every item you glance at, it comes up behind the one you are reading on
	 * some setups, and a popup blocker eats it with no sign that anything was asked for. The
	 * reader wanted to know what the thing IS while deciding whether to steal it, which is a
	 * question a box beside the icon answers and a new window interrupts.
	 *
	 * The contents are the game's own, not a retelling: desc_item.php as KoL serves it, with
	 * its enchantments, its picture and its autosell exactly as written -- so nothing here can
	 * fall behind what an item actually does. Only two things come off it. The <script> KoL
	 * puts there resizes the window it expected to be in, and there is no such window. And the
	 * page comes wrapped in a whole document, of which #description is the part that is the
	 * description.
	 *
	 * Answers are kept once fetched. A reader comparing five drops on one monster will open
	 * the same two or three repeatedly, and a description does not change under them. A failed
	 * fetch is NOT kept, so a request that broke once gets another go rather than a permanent
	 * blank. */
	var described = {};
	var descBox = null;
	var descFor = null;

	function descElement() {
		if (descBox) return descBox;
		descBox = document.createElement('div');
		descBox.className = 'mt-desc-box';
		descBox.hidden = true;
		/* On the body rather than inside the panel: the panel scrolls and clips, and a box
		 * anchored to an icon near its bottom edge would be cut in half by the thing it is
		 * explaining. */
		document.body.appendChild(descBox);
		return descBox;
	}

	/* BESIDE THE PANEL, LEVEL WITH THE ICON.
	 *
	 * Not beside the icon, which is the obvious rule and the wrong one here. These icons are
	 * in the first column of a table inside the panel, so a box hung off one covers the very
	 * rows the reader is comparing -- they opened a description to weigh this drop against the
	 * other four, and the box ate the other four. Clearing the panel entirely costs nothing:
	 * the panel is 46em in a window usually far wider, and the room is sitting right there.
	 *
	 * So: outside the panel, on whichever side has room for the whole box, preferring the
	 * right; level with the icon that asked for it, so the eye does not have to search for the
	 * answer. Only when neither side fits -- a narrow window, where the panel is most of it --
	 * does it fall back to the ordinary rule of beside the icon, since a box half off the
	 * screen is worse than one over the table.
	 *
	 * position:fixed, so all of this is in viewport coordinates and no scroll offset comes
	 * into it. For the same reason the box closes on a scroll rather than trying to chase one. */
	function placeDesc(box, icon) {
		var at = icon.getBoundingClientRect();
		var panel = box.ownerDocument.querySelector('.sms-modal-box');
		var w = box.offsetWidth;
		var h = box.offsetHeight;
		var gap = 8;
		var left;
		if (panel) {
			var outside = panel.getBoundingClientRect();
			if (outside.right + gap + w <= window.innerWidth - gap) left = outside.right + gap;
			else if (outside.left - gap - w >= gap) left = outside.left - gap - w;
		}
		if (left === undefined) {
			/* No room on either side -- a window only a little wider than the panel, which at
			 * 1024 is already the case. Then it goes over the panel, pushed as far right as
			 * it will go: the item NAMES are the left column, and they are what a reader is
			 * comparing, so the columns worth covering are the numbers. Beside the icon, the
			 * other obvious fallback, covers the names instead and is the one arrangement
			 * that makes the box useless for the job it was opened for. */
			if (panel) {
				left = panel.getBoundingClientRect().right - gap - w;
			} else {
				left = at.right + gap;
				if (left + w > window.innerWidth - gap) left = at.left - gap - w;
			}
		}
		if (left < gap) left = gap;
		var top = at.top;
		if (top + h > window.innerHeight - gap) top = window.innerHeight - gap - h;
		if (top < gap) top = gap;
		box.style.left = Math.round(left) + 'px';
		box.style.top = Math.round(top) + 'px';
	}

	function hideDesc() {
		if (!descBox || descBox.hidden) return;
		descBox.hidden = true;
		descBox.innerHTML = '';
		descFor = null;
	}

	function fillDesc(icon, descid, html) {
		/* The reader may have moved on while this was in the air -- clicked another icon, or
		 * closed the box. Answering the question they are no longer asking would replace what
		 * they are reading with something they asked for two clicks ago. */
		if (descFor !== descid) return;
		var box = descElement();
		box.innerHTML = html
			|| '<p class="sms-none">KoL would not say what this one is.</p>';
		box.hidden = false;
		placeDesc(box, icon);
	}

	function showDesc(icon, descid) {
		/* The same icon twice is a reader putting the box away. */
		if (descFor === descid && descBox && !descBox.hidden) { hideDesc(); return; }
		descFor = descid;
		var url = '/desc_item.php?whichitem=' + encodeURIComponent(descid);
		if (described[url] !== undefined) { fillDesc(icon, descid, described[url]); return; }

		var request = new XMLHttpRequest();
		request.open('GET', url, true);
		request.onreadystatechange = function () {
			if (request.readyState !== 4) return;
			var html = '';
			if (request.status === 200) {
				var page = document.createElement('div');
				page.innerHTML = request.responseText;
				var found = page.querySelector('#description');
				if (found) {
					var scripts = found.querySelectorAll('script');
					for (var i = 0; i < scripts.length; i++) {
						scripts[i].parentNode.removeChild(scripts[i]);
					}
					html = found.innerHTML;
				}
			}
			if (html) described[url] = html;
			fillDesc(icon, descid, html);
		};
		request.send(null);
	}

	/* The monster's whole menu, including the half a cat cannot take.
	 *
	 * The greyed-out rows are the point of showing all of them: "why is this item not on the
	 * page" is a question a reader will have, and a drop that is simply absent answers it with
	 * silence. Each one says which rule took it away, in the same words as the tick that would
	 * bring it back. */
	function dropRows(mon, opt, chosen) {
		var out = [];
		/* Irrat's file is the only one of the two that counts what moved, so the sales pair
		 * appears on its prices and nowhere else -- an empty pair of columns under KoLmafia's
		 * would be a question rather than an answer. Same rule as the sibling page's panel. */
		var volume = opt.source !== 'mafia';
		out.push('<table class="sms-drops"><thead><tr><th></th><th>Item</th>'
			+ '<th class="sms-num">Rate</th><th class="sms-num">Meat each</th>'
			+ (volume ? '<th class="sms-num">Sold/wk</th>'
				+ '<th class="sms-num">Last sold</th>' : '')
			/* "Can take", not "A cat can take it": in the width this column gets, the long
			 * version wrapped to five lines of one word each and set the height of every row
			 * underneath it. The answers below are one mark wide now, and a heading has to be
			 * no wider than what it heads. */
			+ '<th class="sms-num">Fights saved</th>'
			+ '<th class="mt-take-col" title="Whether a heist can take this one.">Can take</th>'
			+ '</tr></thead><tbody>');
		mon.d.forEach(function (d) {
			var chance = mtPure.heistChance(d.fg, d.r, opt.item);
			var price = opt.source === 'mafia' ? (d.pm === undefined ? d.p : d.pm) : d.p;
			var saved = chance === null ? null : mtPure.turnsSaved(chance, d.ea || 1);
			/* One mark each, with the sentence behind it in a title.
			 *
			 * This column read "only if you say so" and "no -- an accordion steal", which in
			 * the width it gets wrapped to four lines of one word, and every row in the panel
			 * stood as tall as the longest of them. The reasons have not gone anywhere; they
			 * are where the reason for everything else on this page already is.
			 *
			 * The ? is deliberately the SAME mark the row in the table carries, and it says
			 * the same sentence, because the page writes that sentence once -- server-side,
			 * next to the rule it is about -- rather than once here and once there. */
			var why;
			if (!d.take) {
				why = '<span class="sms-none" title="'
					+ (d.fg === 'a'
						? 'An accordion steal, which a heist does not reach.'
						: 'A boss drops it, and the wiki rules those out outright.')
					+ '">no</span>';
			} else if (d.h === '') {
				why = '<span class="sms-yes" title="A heist takes this by a rule the wiki'
					+ ' states outright.">yes</span>';
			} else {
				why = '<span class="mt-why" title="' + esc(d.hw || '') + '">?</span>';
			}
			/* The picture opens KoL's description, the name opens the wiki: the two things a
			 * reader wants to know about an item they are deciding whether to steal, and the
			 * two places that answer them. The picture is the game's own handle for the first
			 * -- clicking an item's icon is how you read it everywhere else in KoL -- so it
			 * does here what it does there. */
			out.push('<tr' + (d.n === chosen ? ' class="mt-chosen"' : '') + '>'
				+ '<td class="sms-pic">'
				+ (d.di
					? '<a href="#" class="mt-desc" data-desc="' + esc(d.di)
						+ '" title="What KoL says about it">'
					: '')
				+ '<img src="/images/itemimages/' + esc(d.img)
				+ '" alt="" loading="lazy" class="sms-img">'
				+ (d.di ? '</a>' : '')
				+ '</td>'
				+ '<td><a class="sms-wiki" target="_blank" rel="noreferrer" href="'
				+ esc(smsPure.wikiHref(d.n)) + '">' + esc(d.n) + '</a>'
				+ (d.w === '' ? '' : ' <span class="sms-drop-words">' + esc(d.w) + '</span>')
				+ (d.es ? ' <span class="sms-plus">&times;' + esc(d.es) + '</span>' : '')
				+ (d.q ? ' <span class="sms-quest">quest</span>' : '')
				+ '</td>'
				+ '<td class="sms-num">' + (chance === null
					? '<span class="sms-none">&mdash;</span>'
					: esc(smsPure.rateText(chance * 100)) + '%') + '</td>'
				+ '<td class="sms-num">' + (price > 0
					? esc(smsPure.meatText(price))
					: '<span class="sms-none">&mdash;</span>') + '</td>'
				+ (volume ? soldCells(d, opt) : '')
				+ '<td class="sms-num">' + (saved === null
					? '<span class="sms-none">&mdash;</span>'
					: esc(mtPure.savedText(saved))) + '</td>'
				+ '<td class="mt-take-col">' + why + '</td></tr>');
		});
		out.push('</tbody></table>');
		return out.join('');
	}

	function openPanel(tr) {
		var mon = monFor(tr);
		if (!mon) return;
		var opt = options();
		/* The row's item, which the panel marks in the monster's menu below. The trailing ? is
		 * the doubt marker, not part of the name. */
		var chosen = tr.cells[COLUMN.item].textContent.replace(/\s*\?$/, '').trim();

		/* The head is smsPure's, the same one Summon my Summoner draws: the picture at the size
		 * the game draws it, the Manuel's own badges, and the facts in the Manuel's own order.
		 * This page's two extra facts go in through `extra` rather than being written after the
		 * head, so they land inside the same column of labels and read as part of it. */
		var ways = [];
		if (mon.fax) ways.push('fax');
		if (mon.wish) ways.push('wish');
		if (mon.samples === 0) ways.push('DNA extract');
		else if (mon.samples > 0) {
			ways.push(mon.samples + ' samples short of a DNA extract');
		}
		var extra = [['Summon with', ways.length
			? esc(ways.join(', '))
			: '<span class="sms-none">nothing \u2014 meet it where it lives</span>']];
		if (mon.ur) {
			extra.push(['Ultra-rare',
				'<span class="sms-part">yes \u2014 whether a heist can touch one is this'
				+ ' page\u2019s least certain claim</span>']);
		}

		var out = [smsPure.manuelHead(mon, extra)];
		out.push('<h3>Drops</h3>');
		out.push(dropRows(mon, opt, chosen));
		/* A monster with no zone means something else here than it does next door, where a
		 * summon is always the other route: on this page the population includes the 206 no
		 * route reaches at all. */
		out.push(smsPure.whereItLives(mon, ways.length
			? 'Nowhere you can walk to \u2014 a summon is the only way to meet it.'
			: 'Nowhere, and no summon reaches it \u2014 there is no way to put this one in'
				+ ' front of you at all.'));
		hideDesc();
		modalBody.innerHTML = out.join('');
		modal.hidden = false;
		document.getElementById('mt-close').focus();
	}

	function closePanel() {
		hideDesc();
		modal.hidden = true;
		modalBody.innerHTML = '';
	}

	/* --- wiring ------------------------------------------------------------------------------- */

	body.addEventListener('click', function (e) {
		/* A click on the monster's wiki link is a click on the link, not on the row. */
		if (e.target && e.target.closest && e.target.closest('a')) return;
		var tr = e.target && e.target.closest ? e.target.closest('.sms-row') : null;
		if (tr) openPanel(tr);
	});
	body.addEventListener('keydown', function (e) {
		if (e.key !== 'Enter' && e.key !== ' ') return;
		var tr = e.target && e.target.closest ? e.target.closest('.sms-row') : null;
		if (!tr) return;
		e.preventDefault();
		openPanel(tr);
	});
	/* Delegated, because the panel's contents are rewritten on every open -- a listener bound
	 * to a picture would be bound to a picture that no longer exists. */
	modalBody.addEventListener('click', function (e) {
		var a = e.target.closest ? e.target.closest('.mt-desc') : null;
		if (!a) return;
		e.preventDefault();
		e.stopPropagation();
		showDesc(a, a.getAttribute('data-desc'));
	});

	/* A description goes away on anything that is not it: a click elsewhere, Escape, a scroll
	 * (it is placed in viewport coordinates and does not chase one), the panel closing under
	 * it, or the panel being rewritten for another monster. The icon that opened it is the one
	 * click outside the box that must NOT close it -- the opening tap is also a click on the
	 * page, and without this the box would shut in the same gesture that asked for it, which
	 * is why the handler above stops the event here. */
	document.addEventListener('click', function (e) {
		if (!descBox || descBox.hidden) return;
		if (descBox.contains(e.target)) return;
		hideDesc();
	}, false);
	window.addEventListener('scroll', hideDesc, true);

	document.getElementById('mt-close').addEventListener('click', closePanel);
	document.getElementById('mt-modal-back').addEventListener('click', closePanel);
	document.addEventListener('keydown', function (e) {
		if (e.key !== 'Escape') return;
		/* One layer at a time. With a description up, Escape is a reader putting that away,
		 * not the panel they opened it from -- closing both would make them click the row
		 * again to get back where they were. */
		if (descBox && !descBox.hidden) { hideDesc(); return; }
		if (!modal.hidden) closePanel();
	});

	Array.prototype.forEach.call(document.querySelectorAll('.sms-th'), function (th) {
		th.addEventListener('click', function () { sortBy(th.getAttribute('data-sort')); });
		th.addEventListener('keydown', function (e) {
			if (e.key === 'Enter' || e.key === ' ') {
				e.preventDefault();
				sortBy(th.getAttribute('data-sort'));
			}
		});
	});

	document.addEventListener('change', function (e) {
		if (!e.target || !e.target.classList) return;
		if (e.target.classList.contains('sms-f') || e.target.classList.contains('mt-take')) {
			apply();
			saveSoon();
		}
	});

	var typing = null;
	find.addEventListener('input', function () {
		/* Coalesced: a fast typist outruns 4,659 substring tests and the field goes sticky. */
		if (typing) clearTimeout(typing);
		typing = setTimeout(apply, 60);
	});

	/* The three toolbar controls all change every number on the page, so each of them re-values
	 * and then re-sorts -- keeping the column and direction the reader chose. */
	function valueAndSort() {
		value();
		sortRows();
	}
	[itemIn, heistsIn].forEach(function (input) {
		input.addEventListener('input', function () {
			valueAndSort();
			saveSoon();
		});
	});
	mafiaIn.addEventListener('change', function () {
		valueAndSort();
		saveSoon();
	});

	Object.keys(BOXES).forEach(function (field) {
		var box = document.getElementById(BOXES[field]);
		if (box) box.addEventListener('toggle', saveSoon);
	});

	document.getElementById('mt-clear').addEventListener('click', function () {
		Array.prototype.forEach.call(document.querySelectorAll('.sms-f'), function (box) {
			box.checked = false;
		});
		find.value = '';
		apply();
		saveSoon();
	});

	value();
	/* The page opens on the ranking it exists to show, rather than in the order the catalogue
	 * happens to be in. */
	sortBy('score');
	/* apply(), not stripe(): the page can arrive with filters already ticked and with take-
	 * ticks already off, and until this runs those are claims the table has not been held to. */
	apply();
}());
