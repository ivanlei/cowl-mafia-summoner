# cowl-mafia-summoner

**Summon my Summoner** — a KoLmafia relay page listing every copyable monster
in the game beside the ways you could put one in front of you: what it drops,
where it lives, whether a fax bot carries it, and whether the Mimic DNA Bank
will hand you an egg of it.

It is read-only. Nothing on the page sends a fax, spends familiar experience or
uses an egg. The single exception is the Refresh button described below, which
reads the bank and puts your familiar back.

## Install

```
git checkout https://github.com/ivanlei/cowl-mafia-summoner
```

It arrives in the relay menu as **Summon my Summoner**. Nothing else is needed:
no other script, no shared stylesheet, no build step and no CDN.

## Why both routes on one page

The DNA Bank has no relay page at all, and KoLmafia stores nothing about it. As
measured on 2026-12-06, the bank offers **1,434** of the game's **1,449**
copyable monsters, while the fax bots between them carry **613** — only **2**
of which the bank lacks. So availability is nearly always "yes" and the real
question is what a summon costs you:

| route | cost |
|---|---|
| fax | your clan's one fax for the day |
| DNA Bank extract | 100 familiar experience and one of 11 daily egg slots |

The row says whether each route reaches the monster; the popup says what it
would cost.

## Checking it

```
python3 .github/check.py
```

ASH symbols and reserved words, the `replace_string(...).to_int()` buffer trap,
the JS tests, and a hygiene sweep over every tracked file *and every commit
message*. None of it needs KoLmafia.

What it cannot do is compile ASH, or run the parsers. For those, in KoLmafia's
CLI after `tools/dev-install.sh`:

```
call scripts/sms_data.test.ash
```

That pins the two things this script reads but did not write. A fax bot's list,
in both shapes the bots write it: an id in square brackets at the front of the
command, or an id hidden in an HTML comment inside the name of a file that is
escaped twice over. And the DNA Bank's page, which carries **two** lists of
monsters — the bank's, and the contents of your own egg. The test reads the
bank's and checks that the other is ignored, because that is the one mistake
here that would put your own state on the page.

## Licence

0BSD — see `LICENSE`. Two things in here are not ours:

- Monster names, item names and zone names are Asymmetric Publications'. The
  fixtures under `testdata/` are written by hand in the shape of the real
  pages rather than captured from the game, so no account's state is in here.
- The page shows KoL's own monster and item pictures by fetching them through
  your session as it draws. None of that is redistributed here; this
  repository holds no game art.
