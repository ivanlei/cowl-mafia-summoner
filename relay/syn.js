/* syn.js -- Sweet Synthesis in the browser.
 *
 * relay_Sweet_Synthesis.ash writes everything that does not depend on a choice -- the note, the
 * spleen line, the filter box and its counts -- and hands the facts over in one JSON block. This
 * file draws the two things that do: the fifteen effects with how many pairs you hold for each,
 * and the two tables.
 *
 * WHY THE TABLES ARE DRAWN HERE AND NOT ON THE SERVER. Candy A's list is the candies with at
 * least one partner for the effect you picked, and Candy B's is the partners of the candy you
 * then pick. At load there is no effect and no candy, so there are no rows to write; and picking
 * either re-narrows the other table, which would be a request every time a reader changed their
 * mind. The page's own header says the same thing from the other side.
 *
 * NOTHING IS FETCHED TO DRAW THE PAGE. The only request this file makes is a cast, and the only
 * other one is remembering a tick.
 */

/* The arithmetic, with no page around it.
 *
 * WHY THIS IS SPLIT OUT, the way sms.js splits out smsPure: which effect a pair makes is
 * (idA + idB) % 5 and a tier from the two candy types, and getting it wrong means the page offers
 * pairs that make something else -- a wrong pair costs a spleen and two candies to discover, which
 * is the most expensive kind of mistake this page can make. None of it touches the document, so
 * tests/syn.test.js can exercise it directly instead of asserting on the shape of the source.
 *
 * syn_rows.test.ash checks the same arithmetic from the other end, against KoLmafia's own
 * sweet_synthesis_result(). This half is for the cases a real account may not hold a pair for. */
var synPure = (function () {
	'use strict';

	function tierOf(a, b) {
		if (a.type === 'simple' && b.type === 'simple') return 1;
		if (a.type === 'complex' && b.type === 'complex') return 3;
		return 2;
	}

	function makes(a, b, eff) {
		return tierOf(a, b) === eff.tier && ((a.id + b.id) % 5) === eff.mod;
	}

	/* TWO OF THE SAME CANDY IS A REAL PAIR and needs two pieces. An even id doubled is an even
	 * sum, so several effects are reachable no other way -- and this is the one count check that
	 * is easy to write as `>= 1` twice.
	 *
	 * SAME CANDY BY ID, NOT BY OBJECT. The page always passes entries out of one array, so `a ===
	 * b` answered this correctly there and the test for it passed two separate objects and found
	 * the bug: equal candies that are not the same object read as two candies, and a reader
	 * holding one would be offered a pair needing two. Comparing ids is right for both callers. */
	function enough(a, b) {
		return a.id === b.id ? a.held >= 2 : (a.held >= 1 && b.held >= 1);
	}

	/* The tokens a candy answers to, padded at both ends so a test for " c-item " cannot match the
	 * middle of another token. Hyphens, because the group a tick belongs to is the word before its
	 * first dash -- see smsPure.groupOf. */
	function facetsOf(entry) {
		var words = ['k-' + entry.type];
		Object.keys(entry.cats || {}).forEach(function (key) { words.push('c-' + key); });
		return ' ' + words.join(' ') + ' ';
	}

	/* How many pairs you hold for each effect, keyed by its name. Unordered -- a with b is the
	 * same cast as b with a -- so the number is pairs rather than twice them, and a candy pairs
	 * with itself where you hold two. */
	function pairCounts(usable, effects) {
		var counts = {};
		effects.forEach(function (eff) { counts[eff.name] = 0; });
		for (var i = 0; i < usable.length; i += 1) {
			for (var j = i; j < usable.length; j += 1) {
				var a = usable[i];
				var b = usable[j];
				if (!enough(a, b)) continue;
				var tier = tierOf(a, b);
				var mod = (a.id + b.id) % 5;
				for (var k = 0; k < effects.length; k += 1) {
					if (effects[k].tier === tier && effects[k].mod === mod) {
						counts[effects[k].name] += 1;
						break;
					}
				}
			}
		}
		return counts;
	}

	/* The sort, as the preference holds it and as it comes back out. Round-tripped through a
	 * KoLmafia preference that is checked against a shape, so a token this writes that
	 * smsCleanSort refuses would be stored as nothing and the page would forget its sort with no
	 * error anywhere to explain it. */
	function sortToken(which, descending) {
		if (!which) return '';
		return which + ':' + (descending ? 'desc' : 'asc');
	}

	function readSortToken(token) {
		if (!token) return null;
		var at = token.lastIndexOf(':');
		if (at < 0) return null;
		var which = token.slice(0, at);
		if (which === '') return null;
		return {
			which: which,
			cat: which.indexOf('cat-') === 0 ? which.slice(4) : null,
			descending: token.slice(at + 1) !== 'asc'
		};
	}

	/* Which way a column opens when it is first pressed: a name or a type reads A to Z, a number
	 * reads most-first. */
	function opensDescending(token) {
		return !(token === 'candy' || token === 'type');
	}

	return {
		tierOf: tierOf,
		makes: makes,
		enough: enough,
		pairCounts: pairCounts,
		facetsOf: facetsOf,
		sortToken: sortToken,
		readSortToken: readSortToken,
		opensDescending: opensDescending
	};
}());

