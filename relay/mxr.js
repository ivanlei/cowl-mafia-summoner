// The browser half of the Maximizer page: the Modifier Maximizer's window,
// drawn from the settings relay_Maximizer_New.ash wrote into the page.
//
// Laid out the way the window lays itself out, in the page's two sections:
// Modifier Maximizer holds the expression, the equipment scope and price
// controls and the filters; Results holds what it found. Maximizing goes to
// mxr_run.ash and running rows to mxr_exec.ash; after running
// anything the page maximizes again, as the window does, because what was
// suggested has changed.
//
// THE SECTIONS ARE relay_Maximizer_New.ash's, not this file's. It writes the two
// the page itself bars with an empty div inside each, and this fills them -- so
// the widget's markup has one copy in the repository and the page's contents
// still come from here, as they always have.

(function () {
	var anchor = document.getElementById('mxr-data');
	var controls = document.getElementById('mxr-controls');
	var results = document.getElementById('mxr-results');
	if (!anchor || !controls || !results) return;

	var data;
	try {
		data = JSON.parse(anchor.textContent);
	} catch (error) {
		return;
	}

	var ITEM_IMAGES = '/images/itemimages/';

	var SCOPES = ['on hand', 'creatable', 'pullable/buyable'];
	var LEVELS = ["don't check", 'buyable only', 'all consumables'];

	var settings = data.settings;
	var rows = [];
	var selected = {};
	var current = null;
	var busy = false;

	function element(tag, className, text) {
		var node = document.createElement(tag);
		if (className) node.className = className;
		if (text !== undefined) node.textContent = text;
		return node;
	}

	// Row text is KoL's and KoLmafia's: item names carry HTML entities, and a
	// row with nothing to run comes wrapped in the Swing list's own
	// "<html><font color=gray>". The tags come off and the entities are decoded
	// by the browser, without any of it going in as markup.
	var decoder = document.createElement('textarea');
	function plain(text) {
		decoder.innerHTML = String(text).replace(/<[^>]*>/g, '');
		return decoder.value;
	}

	function request(url, params, done) {
		var query = [];
		for (var key in params) {
			if (params.hasOwnProperty(key)) {
				query.push(encodeURIComponent(key) + '=' + encodeURIComponent(params[key]));
			}
		}
		var xhr = new XMLHttpRequest();
		xhr.open('POST', url, true);
		xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
		xhr.onreadystatechange = function () {
			if (xhr.readyState !== 4) return;
			var reply = null;
			try {
				reply = JSON.parse(xhr.responseText);
			} catch (error) {
				reply = {ok: false, error: 'KoLmafia answered with something that isn\u2019t JSON.'};
			}
			done(reply);
		};
		xhr.send(query.join('&'));
	}

	// --- The controls ------------------------------------------------------

	var form = element('form', 'mxr-form');
	form.onsubmit = function () {
		maximize();
		return false;
	};

	// Enter in a text field maximizes, as the button does.
	//
	// A form with a submit button in it is meant to do this by itself, and in a
	// desktop browser it does - the handler above is reached and nothing here
	// is needed. Safari on an iPad is where this page is actually used, and
	// there Enter did nothing at all: its implicit submission wants an
	// <input type=submit>, and the maximize button is a <button type=submit>.
	//
	// preventDefault so that a browser which would have submitted doesn't do it
	// as well, which would be two maximizes for one Enter.
	//
	// THE EXPRESSION BOX'S LIST GETS FIRST REFUSAL, which is what the
	// defaultPrevented test is. sms_combo.js's free box leaves Enter alone
	// unless you have arrowed into its list, and takes it when you have -- so
	// arrowing to a recent expression and pressing Enter fills the box and
	// stops there, as picking from a list should, and the Enter after it
	// maximizes. Without this the pick and the maximize happened on one press,
	// since preventDefault does not stop a second listener on the same element.
	function enterMaximizes(field) {
		field.addEventListener('keydown', function (e) {
			if (e.key !== 'Enter' || e.defaultPrevented) return;
			e.preventDefault();
			maximize();
		});
	}

	// ONE CONTROL FOR ONE QUESTION, which is sms_combo.js's free box, asked for
	// on 2026-11-14. This was a text field with a select of recent expressions
	// bolted beside it: two controls, one of which only ever filled the other.
	//
	// The select is still here and still holds the recent expressions - it is
	// what the box lists when you open it - but it is hidden and the box is
	// the control. data-sms-free says the text is the answer rather than a
	// way of reaching an option, which is what an expression has to be:
	// "+adv, +item, -tie" is in no list and never will be. See the top of
	// sms_combo.js for the three things that follow from it, one of which is
	// that Enter stays this page's.
	//
	// It is not a datalist, which is what this started as and was the wrong
	// tool twice over: a datalist filters its options against whatever is
	// already in the box - and the box opens holding your most recent
	// expression, so ten entries showed as the two that happened to contain
	// "+adv" - and Safari draws its popup in the wrong place entirely when the
	// page is inside a frame, which on the iPad it always is. The free box has
	// neither problem: focus shows the whole list, and the list is this page's
	// own markup rather than the browser's.
	var exprRow = element('div', 'mxr-expr');
	var recent = element('select', 'mxr-recent');
	recent.name = 'expr';
	recent.setAttribute('data-sms-free', 'on');
	recent.setAttribute('data-sms-ask', 'type an expression, or pick a recent one');
	function fillRecent(list) {
		recent.innerHTML = '';
		for (var i = 0; i < list.length; i++) {
			var option = element('option', '', list[i]);
			option.value = list[i];
			recent.appendChild(option);
		}
		// The box reads its list once, so a page that rebuilds the options
		// has to say so; see smsComboReload in sms_combo.js.
		if (recent.smsComboReload) recent.smsComboReload();
	}
	fillRecent(data.recent);
	var go = element('button', 'sms-btn mxr-go', 'Maximize');
	go.type = 'submit';
	exprRow.appendChild(recent);
	exprRow.appendChild(go);
	form.appendChild(exprRow);

	// The box, made here and now rather than left to sms_combo.js's observer:
	// that callback is a microtask, so waiting for it would mean not having
	// the control to hand Enter to in this pass. Falls back to the select if
	// the file somehow did not load, which leaves a working if ugly page
	// rather than no expression field at all.
	var expr = window.smsCombo ? window.smsCombo(recent) : recent;
	if (!expr) expr = recent;
	enterMaximizes(expr);

	// Equipment and price in one grid, as the window has them: the scopes in a
	// row, the price field and the levels in the row under them.
	var grid = element('div', 'mxr-grid');

	function label(text) {
		return element('span', 'mxr-label', text);
	}

	function radio(group, index, checked, text) {
		var wrap = element('label', 'mxr-pick');
		var button = element('input');
		button.type = 'radio';
		button.name = group;
		button.value = index;
		button.checked = checked;
		wrap.appendChild(button);
		wrap.appendChild(document.createTextNode(' ' + text));
		return wrap;
	}

	grid.appendChild(label('Equipment:'));
	for (var s = 0; s < SCOPES.length; s++) {
		grid.appendChild(radio('scope', s, settings.scope === s, SCOPES[s]));
	}

	grid.appendChild(label('Max price:'));
	var price = element('input', 'mxr-price');
	price.type = 'text';
	price.name = 'maxPrice';
	price.value = settings.maxPrice > 0 ? settings.maxPrice : '';
	// Empty means the same to the maximizer as it does in the window: your
	// autoBuyPriceLimit.
	price.placeholder = String(settings.autoBuyPriceLimit);
	price.title = 'Empty uses autoBuyPriceLimit (' + settings.autoBuyPriceLimit + ')';
	enterMaximizes(price);
	var priceCell = element('span');
	priceCell.appendChild(price);
	grid.appendChild(priceCell);
	// The window's three price levels, beside the price they govern.
	var levels = element('span', 'mxr-levels');
	for (var l = 0; l < LEVELS.length; l++) {
		levels.appendChild(radio('priceLevel', l, settings.priceLevel === l, LEVELS[l]));
	}
	grid.appendChild(levels);
	form.appendChild(grid);

	var filterRow = element('div', 'mxr-filters');
	filterRow.appendChild(label('Filters:'));
	// all and none first, beside the label, so they stay put while the eight
	// checkboxes wrap however the pane's width has them.
	var toggles = element('span', 'mxr-pick');
	filterRow.appendChild(toggles);
	var active = {};
	var names = settings.filters.split(',');
	for (var n = 0; n < names.length; n++) active[names[n]] = true;
	var filterBoxes = [];
	for (var f = 0; f < data.filterNames.length; f++) {
		var name = data.filterNames[f];
		var wrap = element('label', 'mxr-pick');
		var box = element('input');
		box.type = 'checkbox';
		box.value = name;
		box.checked = !!active[name];
		filterBoxes.push(box);
		wrap.appendChild(box);
		wrap.appendChild(document.createTextNode(' ' + name));
		filterRow.appendChild(wrap);
	}
	function setAll(on) {
		for (var i = 0; i < filterBoxes.length; i++) filterBoxes[i].checked = on;
	}
	var allButton = element('button', 'sms-btn mxr-small', 'All');
	allButton.type = 'button';
	allButton.onclick = function () { setAll(true); };
	var noneButton = element('button', 'sms-btn mxr-small', 'None');
	noneButton.type = 'button';
	noneButton.onclick = function () { setAll(false); };
	toggles.appendChild(allButton);
	toggles.appendChild(document.createTextNode(' '));
	toggles.appendChild(noneButton);
	form.appendChild(filterRow);

	controls.appendChild(form);

	// --- The suggestions ---------------------------------------------------

	var status = element('div', 'mxr-status');
	results.appendChild(status);

	// THE BUTTONS ARE ABOVE AND BELOW THE LIST, asked for on 2026-11-14, because
	// the list is as long as the maximizer felt like making it: with one row
	// the pair under it is where your eye already is, and with forty the pair
	// under it is a scroll away from the row that made you want them.
	//
	// TWO ROWS OF THE SAME TWO BUTTONS, not one row moved. Each is a real
	// button of its own, so every one of them has to be enabled and disabled
	// together - which is what `crews` and refreshActions() below are for.
	var crews = [];
	// The two rows themselves, so the lower one can be hidden while there is
	// nothing between them; see .mxr-spare in maximizer_relay.css.
	var rowsOfButtons = [];

	function actionRow() {
		var row = element('div', 'mxr-actions');
		rowsOfButtons.push(row);
		var equip = element('button', 'sms-btn', 'Equip All');
		equip.type = 'button';
		equip.onclick = equipAllNow;
		var exec = element('button', 'sms-btn', 'Exec Selected');
		exec.type = 'button';
		exec.onclick = execSelectedNow;
		row.appendChild(equip);
		row.appendChild(exec);
		crews.push({equip: equip, exec: exec});
		return row;
	}

	function refreshActions() {
		var canEquip = !busy && hasEquipment();
		var canExec = !busy && hasSelection();
		for (var i = 0; i < crews.length; i++) {
			crews[i].equip.disabled = !canEquip;
			crews[i].exec.disabled = !canExec;
		}
		// Every row but the first is the one under the list, and there is no
		// under with nothing above it.
		for (var r = 1; r < rowsOfButtons.length; r++) {
			rowsOfButtons[r].className = 'mxr-actions' + (rows.length ? '' : ' mxr-spare');
		}
	}

	results.appendChild(actionRow());
	var list = element('table', 'mxr-rows');
	results.appendChild(list);
	results.appendChild(actionRow());

	function say(text, warn) {
		status.textContent = text;
		status.className = 'mxr-status' + (warn ? ' mxr-warn' : '');
	}

	function checkedValue(group) {
		var inputs = form.elements[group];
		for (var i = 0; i < inputs.length; i++) {
			if (inputs[i].checked) return inputs[i].value;
		}
		return '0';
	}

	function filterString() {
		var on = [];
		for (var i = 0; i < filterBoxes.length; i++) {
			if (filterBoxes[i].checked) on.push(filterBoxes[i].value);
		}
		return on.join(',');
	}

	function setBusy(on, text) {
		busy = on;
		go.disabled = on;
		refreshActions();
		if (on) say(text);
	}

	function hasEquipment() {
		for (var i = 0; i < rows.length; i++) {
			if (rows[i].equipment && rows[i].command) return true;
		}
		return false;
	}

	function hasSelection() {
		for (var key in selected) {
			if (selected.hasOwnProperty(key) && selected[key]) return true;
		}
		return false;
	}

	function score(value) {
		var text = Number(value).toFixed(2).replace(/\.00$/, '');
		return value > 0 ? '+' + text : text;
	}

	// --- the groups ---------------------------------------------------------

	// One section per top-level toggle, in the order the checkboxes above are
	// in, because those are the same eight things and a list that orders them
	// differently is a list you have to read twice.
	//
	// The maximizer does not say which toggle produced a row -- ASH's
	// maximize() hands back seven fields and none of them is that -- so
	// mxrKind() in mxr_relay.ash works it out and sends it as `kind`.
	// See that function for how, and for why "other" exists.
	//
	// A group with nothing in it is not drawn at all. Eight headings over one
	// suggestion is a worse list than no headings, and the filters above
	// already say which kinds were even asked for.
	var collapsed = {};
	(function () {
		var saved = (data.collapsed || '').split(',');
		for (var i = 0; i < saved.length; i++) {
			var name = saved[i].replace(/^\s+|\s+$/g, '');
			if (name) collapsed[name] = true;
		}
	})();

	// What is SHUT, which is what gets stored: an empty setting is the list as
	// it has always been, and a group added here later arrives open rather
	// than silently hidden.
	function saveCollapsed() {
		var shut = [];
		for (var i = 0; i < data.filterNames.length; i++) {
			if (collapsed[data.filterNames[i]]) shut.push(data.filterNames[i]);
		}
		// A NAMED FIELD, not a preference name. mxr_prefs.ash knows which
		// setting "collapsed" is and writes that one; nothing takes the name
		// from the request. A relay script answers any page in the browser, so
		// an endpoint that took name= and value= would let anything on the
		// internet write any KoLmafia setting this install has.
		//
		// Not through request() below, which is this page's own POST for
		// mxr_run.ash and mxr_exec.ash and expects an {ok, error} reply worth
		// showing somebody. A fold that failed to save is not worth a line on
		// the page, so this is sent and forgotten.
		try {
			fetch('mxr_prefs.ash?collapsed=' + encodeURIComponent(shut.join(',')),
				{credentials: 'same-origin'}).catch(function () {});
		} catch (err) {}
	}

	// The kinds present, in the checkbox order, with anything mxrKind() sent
	// that this page does not know about on the end rather than dropped.
	function kindsPresent() {
		var seen = {}, order = [];
		for (var i = 0; i < rows.length; i++) seen[rows[i].kind || 'other'] = true;
		for (var f = 0; f < data.filterNames.length; f++) {
			if (seen[data.filterNames[f]]) {
				order.push(data.filterNames[f]);
				delete seen[data.filterNames[f]];
			}
		}
		for (var rest in seen) if (seen.hasOwnProperty(rest)) order.push(rest);
		return order;
	}

	function groupHeading(kind, count) {
		var tr = element('tr', 'mxr-group');
		var cell = element('td', '');
		cell.colSpan = 4;
		var button = element('button', 'mxr-groupname');
		button.type = 'button';
		button.setAttribute('aria-expanded', collapsed[kind] ? 'false' : 'true');
		button.appendChild(element('span', 'mxr-caret', collapsed[kind] ? '\u25b8' : '\u25be'));
		button.appendChild(document.createTextNode(' ' + kind + ' '));
		button.appendChild(element('span', 'mxr-count', '(' + count + ')'));
		button.onclick = function () {
			collapsed[kind] = !collapsed[kind];
			saveCollapsed();
			drawRows();
		};
		cell.appendChild(button);
		tr.appendChild(cell);
		return tr;
	}

	function drawRows() {
		list.innerHTML = '';
		// `groups` off is one unnamed group holding everything, which is the
		// same loop and the same row order as the window's flat list.
		var kinds = data.groups ? kindsPresent() : [null];
		var many = kinds.length > 1;
		for (var k = 0; k < kinds.length; k++) {
		var kind = kinds[k];
		var mine = [];
		for (var m = 0; m < rows.length; m++) {
			if (kind === null || (rows[m].kind || 'other') === kind) mine.push(rows[m]);
		}
		// One group is every row, and a heading over all of them says
		// nothing the filters have not already said.
		if (many) list.appendChild(groupHeading(kind, mine.length));
		if (many && collapsed[kind]) continue;

		for (var i = 0; i < mine.length; i++) {
			var row = mine[i];
			var runnable = !!row.command;
			var tr = element('tr', runnable ? '' : 'mxr-inert');
			tr.title = runnable ? row.command : 'Nothing to do';

			var pick = element('td', 'mxr-check');
			if (runnable) {
				var box = element('input');
				box.type = 'checkbox';
				box.checked = !!selected[row.index];
				box.onchange = (function (index, node) {
					return function () {
						selected[index] = node.checked;
						refreshActions();
					};
				})(row.index, box);
				pick.appendChild(box);
			}
			tr.appendChild(pick);

			var iconCell = element('td', 'mxr-icon');
			if (row.image) {
				var img = element('img');
				// A file name, as KoLmafia keeps them; the odd full URL is left alone.
				img.src = /^(https?:)?\//.test(row.image) ? row.image : ITEM_IMAGES + row.image;
				img.width = 20;
				img.height = 20;
				iconCell.appendChild(img);
			}
			tr.appendChild(iconCell);

			var text = element('td', 'mxr-text', plain(row.display));
			if (row.after) text.appendChild(element('span', 'mxr-after', ' ' + plain(row.after)));
			tr.appendChild(text);

			tr.appendChild(element('td', 'mxr-score', row.score ? score(row.score) : ''));
			list.appendChild(tr);
		}
		}
		refreshActions();
	}

	function maximize() {
		var text = expr.value.replace(/^\s+|\s+$/g, '');
		if (!text || busy) return;
		setBusy(true, 'Maximizing\u2026');
		request('/mxr_run.ash', {
			pwd: data.pwd,
			expr: text,
			scope: checkedValue('scope'),
			priceLevel: checkedValue('priceLevel'),
			maxPrice: price.value.replace(/[^0-9]/g, '') || '0',
			filters: filterString()
		}, function (reply) {
			setBusy(false);
			if (!reply.ok) {
				say(reply.error, true);
				return;
			}
			rows = reply.rows;
			selected = {};
			current = reply.current;
			// The maximizer has just put this expression at the top of its
			// recent list; the dropdown follows.
			var seen = [text];
			for (var i = 0; i < data.recent.length; i++) {
				if (data.recent[i] !== text) seen.push(data.recent[i]);
			}
			data.recent = seen;
			fillRecent(seen);

			var line = 'Current score: ' + Number(current).toFixed(2);
			if (!reply.succeeded) {
				// WHAT IT SAID ABOUT IT IS NOT HERE TO QUOTE. KoLmafia's own
				// words go to the gCLI and nothing in ASH reads them back; see
				// mxr_relay.ash's header for why this page does not go after
				// them. So it says what happened and where the reason is.
				say(line + ' \u2014 the maximizer couldn\u2019t satisfy that.'
					+ ' The gCLI says why.', true);
			} else if (!rows.length) {
				say(line + ' \u2014 nothing would improve it.');
			} else {
				say(line);
			}
			drawRows();
		});
	}

	// The charpane is showing what was true before anything ran.
	function refreshCharpane() {
		try {
			if (top.charpane) top.charpane.location.reload();
		} catch (error) {
			// Not in KoL's frameset; nothing to refresh.
		}
	}

	// `sent` is the row indices this press asked for, in the order the server
	// will run them -- or null for "equip all", where the server picks them
	// itself and there is nothing ticked to put back.
	function run(params, what, sent) {
		if (busy) return;
		params.pwd = data.pwd;
		setBusy(true, what + '\u2026');
		request('/mxr_exec.ash', params, function (reply) {
			setBusy(false);
			if (!reply.ok) {
				// A PARTIAL FAILURE STILL MOVED THINGS. maximizer_exec runs
				// the chosen commands in order, stops at the first that fails,
				// and says how many ran before it -- which this read as
				// "nothing happened", leaving every row still ticked and the
				// same indices still in mxr_last.txt. So pressing
				// again after fixing the cause re-ran the ones that had
				// already worked: tick `eat 1 <food>`, `drink 1 <booze>` and
				// `use 1 <potion>`, be too drunk for the booze, sober up,
				// press again -- and the food is eaten a second time, for a
				// second helping of fullness and a second item.
				var ran = Number(reply.ran) || 0;
				say(reply.error + (ran
					? '\n' + ran + ' ran before that, and '
						+ (sent ? 'have been unticked' : 'cannot be undone') + '.'
					: ''), true);
				if (ran) {
					if (sent) {
						for (var i = 0; i < ran && i < sent.length; i++) {
							selected[sent[i]] = false;
						}
					}
					// Gear, effects and meat moved, so both the suggestions
					// and the row indices naming them are stale. Rebuilt the
					// same way a clean run rebuilds them, which is what makes
					// a second press safe rather than a repeat.
					maximize();
					refreshCharpane();
				}
				return;
			}
			// Worn gear, effects and meat have all moved, so the suggestions
			// are maximized again as the window does after either button.
			maximize();
			refreshCharpane();
		});
	}

	function equipAllNow() {
		run({equipAll: '1'}, 'Equipping', null);
	}

	function execSelectedNow() {
		var chosen = [];
		for (var i = 0; i < rows.length; i++) {
			if (selected[rows[i].index]) chosen.push(rows[i].index);
		}
		// The server walks `rows` in the order it is given, so this same array
		// is the order it ran them in -- which is what lets a partial failure
		// above untick exactly the ones that went.
		if (chosen.length) run({rows: chosen.join(',')}, 'Running', chosen);
	}

	// --- Which sections you left open -------------------------------------
	//
	// The two sections are <details> written by the page, so they open and shut
	// by themselves and there is nothing here to make them work. This only
	// remembers which way each was left. The groups INSIDE the results are a
	// different thing, saved by saveCollapsed() above.
	var BOXES = {controls: 'mxr-controls-box', results: 'mxr-results-box'};

	// Coalesced, because shutting two boxes in a row is two changes with one
	// answer -- and because a <details> fires toggle for each, not once at the
	// end.
	var foldSave = null;
	function saveFoldsSoon() {
		if (foldSave) clearTimeout(foldSave);
		foldSave = setTimeout(saveFoldsNow, 400);
	}

	function saveFoldsNow() {
		var url = 'mxr_prefs.ash?';
		var first = true;
		Object.keys(BOXES).forEach(function (field) {
			var box = document.getElementById(BOXES[field]);
			if (!box) return;
			url += (first ? '' : '&') + field + '=' + (box.open ? '1' : '0');
			first = false;
		});
		if (first) return;
		// A save that does not happen costs the memory and nothing else: there
		// is nothing worth telling a reader about a settings file, and nothing
		// to retry that their next fold will not retry anyway.
		try {
			fetch(url, {credentials: 'same-origin'}).catch(function () {});
		} catch (err) {
			// No fetch, no memory.
		}
	}

	Object.keys(BOXES).forEach(function (field) {
		var box = document.getElementById(BOXES[field]);
		if (box) box.addEventListener('toggle', saveFoldsSoon);
	});

	say('Type an expression, or pick a recent one, and maximize.');
	drawRows();
})();
