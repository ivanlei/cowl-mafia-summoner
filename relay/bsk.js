/* bsk.js -- the Busk button asks where it stands, casts, and says what happened.
 *
 * It used to be three pages: the menu, a page asking whether you meant it, and a page saying
 * what it did. Two of those are a navigation away from the list you were reading to be told
 * something the row you pressed already said. So the question is a box over the row, the cast
 * goes out over ajax, and the page either comes back with the receipt on it or says in a line
 * why nothing was spent.
 *
 * WITHOUT THIS FILE THE BUTTON IS SAFE, NOT LIVE. The link carries no `go`, and bsk_do.ash
 * acts only on `go` -- so a click with the script not running lands on a page saying nothing
 * was asked. That is deliberate: the alternative to a question is not a silent cast.
 *
 * WHY THE PAGE RELOADS ON SUCCESS rather than saying so where you stand: every row of the list
 * is drawn for one particular cast. The seed is the capped power plus the number of casts
 * already made, so the moment a busk happens every row below is a prediction for a cast that is
 * now over. A page that stayed would be offering buttons whose promised effects are no longer
 * the ones they would hand you. The reload is what makes the menu true again, and the page
 * draws the receipt at the top of it.
 *
 * A FAILURE DOES NOT RELOAD, because nothing was spent and nothing moved: the menu is still
 * right, and the answer is a line over it. bsk_do.ash puts your gear back in a finally whatever
 * went wrong, and it checks the power the outfit actually came to before it casts -- so
 * "nothing happened" is a real answer it can give, not a guess made here. */

