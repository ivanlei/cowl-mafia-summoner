/* mds.js -- the four buttons on the Moods page, and the line that answers them.
 *
 * The page is drawn by relay_Moods_New.ash; nothing here draws anything. Every button posts to
 * mds_do.ash, which runs the CLI command and hands back {ok, error, note}, and the page is then
 * reloaded -- because a change to a mood changes what every other row says about it (which
 * effects it keeps, what it costs, which spells are still offerable) and re-deriving all of that
 * in the browser would be a second implementation of mds_relay.ash that could disagree with it.
 *
 * A FAILURE DOES NOT RELOAD. The reason KoLmafia gave is the only thing worth having at that
 * moment, and a reload would replace it with a page that looks exactly as it did before the
 * press.
 *
 * THE REMOVE BUTTON ASKS FIRST. Removing one trigger is, in KoLmafia, clearing the mood and
 * putting the rest back -- there is no other way, and mds_do.ash says so at length. It works,
 * and it is checked afterwards, but it is not the kind of thing to do on a mis-tap. It asks
 * through smsAsk, the project's own box, for the reason recorded there: a browser dialog is a
 * no-op in a WKWebView with no dialog delegate, so a button guarded by one does nothing at all
 * on an iPad and says nothing about why.
 */
(function () {
	'use strict';

	var page = document.getElementById('mds');
	if (!page) return;

	var said = page.querySelector('.mds-said');
	var pwd = page.getAttribute('data-pwd') || '';
	var busy = false;

	/* The effect icons raise KoL's own description, through the same box every page here uses. */
	if (window.smsDescribe) window.smsDescribe.wire(document);

	function say(text, state) {
		if (!said) return;
		said.className = 'mds-said' + (state ? ' ' + state : '');
		said.textContent = text || '';
	}

	function post(fields, whenOk) {
		if (busy) return;
		busy = true;
		say('Working...', '');

		var body = 'pwd=' + encodeURIComponent(pwd);
		for (var key in fields) {
			if (!Object.prototype.hasOwnProperty.call(fields, key)) continue;
			body += '&' + key + '=' + encodeURIComponent(fields[key]);
		}

		fetch('mds_do.ash', {
			method: 'POST',
			headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
			body: body,
			credentials: 'same-origin'
		}).then(function (response) {
			return response.json();
		}).then(function (answer) {
			busy = false;
			if (!answer.ok) {
				say(answer.error || 'It did not work, and said nothing about why.', 'mds-err');
				return;
			}
			whenOk(answer);
		}).catch(function (e) {
			busy = false;
			say('The page could not reach KoLmafia: ' + e, 'mds-err');
		});
	}

	/* The note goes into the address so it survives the reload and the reader sees what happened
	 * rather than a page that silently redrew. */
	function reloadSaying(note) {
		var url = location.pathname + (note ? '?said=' + encodeURIComponent(note) : '');
		location.replace(url);
	}

	function saidFromUrl() {
		var m = /[?&]said=([^&]*)/.exec(location.search);
		if (!m) return;
		say(decodeURIComponent(m[1].replace(/\+/g, ' ')), 'mds-done');
	}

	page.addEventListener('click', function (event) {
		var target = event.target;
		if (!target || !target.closest) return;

		var add = target.closest('.mds-addbtn');
		if (add) {
			var mood = add.getAttribute('data-mood');
			var pick = page.querySelector('.mds-pick[data-mood="' + mood + '"]');
			var chosen = pick ? pick.value : '';
			if (!chosen) {
				say('Pick a spell first.', 'mds-err');
				return;
			}
			post({ what: 'add', mood: mood, effect: chosen }, function (answer) {
				reloadSaying(answer.note);
			});
			return;
		}

		var rm = target.closest('.mds-rm');
		if (rm) {
			var rmMood = rm.getAttribute('data-mood');
			var rmName = rm.getAttribute('data-effect');
			/* Said in terms of what KoLmafia will actually do, not in terms of what the button
			 * is called -- the clear-and-put-back is the part a reader would not expect. */
			window.smsAsk.show(rm, [
				'Remove "' + (rmName || 'that trigger') + '" from ' + rmMood + '?',
				'KoLmafia has no way to delete one trigger, so this clears the mood and puts'
					+ ' the others back. The list as it is now is saved to'
					+ ' data/mds_moods_backup.txt first.'
			], 'Remove', 'mds-ask-go', function () {
				post({
					what: 'remove',
					mood: rmMood,
					type: rm.getAttribute('data-type'),
					effect: rmName
				}, function (answer) {
					reloadSaying(answer.note);
				});
			});
			return;
		}

		var sw = target.closest('.mds-switch');
		if (sw) {
			post({ what: 'switch', mood: sw.getAttribute('data-mood') }, function (answer) {
				reloadSaying(answer.note);
			});
			return;
		}

		var create = target.closest('.mds-create');
		if (create) {
			var box = page.querySelector('.mds-new');
			var name = box ? box.value : '';
			if (!name) {
				say('A mood needs a name.', 'mds-err');
				return;
			}
			post({ what: 'create', name: name }, function (answer) {
				reloadSaying(answer.note);
			});
		}
	});

	/* Enter in the name box creates, which is what the box is for. */
	var newBox = page.querySelector('.mds-new');
	if (newBox) {
		newBox.addEventListener('keydown', function (event) {
			if (event.key !== 'Enter') return;
			event.preventDefault();
			var create = page.querySelector('.mds-create');
			if (create) create.click();
		});
	}

	saidFromUrl();
}());
