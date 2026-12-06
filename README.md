# cowl-mafia-summoner

**Summon my Summoner** — a KoLmafia relay page listing every monster you could
put in front of you on purpose, beside the three ways of doing it: what it
drops, where it lives, whether a fax bot carries it, whether a wish can name
it, and whether the Mimic DNA Bank will hand you an egg of it.

It is read-only. Nothing on the page sends a fax, makes a wish, spends familiar
experience or uses an egg. The single exception is the Refresh button described
below, which reads the bank and puts your familiar back.

## Install

```
git checkout https://github.com/ivanlei/cowl-mafia-summoner
```

It arrives in the relay menu as **Summon my Summoner**. Nothing else is needed:
no other script, no shared stylesheet, no build step and no CDN.

## Why both routes on one page

The DNA Bank has no relay page at all, and KoLmafia stores nothing about it. As
measured on 2026-12-06, its extract list runs to **1,443** monsters, **1,434**
of them already unlocked, against **612** the fax bots carry between them and
**1,252** a wish can name. So availability is nearly always "yes" and the real
question is what a summon costs you:

| route | cost |
|---|---|
| fax | your clan's one fax for the day |
| wish | one of three monster summons a day, from a genie bottle or a pocket wish |
| DNA Bank extract | 100 familiar experience and one of 11 daily egg slots |

The row says whether each route reaches the monster; the panel behind a click
says what it would cost.

**The three routes do not reach the same monsters.** A fax and an extraction
both need a *copyable* monster; a wish does not, and 209 copyable monsters
cannot be wished for at all (the Cyrpt's, barring the bugaboo). Going the other
way, 24 are reachable by **nothing but a wish** — the old Sorceress' Tower
stairs monsters, retired from the game, which KoLmafia marks `NOCOPY WISH`.
They have rows here for that reason, and the panel says plainly that KoLmafia
has no usable numbers for them: those were puzzles beaten with the right item,
not fights.

## What is on the page

One row for every monster some route reaches and that has an id of its own —
**1,461** — with its picture, its name linked to the wiki, its phylum, what it
attacks with, where it lives, how many things it drops, and the three route
columns. The ~900 monsters no route reaches get no row: three columns saying
no explain nothing.

A dozen more are left out for having no id at all: they are KoLmafia's name
for a monster that is really several — the four Elfbot variants, the Slime
Tube's forms, the ancient protector spirit — and no route can name one of
those, since a bot's command is an id and the bank's list is a dropdown of
ids.

**The Wish column** is KoLmafia's `NOWISH` flag, which is how the game states
it too: the wiki keeps a list of the monsters you *cannot* wish for rather than
a list of the ones you can.

**The Mimic column has four answers, not two.** *yes* means the bank can
extract it now; *N short* means the bank carries it but it is that many
donated samples away from being unlocked for everybody; *no* means the bank
does not carry it; and **?** means this page has not read the bank yet, which
is not the same as a no.

**Click a row** for the rest: every drop with its icon, its rate and how it
behaves (pickpocket only, conditional, always); the monster's attack, defence,
HP and meat — computed at your level, so a scaling monster's numbers are the
ones you would actually face; every zone it appears in; its Book of Facts
fact; and each route it has with what that route costs.

**Find** matches a monster's name, anything it drops, any zone or area it is
in, and any category a bot files it under.

**Filters** group by how it can be summoned — the three routes are one group,
so ticking two shows rows with *either* — then phylum, what it attacks with,
where it lives, a handful of flags (a boss, can be instakilled, has a fact), and the bots' own categories, which are kept beside
ours rather than instead of them: a bot's grouping says something no game
datum does, and the bots do not agree with each other about it. Ticks within
a group are *any*; across groups, *all*.

## Refresh the DNA Bank

The bank's page exists only while the Chest Mimic is your active familiar, so
reading it means a familiar swap, which is why it is a button and never
automatic. It asks first, then notes what you have out, puts the Mimic out,
reads the page, **leaves without answering either of the page's two options**,
and puts your familiar back.

That last part is the whole care in it. The page is a choice with two submit
buttons: one spends 100 familiar experience and one of the day's eleven eggs,
the other gives away a monster from your own egg. Neither is what somebody
pressing *Refresh* asked for, so the script drops the choice by visiting
`main.php` instead of submitting anything. Verified against the game: no turn
spent, no egg obtained, none donated, no familiar experience gone, and the
familiar back whether or not it had to be swapped.

What it stores, in `data/sms_bank.txt`, is numbers: a monster id and how many
samples it still needs. The page's **donate** list — which is the contents of
*your* egg — is never parsed, never cached and never shown.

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

`tests/sms.test.js` runs under `node` with no browser, and pins the filter
rule — any within a group, all across groups — along with the agreement
between the page and its script about what a filter token is called. The two
files have to spell a prefix the same way, and a tick whose prefix the script
does not know filters nothing while looking perfectly fine.

## Licence

0BSD — see `LICENSE`. Two things in here are not ours:

- Monster names, item names and zone names are Asymmetric Publications'. The
  fixtures under `testdata/` are written by hand in the shape of the real
  pages rather than captured from the game, so no account's state is in here.
- The page shows KoL's own monster and item pictures by fetching them through
  your session as it draws. None of that is redistributed here; this
  repository holds no game art.