if (typeof module !== 'undefined' && module.exports) module.exports = synPure;

/* Guarded the way sms.js guards its own page block: this file is required by tests/syn.test.js for
 * the arithmetic above, and without the typeof test that require would try to build a page in a
 * place that has no document. */
if (typeof document !== 'undefined' && document.getElementById('syn')) (function () {
	'use strict';

	var root = document.getElementById('syn');

	var esc = smsPure.esc;
	var wikiHref = smsPure.wikiHref;

	var spleenLine = document.getElementById('syn-spleen');
	var effectsHolder = document.getElementById('syn-effects');
	var said = document.getElementById('syn-said');
	var findBox = document.getElementById('syn-find');
	var headA = document.getElementById('syn-head-a');
	var headB = document.getElementById('syn-head-b');
	var rowsA = document.getElementById('syn-rows-a');
	var rowsB = document.getElementById('syn-rows-b');

	var pwd = window.synPwd || '';

	var DATA = {state: {}, cats: [], effects: [], candies: []};
	try {
		DATA = JSON.parse(document.getElementById('syn-data').textContent);
	} catch (err) {
		effectsHolder.textContent = 'This page could not read its own data. Reload it, and if that'
			+ ' does not help, check the gCLI.';
		return;
	}

	var picked = null;      /* the effect, once one is chosen */
	var pickedA = null;     /* candy A, once one is chosen */
	var text = '';          /* what is typed in the find box */

	/* Which column the tables sort by, and which property is driving the candy column when one
	 * is. */
	var sortedBy = null;
	var sortCat = null;
	var descending = true;

	/* Set once the page is built. Until then a tick change is the page reading its own remembered
	 * state, and writing that back would be a request on every page view. */
	var ready = false;

	function el(tag, cls, words) {
		var node = document.createElement(tag);
		if (cls) node.className = cls;
		if (words != null) node.appendChild(document.createTextNode(String(words)));
		return node;
	}

	function say(words, kind) {
		said.textContent = words || '';
		said.className = 'syn-said' + (kind ? ' ' + kind : '');
	}

	/* --- the ticks ------------------------------------------------------------------------- */

	/* Read off the boxes rather than kept in a variable beside them. The boxes are the state: the
	 * server wrote them already ticked from the preference, so a second copy here would be a
	 * second answer to "what is on" and the two would need keeping in step. */
	function tickedValues() {
		var on = [];
		Array.prototype.forEach.call(root.querySelectorAll('.sms-f'), function (box) {
			if (box.checked) on.push(box.value);
		});
		return on;
	}

	function isOn(value) {
		var box = root.querySelector('.sms-f[value="' + value + '"]');
		return !!(box && box.checked);
	}

	/* The narrowing ticks, as smsPure.matches wants them: grouped by the word before the first
	 * dash, any one inside a group enough, every group having to hold.
	 *
	 * THE ALLOWANCES ARE LEFT OUT HERE, and that is the one thing this cannot borrow. `a-choc`
	 * and `a-black` WIDEN -- they let an ingredient in rather than narrowing to it -- so handing
	 * them to matches() would read them as "show only chocolates", which is the opposite of what
	 * the heading above them says. They are asked separately, in allowed().
	 */
	function narrowingGroups() {
		var groups = {};
		tickedValues().forEach(function (value) {
			var group = smsPure.groupOf(value);
			if (group === 'a') return;
			if (!groups[group]) groups[group] = [];
			groups[group].push(value);
		});
		return groups;
	}

	/* --- what a pair makes ----------------------------------------------------------------- */

	function allowed(entry) {
		if (entry.choc && !isOn('a-choc')) return false;
		if (entry.black && !isOn('a-black')) return false;
		return true;
	}

	/* Every candy that pairs with this one for that effect. Allowances only: what is drawn is
	 * settled later, by shown(). */
	function partners(a, eff) {
		return DATA.candies.filter(function (b) {
			return allowed(b) && synPure.makes(a, b, eff) && synPure.enough(a, b);
		});
	}

	function candidates(eff) {
		return DATA.candies.filter(function (a) {
			return allowed(a) && partners(a, eff).length > 0;
		});
	}

	/* Counted once per change of allowance rather than per paint: every pair of candies on hand
	 * against fifteen effects is cheap, but not cheap enough to redo on every keystroke in the
	 * find box. An allowance changes which pairs EXIST; a narrowing changes only what is drawn. */
	var pairCounts = {};

	function countPairs() {
		pairCounts = synPure.pairCounts(DATA.candies.filter(allowed), DATA.effects);
	}

	/* --- the columns ----------------------------------------------------------------------- */

	/* `key` is what a row sorts on. Where that is not what the cell shows it is because what the
	 * cell shows does not sort usefully: a name carrying KoLmafia's own italics would file
	 * "ectoplasm <i>au jus</i>" under "<", and a price with its age under it is not a number. */
	var COLUMNS = [
		{label: '', token: '', cls: 'syn-icon', key: null,
		 cell: function (e) { return iconCell(e); }},
		/* THE COLUMN THE PROPERTY SORT LANDS ON, and it is the name's column because the name's
		 * cell is where the enchantments are: the candy, and under it what spending the candy
		 * would cost you. A property sort is therefore sorting by something written in the cell
		 * it is drawn on, which is the only arrangement that does not need a column of numbers
		 * appearing and disappearing as boxes are ticked. */
		{label: 'candy', token: 'candy', cls: 'syn-name',
		 title: 'The candy, and what spending it costs you',
		 key: function (e) {
			if (sortCat) return (e.cats && e.cats[sortCat]) || 0;
			return e.plain.toLowerCase();
		 },
		 cell: function (e) { return nameCell(e); }},
		/* ONLY WHERE IT SAYS ANYTHING. A tier-1 effect is two simple candies and a tier-3 effect
		 * is two complex ones, so on twelve of the fifteen this is the same word on every row of
		 * both tables -- a column of repetition, and one the tables cannot spare now they sit
		 * side by side. Tier 2 is the one that mixes, and there it is the difference between the
		 * two tables. */
		{label: 'type', token: 'type', cls: 'syn-type',
		 title: 'Simple and complex are what decide the tier',
		 key: function (e) { return e.type; },
		 when: function () { return !picked || picked.tier === 2; },
		 cell: function (e) { return el('td', 'syn-type', e.type); }},
		{label: 'held', token: 'held', cls: 'sms-num',
		 title: 'What a cast can actually reach',
		 key: function (e) { return e.held; },
		 cell: function (e) { return el('td', 'sms-num', e.held.toLocaleString()); }},
		{label: 'price', token: 'price', cls: 'sms-num syn-price',
		 title: 'KoLmafia\u2019s recorded mall price. Nothing here searches the mall',
		 key: function (e) { return e.price; },
		 cell: function (e) { return priceCell(e); }},
		{label: '', token: '', cls: 'syn-act', key: null,
		 cell: function (e, side) { return actCell(e, side); }}
	];

	var GIVES = COLUMNS[1];

	/* --- filtering ------------------------------------------------------------------------- */

	/* THE KINDS AND THE PROPERTIES NARROW; EACH GROUP ORs INSIDE ITSELF AND THE TWO AND TOGETHER,
	 * which is smsPure.matches's rule and the one the panel's headings describe. A second
	 * property is a request to see more, since one candy is not both +item and +init. */
	function shown(entry) {
		if (!allowed(entry)) return false;
		if (!smsPure.matches(synPure.facetsOf(entry), narrowingGroups())) return false;
		if (text === '') return true;
		return entry.plain.toLowerCase().indexOf(text) !== -1
			|| (entry.effect || '').toLowerCase().indexOf(text) !== -1
			|| (entry.mods || '').toLowerCase().indexOf(text) !== -1;
	}

	/* --- sorting --------------------------------------------------------------------------- */

	function sortEntries(list) {
		if (!sortedBy || !sortedBy.key) return list.slice();
		var decorated = list.map(function (entry) {
			return {entry: entry, key: sortedBy.key(entry)};
		});
		decorated.sort(function (a, b) {
			if (a.key < b.key) return descending ? 1 : -1;
			if (a.key > b.key) return descending ? -1 : 1;
			/* The name breaks every tie, so two runs of the same sort give the same order. */
			return a.entry.plain < b.entry.plain ? -1 : 1;
		});
		return decorated.map(function (d) { return d.entry; });
	}

	function sortName() {
		if (!sortedBy) return '';
		if (sortedBy === GIVES && sortCat) {
			var found = DATA.cats.filter(function (c) { return c.key === sortCat; })[0];
			return found ? found.label : sortCat;
		}
		return sortedBy.label || '';
	}

	/* What goes in the preference, and what comes back out of it. Hyphens and no dots, because
	 * the preference it lands in is checked against that shape -- see smsCleanSort. */
	function sortToken() {
		if (!sortedBy) return '';
		return synPure.sortToken(
			(sortedBy === GIVES && sortCat) ? 'cat-' + sortCat : sortedBy.token, descending);
	}

	function sortFromToken(token) {
		var read = synPure.readSortToken(token);
		if (!read) return false;
		descending = read.descending;
		if (read.cat) {
			sortCat = read.cat;
			sortedBy = GIVES;
			return true;
		}
		var found = COLUMNS.filter(function (c) { return c.token === read.which && c.key; })[0];
		if (!found) return false;
		sortedBy = found;
		sortCat = null;
		return true;
	}

	function sortBy(column) {
		if (!column.key) return;
		if (column === GIVES && sortCat) {
			/* Pressing the heading asks for the NAME. A property sort lives in the same cell and
			 * under the same heading, but it was asked for by ticking a box -- so a press here is
			 * a request to go back to alphabetical rather than to turn the property round. */
			sortCat = null;
			sortedBy = column;
			descending = false;
		} else if (sortedBy === column) {
			descending = !descending;
		} else {
			sortedBy = column;
			descending = synPure.opensDescending(column.token);
		}
		remember();
		paint();
	}

	/* --- remembering ----------------------------------------------------------------------- */

	/* Both settings in one request, each in its own named field: sms_prefs.ash never takes a
	 * preference NAME from the request, so there is a field per thing it will write. */
	function remember() {
		if (!ready) return;
		var url = '/sms_prefs.ash?pwd=' + encodeURIComponent(pwd)
			+ '&synticks=' + encodeURIComponent(tickedValues().join(' '))
			+ '&synsort=' + encodeURIComponent(sortToken());
		/* A save that does not happen costs the memory and nothing else, so nothing here waits on
		 * it or reports it. */
		fetch(url, {credentials: 'same-origin'}).catch(function () {});
	}

	/* --- drawing: the effects ---------------------------------------------------------------- */

	var TIERS = [
		{tier: 1, label: 'simple + simple'},
		{tier: 2, label: 'simple + complex'},
		{tier: 3, label: 'complex + complex'}
	];

	function drawEffects() {
		effectsHolder.innerHTML = '';
		TIERS.forEach(function (row) {
			var band = el('div', 'syn-tier');
			band.appendChild(el('div', 'syn-tier-label', row.label));
			var list = el('div', 'syn-tier-effects');
			DATA.effects.filter(function (eff) { return eff.tier === row.tier; })
				.forEach(function (eff) { list.appendChild(effectButton(eff)); });
			band.appendChild(list);
			effectsHolder.appendChild(band);
		});
	}

	function effectButton(eff) {
		var pairs = pairCounts[eff.name] || 0;
		var button = el('button', 'syn-eff');
		button.type = 'button';
		if (picked && picked.name === eff.name) button.className += ' syn-eff-on';
		if (!pairs) button.className += ' syn-eff-off';
		button.disabled = !pairs;
		button.title = eff.name;
		button.setAttribute('aria-pressed', picked && picked.name === eff.name ? 'true' : 'false');

		button.appendChild(el('span', 'syn-eff-gives', eff.gives));
		button.appendChild(el('span', 'syn-eff-pairs',
			pairs ? pairs.toLocaleString() + (pairs === 1 ? ' pair' : ' pairs') : 'none'));
		if (eff.turns > 0) {
			button.appendChild(el('span', 'syn-eff-turns', eff.turns + ' turns left'));
		}

		button.addEventListener('click', function () {
			/* A second press on the chosen one puts the page back to having chosen nothing. */
			if (picked && picked.name === eff.name) picked = null;
			else picked = eff;
			pickedA = null;
			paint();
		});
		return button;
	}

	/* --- drawing: a table -------------------------------------------------------------------- */

	/* The head and the body ask the same question, so a column that is not drawn is not headed
	 * either -- and the two cannot drift, because each column carries its own cell builder and
	 * both walk this list. */
	function shownColumns() {
		return COLUMNS.filter(function (column) { return !column.when || column.when(); });
	}

	function headRow() {
		var tr = document.createElement('tr');
		shownColumns().forEach(function (column) {
			var th = el('th', 'sms-th ' + column.cls);
			if (column.label) th.appendChild(document.createTextNode(column.label));
			if (column.title) th.title = column.title;
			var mine = column === sortedBy;
			var arrow = el('span', 'sms-arrow', mine ? (descending ? '\u25bc' : '\u25b2') : '');
			th.appendChild(arrow);
			th.setAttribute('aria-sort', mine ? (descending ? 'descending' : 'ascending') : 'none');
			if (column.key) {
				th.className += ' syn-sortable';
				th.tabIndex = 0;
				th.addEventListener('click', function () { sortBy(column); });
				th.addEventListener('keydown', function (e) {
					if (e.key === 'Enter' || e.key === ' ') {
						e.preventDefault();
						sortBy(column);
					}
				});
			}
			tr.appendChild(th);
		});
		return tr;
	}

	function priceCell(entry) {
		var td = el('td', 'sms-num syn-price');
		if (!entry.price) {
			td.textContent = '\u2014';
			return td;
		}
		td.appendChild(el('span', null, entry.price.toLocaleString()));

		/* UNDER THE NUMBER, WHAT IT IS WORTH TRUSTING. A price is one of two different claims
		 * here: Irrat's file estimates what the item is WORTH, while KoLmafia's recorded figure is
		 * what somebody was last seen asking for one. A row that showed only the number would let
		 * a reader take the second for the first -- so a recorded asking price says so, and an
		 * age in days means a figure nobody has recorded this month cannot look current. */
		var under = [];
		if (entry.priceFrom === 'mall') under.push('last asked');
		if (entry.age > 0) under.push(entry.age + (entry.age === 1 ? ' day' : ' days'));
		if (under.length) td.appendChild(el('div', 'syn-age', under.join(' \u00b7 ')));
		return td;
	}

	function iconCell(entry) {
		var icon = el('td', 'syn-icon');
		if (!entry.image) return icon;
		/* KoL's own description, in the box every page here opens one in: the anchor carries the
		 * descid and smsDescribe, wired once over the whole page, claims the click. */
		var a = document.createElement('a');
		a.href = '#';
		a.className = 'sms-desc';
		a.setAttribute('data-desc', entry.descid);
		a.title = 'What ' + entry.plain + ' is';
		var img = document.createElement('img');
		img.src = '/images/itemimages/' + entry.image;
		img.alt = '';
		a.appendChild(img);
		icon.appendChild(a);
		return icon;
	}

	/* The name, linked to the wiki, with what spending the candy would cost you under it.
	 *
	 * innerHTML for the name because a few of KoLmafia's item names ARE markup: item 6242 is
	 * "ectoplasm <i>au jus</i>", and escaping that shows the tags rather than cleaning anything.
	 * What goes in is KoLmafia's own name and the boxes this project built, never anything typed.
	 */
	function nameCell(entry) {
		var name = el('td', 'syn-name');
		var a = document.createElement('a');
		a.className = 'sms-wiki' + (entry.quality ? ' ' + entry.quality : '');
		a.href = wikiHref(entry.plain);
		a.target = '_blank';
		a.setAttribute('referrerpolicy', 'no-referrer');
		a.innerHTML = entry.name;
		name.appendChild(a);
		/* THE SHARED RUN STYLE, not a size of its own. A modifier run is 12px and unbold
		 * wherever one is drawn, which is what keeps the candy's name the heading of its
		 * row: left to inherit, the run came out 16px and the effect it grants was drawn
		 * at exactly the size and colour of the candy above it. syn-mods keeps only this
		 * page's own spacing and its wrapping rule. */
		var mods = el('div', 'sms-mods syn-mods');
		if (entry.boxes) mods.innerHTML = entry.boxes;
		else mods.appendChild(el('span', 'syn-nothing', 'nothing of its own'));
		name.appendChild(mods);
		return name;
	}

	function actCell(entry, side) {
		var act = el('td', 'syn-act');
		if (side !== 'b') return act;
		var go = el('button', 'sms-btn syn-go', 'Synthesize');
		go.type = 'button';
		go.addEventListener('click', function (event) {
			event.stopPropagation();
			ask(pickedA, entry, go);
		});
		act.appendChild(go);
		return act;
	}

	function rowFor(entry, side) {
		var tr = el('tr', 'syn-row');
		tr.setAttribute('data-id', entry.id);
		if (side === 'a' && pickedA === entry) tr.className += ' syn-on';

		shownColumns().forEach(function (column) { tr.appendChild(column.cell(entry, side)); });

		if (side === 'a') {
			tr.className += ' syn-pick';
			tr.addEventListener('click', function (ev) {
				/* A LINK IN THE ROW DOES ITS OWN JOB AND LEAVES THE PICK ALONE. The icon opens
				 * KoL's description and the name opens the wiki; before this, either one also
				 * toggled the row underneath it, so looking a candy up threw away the choice you
				 * had just made and emptied the other table.
				 *
				 * Read off the target rather than stopped at the anchor, because smsDescribe is
				 * wired ONCE on the whole page and the click has to reach it -- stopPropagation
				 * here would fix the pick by breaking the description box. */
				if (ev.target && ev.target.closest && ev.target.closest('a')) return;
				pickedA = (pickedA === entry) ? null : entry;
				paint();
			});
		}
		return tr;
	}

	function drawTable(holder, list, side) {
		holder.innerHTML = '';
		var table = el('table', 'sms-table syn-table');
		var thead = document.createElement('thead');
		thead.appendChild(headRow());
		table.appendChild(thead);
		var tbody = document.createElement('tbody');
		list.forEach(function (entry) { tbody.appendChild(rowFor(entry, side)); });
		table.appendChild(tbody);
		holder.appendChild(table);
	}

	function emptyNote(holder, words) {
		holder.innerHTML = '';
		if (words) holder.appendChild(el('p', 'syn-empty', words));
	}

	/* --- drawing: everything ----------------------------------------------------------------- */

	function paint() {
		drawEffects();

		if (!picked) {
			headA.textContent = 'Candy A';
			headB.textContent = 'Candy B';
			emptyNote(rowsA, 'Pick an effect above, and the candies that can reach it will be'
				+ ' here.');
			emptyNote(rowsB, '');
			recount();
			return;
		}

		var pool = candidates(picked);
		var listA = sortEntries(pool.filter(shown));
		headA.textContent = 'Candy A \u00b7 ' + listA.length + ' of ' + pool.length;
		if (listA.length) drawTable(rowsA, listA, 'a');
		else emptyNote(rowsA, pool.length
			? 'Every candy that could make this is filtered out.'
			: 'Nothing you hold can make this.');

		/* A chosen candy A that this effect or these allowances no longer offer is dropped rather
		 * than left selected, or the B table would be built from a row that is not on screen. */
		if (pickedA && pool.indexOf(pickedA) === -1) pickedA = null;

		if (!pickedA) {
			headB.textContent = 'Candy B';
			emptyNote(rowsB, 'Pick a candy on the left.');
		} else {
			var mates = partners(pickedA, picked);
			var listB = sortEntries(mates.filter(shown));
			headB.textContent = 'Candy B \u00b7 ' + listB.length + ' of ' + mates.length;
			if (listB.length) drawTable(rowsB, listB, 'b');
			else emptyNote(rowsB, 'Every partner for that candy is filtered out.');
		}

		recount();
	}

	function drawSpleen() {
		var used = DATA.state.spleenUsed || 0;
		var limit = DATA.state.spleenLimit || 0;
		var left = Math.max(0, limit - used);
		spleenLine.innerHTML = '';
		spleenLine.appendChild(el('b', null, used + ' of ' + limit + ' spleen used today'));
		spleenLine.appendChild(document.createTextNode(' \u2014 '
			+ (left ? left + (left === 1 ? ' cast left' : ' casts left')
				: 'nothing left to spend')));
	}

	/* The counts beside the filter ticks, against what the chosen effect actually offers. They
	 * move with the effect because the question they answer is "how many of THESE have +item",
	 * and with no effect chosen that is every candy on hand.
	 *
	 * The numbers are rewritten in the spans the server wrote; the panel itself is never rebuilt,
	 * so its markup has one author. */
	function recount() {
		var pool = picked ? candidates(picked) : DATA.candies.filter(allowed);
		var next = {};
		['simple', 'complex'].forEach(function (kind) {
			next['k-' + kind] = pool.filter(function (e) { return e.type === kind; }).length;
		});
		DATA.cats.forEach(function (cat) {
			next['c-' + cat.key] = pool.filter(function (e) {
				return e.cats && Object.prototype.hasOwnProperty.call(e.cats, cat.key);
			}).length;
		});
		/* The allowances count what they would let IN, which is the number that answers "what am I
		 * holding back" -- so they are counted over every candy rather than over the allowed
		 * pool. */
		next['a-choc'] = DATA.candies.filter(function (e) { return e.choc; }).length;
		next['a-black'] = DATA.candies.filter(function (e) { return e.black; }).length;

		Array.prototype.forEach.call(root.querySelectorAll('.sms-f'), function (box) {
			if (!Object.prototype.hasOwnProperty.call(next, box.value)) return;
			var count = box.parentNode.querySelector('.sms-count');
			if (count) count.textContent = next[box.value];
		});
	}

	/* --- casting --------------------------------------------------------------------------- */

	/* THE 30 IS THE GAME'S, not a guess: Sweet Synthesis grants its effect for 30 Adventures and
	 * costs 1 spleen, as the wiki's own Sweet Synthesis page states. KoLmafia exposes neither --
	 * SynthesizeCommand carries the fifteen effects and what they give, and nothing about how long
	 * for -- so it is written here rather than asked for. */
	function ask(a, b, button) {
		if (!a || !b || !picked) return;
		var same = a.id === b.id;
		var both = same ? 'two ' + a.plain : a.plain + ' with ' + b.plain;
		window.smsAsk.show(button, [
			'Synthesize ' + both + '?',
			'That spends one spleen and ' + (same ? 'both pieces' : 'both candies')
				+ ', and cannot be taken back.',
			'You get 30 turns of ' + picked.name + '.'
		], 'Synthesize', 'sms-ask-go', function () { cast(a, b, button); });
	}

	function cast(a, b, button) {
		button.disabled = true;
		say('Synthesizing\u2026');

		var url = '/syn_do.ash?pwd=' + encodeURIComponent(pwd)
			+ '&a=' + encodeURIComponent(a.id)
			+ '&b=' + encodeURIComponent(b.id)
			+ '&want=' + encodeURIComponent(picked.name);

		fetch(url, {credentials: 'same-origin'}).then(function (r) {
			return r.text();
		}).then(function (body) {
			button.disabled = false;
			var answer = null;
			try {
				answer = JSON.parse(body);
			} catch (e) {
				/* A relay .ash that will not compile is served as a bare 404, so an unreadable
				 * answer is usually that rather than a bug in what was asked. */
				say('KoLmafia did not answer. A relay script that will not compile is served as a'
					+ ' 404, so check the gCLI.', 'syn-bad');
				return;
			}
			if (!answer.ok) {
				say(answer.error, 'syn-bad');
				return;
			}
			a.held = answer.heldA;
			b.held = answer.heldB;
			DATA.state.spleenUsed = answer.spleenUsed;
			DATA.state.spleenLimit = answer.spleenLimit;
			DATA.effects.forEach(function (eff) {
				if (eff.name === answer.effect) eff.turns = answer.turns;
			});
			receipt(answer);
			drawSpleen();
			/* Spending the last of a candy can take a pair away, so the counts are worked out
			 * again rather than adjusted. */
			countPairs();
			paint();
		}).catch(function () {
			button.disabled = false;
			say('KoLmafia did not answer. Check the gCLI.', 'syn-bad');
		});
	}

	/* The receipt, beside the tables rather than over them: what you got and for how long, with
	 * the effect's own boxes rather than a sentence about them. */
	function receipt(answer) {
		said.className = 'syn-said syn-good';
		said.innerHTML = '';
		said.appendChild(el('b', null, answer.effect));
		said.appendChild(document.createTextNode(' \u2014 ' + answer.turns + ' turns'));
		if (answer.boxes) {
			var boxes = document.createElement('div');
			boxes.innerHTML = answer.boxes;
			said.appendChild(boxes);
		}
	}

	/* --- wiring ------------------------------------------------------------------------------ */

	/* THE RULE: a property that has just been ticked takes the sort.
	 *
	 * Only on a tick, never on an untick -- taking a box off is not a statement about what to rank
	 * by, and an untick that re-sorted would move the rows under the reader twice. */
	function tookSort(box) {
		if (!box.checked || smsPure.groupOf(box.value) !== 'c') return false;
		sortCat = box.value.slice(2);
		sortedBy = GIVES;
		descending = true;
		return true;
	}

	Array.prototype.forEach.call(root.querySelectorAll('.sms-f'), function (box) {
		box.addEventListener('change', function () {
			tookSort(box);
			/* AN ALLOWANCE CHANGES WHAT PAIRS EXIST, so the grid has to be counted again; a
			 * narrowing does not, and counting on every tick would be work for an answer that
			 * cannot have moved. */
			if (smsPure.groupOf(box.value) === 'a') countPairs();
			remember();
			paint();
		});
	});

	if (findBox) {
		findBox.addEventListener('input', function () {
			text = findBox.value.trim().toLowerCase();
			paint();
		});
	}

	smsDescribe.wire(root);

	if (!sortFromToken(DATA.state.sort || '')) {
		/* Most of what you have, first. With the mall ruled out there is no cheapest-pair question
		 * to answer, so the useful default is the candy you can afford to lose. */
		sortedBy = COLUMNS[3];
		descending = true;
	}
	countPairs();
	ready = true;
	paint();
}());
