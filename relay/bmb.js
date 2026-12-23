/* bmb.js -- Burgle my Beagle: the take- ticks, the four numbers, sorting, and the panel.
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
 * the moment a test calls one of them, which is how it read before tests/bmb.test.js existed. */
var bmbPure = (function (smsPure) {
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
		savedText: savedText
	};
}(typeof smsPure !== 'undefined' ? smsPure
	: (typeof require === 'function' ? require('./sms.js') : null)));

if (typeof module !== 'undefined' && module.exports) module.exports = bmbPure;

if (typeof document !== 'undefined' && document.getElementById('bmb-body')) (function () {
	'use strict';

	var body = document.getElementById('bmb-body');
	var rows = Array.prototype.slice.call(body.querySelectorAll('.sms-row'));
	var find = document.getElementById('bmb-find');
	var found = document.querySelector('.sms-found');
	var empty = document.getElementById('bmb-empty');
	var modal = document.getElementById('bmb-modal');
	var modalBody = document.getElementById('bmb-modal-body');
	var itemIn = document.getElementById('bmb-item');
	var heistsIn = document.getElementById('bmb-heists');
	var mafiaIn = document.getElementById('bmb-mafia-prices');

	/* The four boxes, by the field each one is remembered in. */
	var BOXES = {
		head: 'bmb-header', takes: 'bmb-takes', filters: 'bmb-filters', drops: 'bmb-drops'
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
			var tag = document.getElementById('bmb-mons');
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

	/* The take- ticks as a set, for bmbPure.allowed. */
	function ticked() {
		var on = {};
		Array.prototype.forEach.call(document.querySelectorAll('.bmb-take'), function (box) {
			if (box.checked) on['hr-' + box.getAttribute('data-field')] = true;
		});
		/* The tick's field and the row's token are spelt the same but for the prefix, which is
		 * what tests/bmb.test.js pins: the page writes hr-fixed on a row and data-field="fixed"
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
			var chance = bmbPure.heistChance(d.flag, d.rate, opt.item);
			var each = d.each > 0 ? d.each : 1;
			var price = smsPure.priceAt(d, opt.source);
			var saved = chance === null ? null : bmbPure.turnsSaved(chance, each);

			tr._rate = chance === null ? -1 : chance * 100;
			tr._each = price;
			tr._worth = price * opt.heists;
			tr._score = bmbPure.worthStealing(price, chance, each);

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
					+ esc(bmbPure.savedText(saved)) + ' fights saved">'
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
			var ok = bmbPure.allowed(tr._h, on);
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
		var url = '/bmb_prefs.ash?pwd=' + encodeURIComponent(bmbPwd)
			+ '&ticks=' + encodeURIComponent(tickedNow())
			+ '&item=' + encodeURIComponent(String(opt.item))
			+ '&heists=' + encodeURIComponent(String(opt.heists))
			+ '&source=' + encodeURIComponent(opt.source);
		Array.prototype.forEach.call(document.querySelectorAll('.bmb-take'), function (box) {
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

	function factLine(out, label, value) {
		out.push('<div class="sms-fline"><strong>' + esc(label) + ':</strong> ' + value
			+ '</div>');
	}

	/* The monster's whole menu, including the half a cat cannot take.
	 *
	 * The greyed-out rows are the point of showing all of them: "why is this item not on the
	 * page" is a question a reader will have, and a drop that is simply absent answers it with
	 * silence. Each one says which rule took it away, in the same words as the tick that would
	 * bring it back. */
	function dropRows(mon, opt, chosen) {
		var out = [];
		out.push('<table class="sms-drops"><thead><tr><th></th><th>Item</th>'
			+ '<th class="sms-num">Rate</th><th class="sms-num">Meat each</th>'
			+ '<th class="sms-num">Fights saved</th><th>A cat can take it</th>'
			+ '</tr></thead><tbody>');
		mon.d.forEach(function (d) {
			var chance = bmbPure.heistChance(d.fg, d.r, opt.item);
			var price = opt.source === 'mafia' ? (d.pm === undefined ? d.p : d.pm) : d.p;
			var saved = chance === null ? null : bmbPure.turnsSaved(chance, d.ea || 1);
			var why;
			if (!d.take) {
				why = '<span class="sms-none">no &mdash; '
					+ (d.fg === 'a' ? 'an accordion steal' : 'a boss drops it') + '</span>';
			} else if (d.h === '') {
				why = '<span class="sms-yes">yes</span>';
			} else {
				why = '<span class="sms-part">only if you say so</span>';
			}
			out.push('<tr' + (d.n === chosen ? ' class="bmb-chosen"' : '') + '>'
				+ '<td class="sms-pic"><img src="/images/itemimages/' + esc(d.img)
				+ '" alt="" loading="lazy" class="sms-img"></td>'
				+ '<td>' + esc(d.n)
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
				+ '<td class="sms-num">' + (saved === null
					? '<span class="sms-none">&mdash;</span>'
					: esc(bmbPure.savedText(saved))) + '</td>'
				+ '<td>' + why + '</td></tr>');
		});
		out.push('</tbody></table>');
		return out.join('');
	}

	function openPanel(tr) {
		var mon = monFor(tr);
		if (!mon) return;
		var opt = options();
		var chosen = tr.cells[COLUMN.item].textContent.replace(/\s*\?$/, '').trim();
		var out = [];
		/* The sibling page's own two elements, in its own shape: an img carrying
		 * sms-manuel-pic beside a sms-manuel-text, directly inside the flex row. Wrapping
		 * them in a sms-manuel-grid, which is what this did, put the picture under a rule
		 * meant for the little 30x30 stat badges in that grid -- so the monster arrived at
		 * badge size, a third of the 100x100 the game draws it at. */
		out.push('<div class="sms-manuel">');
		out.push('<img class="sms-manuel-pic" src="/images/adventureimages/'
			+ esc(mon.img) + '" alt="">');
		out.push('<div class="sms-manuel-text">');
		out.push('<div class="sms-fline"><strong><a class="sms-wiki" target="_blank"'
			+ ' rel="noreferrer" href="' + esc(mon.wiki) + '">' + esc(mon.n)
			+ '</a></strong></div>');
		factLine(out, 'Phylum', esc(mon.ph) + (mon.el === 'none' ? '' : ', ' + esc(mon.el)));
		factLine(out, 'Attack, Defence, HP',
			esc(String(mon.atk)) + ' / ' + esc(String(mon.def)) + ' / ' + esc(String(mon.hp)));
		factLine(out, 'Meat', mon.mh > 0
			? esc(smsPure.meatText(mon.ml)) + '&ndash;' + esc(smsPure.meatText(mon.mh))
			: '<span class="sms-none">none</span>');
		/* The three summon routes, as one line rather than three columns: on this page they are
		 * context for a row you have already chosen, not the question being asked. */
		var ways = [];
		if (mon.fax) ways.push('fax');
		if (mon.wish) ways.push('wish');
		if (mon.samples === 0) ways.push('DNA extract');
		else if (mon.samples > 0) ways.push(mon.samples + ' samples short of a DNA extract');
		factLine(out, 'Summon with', ways.length
			? esc(ways.join(', '))
			: '<span class="sms-none">nothing &mdash; meet it where it lives</span>');
		factLine(out, 'Where it lives', mon.z.length
			? esc(mon.z.join(', '))
			: '<span class="sms-none">nowhere</span>');
		if (mon.ur) {
			factLine(out, 'Ultra-rare',
				'<span class="sms-part">yes &mdash; whether a heist can touch one is this'
				+ ' page\u2019s least certain claim</span>');
		}
		if (mon.fact !== '') factLine(out, 'Book of Facts', esc(mon.fact));
		out.push('</div></div>');
		out.push(dropRows(mon, opt, chosen));
		modalBody.innerHTML = out.join('');
		modal.hidden = false;
	}

	function closePanel() {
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
	document.getElementById('bmb-close').addEventListener('click', closePanel);
	document.getElementById('bmb-modal-back').addEventListener('click', closePanel);
	document.addEventListener('keydown', function (e) {
		if (e.key === 'Escape' && !modal.hidden) closePanel();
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
		if (e.target.classList.contains('sms-f') || e.target.classList.contains('bmb-take')) {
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

	document.getElementById('bmb-clear').addEventListener('click', function () {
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