(function () {
	'use strict';
	if (typeof document === 'undefined') return;

	var busy = false;

	/* --- The question ------------------------------------------------------------------- */

	/* WINDOW.CONFIRM IS DEAD ON THE DEVICE THESE PAGES ARE READ ON. A WKWebView whose host app
	 * implements no runJavaScriptConfirmPanel delegate does not show a dialog and does not
	 * block: the call returns false, at once, and the page carries on as though you had pressed
	 * Cancel. A control guarded by one therefore does nothing at all there, silently, which is
	 * the worst shape a bug can take -- the page looks alive and one button is dead.
	 *
	 * So the box is ours. It is placed the way the description box is placed, which is the one
	 * piece of this that is not new: beside the thing it is about, flipped to the other side
	 * where there is no room, and nudged off the window's edge rather than hung over it. */
	var askBox = null;
	var askAnchor = null;
	var askYes = null;

	function askElement() {
		if (askBox) return askBox;
		askBox = document.createElement('div');
		askBox.className = 'bsk-ask';
		askBox.hidden = true;
		/* On the body rather than inside the row: a row is a <details> that scrolls and clips,
		 * and a box anchored to a button near its bottom edge would be cut in half by the thing
		 * it is asking about. */
		document.body.appendChild(askBox);
		return askBox;
	}

	function place(box, anchor) {
		var at = anchor.getBoundingClientRect();
		var w = box.offsetWidth;
		var h = box.offsetHeight;
		var gap = 8;
		var left = at.right + gap;
		if (left + w > window.innerWidth - gap) left = at.left - gap - w;
		if (left < gap) left = gap;
		var top = at.top;
		if (top + h > window.innerHeight - gap) top = window.innerHeight - gap - h;
		if (top < gap) top = gap;
		box.style.left = Math.round(left) + 'px';
		box.style.top = Math.round(top) + 'px';
	}

	/* CANCEL IS EVERY OTHER WAY OUT: Escape, a click outside, a second press on the button
	 * itself. All of them close the box and do nothing, because the one gesture that spends a
	 * busk should be the one that says the word. */
	function closeAsk() {
		if (!askBox || askBox.hidden) return;
		askBox.hidden = true;
		askBox.innerHTML = '';
		askAnchor = null;
		askYes = null;
	}

	/* What the question says. Three lines at most: what goes on, where anything has to come
	 * from, and what it costs. The facts are the row's own, written onto the button by
	 * bskGoButton -- see its note for why they are attributes rather than a parse of the href. */
	function lines(link) {
		var said = [];
		var wears = link.getAttribute('data-bsk-wears') || '';
		var fetches = link.getAttribute('data-bsk-fetches') || '';
		var left = link.getAttribute('data-bsk-left') || '';

		said.push('Wear ' + wears + (link.getAttribute('data-bsk-hatrack')
			? ', with the prismatic beret on the Mad Hatrack.'
			: '.'));
		/* Only when something has to be got first, since that is the part that can spend a
		 * pull, a craft's ingredients or meat. */
		if (fetches) said.push('Fetches from: ' + fetches + '.');
		said.push('Spends one of your ' + left + ' busks today, and cannot be taken back.');
		return said;
	}

	function ask(link, onYes) {
		/* The same button twice is a reader putting the question away. */
		if (askAnchor === link && askBox && !askBox.hidden) { closeAsk(); return; }

		var box = askElement();
		box.innerHTML = '';
		lines(link).forEach(function (line) {
			var p = document.createElement('p');
			p.appendChild(document.createTextNode(line));
			box.appendChild(p);
		});

		var row = document.createElement('div');
		row.className = 'bsk-ask-row';

		var no = document.createElement('button');
		no.type = 'button';
		no.className = 'sms-btn';
		no.appendChild(document.createTextNode('Cancel'));
		no.addEventListener('click', function (e) { e.stopPropagation(); closeAsk(); });

		var yes = document.createElement('button');
		yes.type = 'button';
		/* Painted as a loss, because it is one: five a day, and no way back. */
		yes.className = 'sms-btn bsk-ask-go';
		yes.appendChild(document.createTextNode('Busk'));
		yes.addEventListener('click', function (e) {
			e.stopPropagation();
			closeAsk();
			onYes();
		});

		row.appendChild(no);
		row.appendChild(yes);
		box.appendChild(row);

		askAnchor = link;
		askYes = yes;
		box.hidden = false;
		place(box, link);
		/* The word that acts takes the focus, so Escape and Return are both answers. */
		yes.focus();
	}

	/* --- The blind, while the cast is out ------------------------------------------------ */

	/* One press is a chain of requests to KoL -- take each piece out of wherever it is, wear
	 * three, swap the familiar, put the beret on it, cast, put all five back -- and for those
	 * seconds the page would otherwise sit there looking like a page you could use. So it says
	 * what is happening and makes the worry groundless: nothing under it can be pressed. */
	var blind = null;
	var blindWhat = null;

	function working(power) {
		if (!blind) {
			blind = document.createElement('div');
			blind.className = 'bsk-working';
			var say = document.createElement('div');
			say.className = 'bsk-working-say';
			blindWhat = document.createElement('div');
			blindWhat.className = 'bsk-working-what';
			var how = document.createElement('div');
			how.className = 'bsk-dim';
			how.appendChild(document.createTextNode(
				'Dressing, casting, and putting your gear back. This takes a few seconds.'));
			say.appendChild(blindWhat);
			say.appendChild(how);
			blind.appendChild(say);
			document.body.appendChild(blind);
		}
		blindWhat.innerHTML = '';
		blindWhat.appendChild(document.createTextNode('Busking at ' + power + ' power'));
		blind.hidden = false;
	}

	function done() {
		if (blind) blind.hidden = true;
	}

	/* --- Casting -------------------------------------------------------------------------- */

	function say(text) {
		var line = document.getElementById('bsk-said');
		if (!line) { window.alert(text); return; }
		line.innerHTML = '';
		line.appendChild(document.createTextNode(text));
		line.className = 'sms-said sms-bad-said';
		line.scrollIntoView({block: 'nearest'});
	}

	function cast(link) {
		busy = true;
		working(link.getAttribute('data-bsk-power') || '');

		var request = new XMLHttpRequest();
		/* go=1 is what separates asking from acting, and the box just now was the asking.
		 * ajax=1 asks bsk_do.ash to answer rather than draw. */
		request.open('GET', link.getAttribute('href') + '&go=1&ajax=1', true);
		request.onreadystatechange = function () {
			if (request.readyState !== 4) return;

			var reply = null;
			try { reply = JSON.parse(request.responseText); } catch (error) { reply = null; }

			if (reply && reply.ok) {
				/* THE BLIND STAYS UP THROUGH THE RELOAD, which is the whole of why it is not
				 * taken down here: the page is about to be replaced, and a second of the old
				 * list with its buttons live is exactly the moment this exists to remove.
				 *
				 * Not a push: a busk is not a place to go back to, and the menu it replaces is
				 * one cast out of date. */
				window.location.replace('relay_Beret_Busking_New.ash?busked=' + reply.power);
				return;
			}

			done();
			busy = false;
			/* A relay script that will not compile is served as a bare 404, so a missing answer
			 * and a broken one arrive the same way and are said the same way. Nothing was spent
			 * in either case. */
			say(reply && reply.said ? reply.said : 'KoLmafia did not answer.');
		};
		request.send(null);
	}

	/* ON THE DOCUMENT, not on each button: most of these rows are behind "the other N busks",
	 * and a listener per link would have to be given to the ones inside a fold as well. */
	document.addEventListener('click', function (event) {
		var link = event.target.closest ? event.target.closest('a.bsk-go') : null;
		if (!link) return;

		event.preventDefault();
		/* A click inside a <summary> would fold the busk as well as ask about it, and the tap
		 * that opens the box is also a click on the page, which is what puts one away. */
		event.stopPropagation();

		if (busy) return;
		ask(link, function () {
			/* Asked again on the way out of the box: the box is a pause, and another row's
			 * cast can have started inside it. */
			if (busy) return;
			cast(link);
		});
	}, true);

	/* The question goes away on anything that is not it, the same way a description does. */
	document.addEventListener('click', function (event) {
		if (!askBox || askBox.hidden) return;
		if (askBox.contains(event.target)) return;
		if (askAnchor && askAnchor.contains(event.target)) return;
		closeAsk();
	});
	document.addEventListener('scroll', closeAsk, true);
	document.addEventListener('keydown', function (event) {
		if (event.key === 'Escape') closeAsk();
	});

	/* The description box, on every icon this page draws -- the gear in an open row and the
	 * effects under it. The whole document, because unlike the sibling pages' panels nothing
	 * here is rewritten after load: the rows are server-drawn and only fold. */
	if (window.smsDescribe) window.smsDescribe.wire(document);
})();
