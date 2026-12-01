# desk

One place where everything that waits on me lands: a customer reply I owe, a pull request stuck at changes-requested, a line an agent typed and never sent, a decision somebody needs. Claude Code gathers it, ranks it, prepares each item to the point of one choice, and executes the choice.

This is my working setup, published as a worked example. It runs against my company's tools (Plain, GitHub, Notion, an agent loop, a support bot), so it will not run for you as it is. Read it for the shape, then build your own; `docs/BRIEF.md` is the brief I give an agent for that.

## The idea

- A **card** is one act with its consequence already drafted. The agent does all preparation first ("push right"), so I am asked once, late, with everything ready.
- Every card ends in one of five **verbs**: `do`, `decide`, `delegate`, `defer` (a trigger plus an act), `drop` (a reason).
- The desk is **live**. A pane in Claude Code shows the ranking and reruns the gather script every 10 minutes and after every close. I start a card when it is worth it; nothing opens and nothing closes.
- New customer threads of the day rank first, customer answers of the day second, everything else after.
- Outward actions (a customer reply, a message to a person, a merge) run only on the option that names them.

## What is in the repo

| Path                     | What it is                                                                                                                                                               |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `mod/`                   | The Claude Code mod: the pane, the band above the prompt, the status line count, two tools (`desk_card`, `desk_close`), the guards, and the checks that send Claude back |
| `skill/SKILL.md`         | The `/desk` procedure                                                                                                                                                    |
| `skill/CARDS.md`         | Sources, lanes and the recipe for each lane                                                                                                                              |
| `scripts/desk.py`        | Gathers from every source, ranks, writes `cards.json`                                                                                                                    |
| `scripts/deskconfig.py`  | The one resolver: every folder the scripts read or write, and the company ids from `config.json`                                                                         |
| `scripts/check-linux.py` | Runs the gather and the prepare rules on Linux against a copied desk folder with stubbed sources                                                                         |
| `scripts/desk-close.py`  | Records a verb (the mod calls it through `desk_close`)                                                                                                                   |
| `scripts/desk-decide.py` | Records a pick taken on the pane; `desk-execute.py` runs the queue in the background; `deskanchor.py` and `deskclass.py` are their shared tables                         |
| `scripts/deskhold.py`    | The one hold logic: a card's wait (`key`, `since`), closed / parked / live, the ranking tiers; used by the gather, the close script and the live feed                    |
| `scripts/desk-score.py`  | How often the prepared briefs guessed the user's pick and draft right (`desk-close.py` writes the ledger)                                                                |
| `scripts/desk-events.py` | The client for the support bot's live event feed (see Live events)                                                                                                       |
| `scripts/` (rest)        | Plain numbers for the pane, Notion ticket classes, support memory, the send path, local tasks                                                                            |
| `docs/BRIEF.md`          | The brief for an agent that builds a desk for somebody else                                                                                                              |
| `config.example.json`    | Every company id the code reads                                                                                                                                          |

## How a card runs

1. `w` on the pane (or `/desk`) starts the top card.
2. Claude prepares it per the lane recipe and calls `desk_card`: the pane shows the deciding fact, the draft, and the lane's options with hotkeys `a` to `j`.
3. A key press sends the pick as my own message. No dialog covers the pane.
4. Claude executes the pick and calls `desk_close` with the verb. The tool refuses a close without its caption and a defer without a real trigger.
5. The pane ranks again in the background.

Two checks run when Claude ends a turn. A reply that says a message went out while no send ran is sent back. So is a turn that ends on an answered card without a verb.

## Picks run in the background

Since 2026-10-23 a prepared card shows its options on the pane, and a key press records the pick as a file (`scripts/desk-decide.py`, `decisions/<id>.json`) instead of a prompt. `scripts/desk-execute.py` drains the queue without the session: it reads the brief's anchors again (`scripts/deskanchor.py`: the newest message on the thread, the PR's head and review state) and bounces the pick when the world moved, else it sends, marks done, drops or defers and records the verb. The pane shows the last picks with their state (waiting, running, done, bounced, failed) and lists the picks that need the session under NEEDS YOU; `w` on such a card hands it to Claude with the option already chosen, and with auto mode on (`t`) Claude takes them one by one whenever it is idle. A handoff, a run card's go and a PR close run as one headless model run (`claude -p` with Bash, Read, Glob and Grep, no MCP) that gets the brief, its raw material, the lane recipe and the one option and answers with a verdict; `desk-execute.py --rehearse` runs that chain without any outward act. `scripts/deskclass.py` is the one table that says which option is a script, a model run or session work. `luna-send.py` refuses a send under a decision record whose option is not a send, so no background run sends on its own. On a FAST card with a Hermes brief and no validation note, `Validate and draft (unattended)` claims the thread, validates the brief by the `/triage` rules in one headless run, records the validation on the thread's ticket record through `scripts/validation-note.py` (orbot #984; its first line says a person has not read the thread), drafts the reply and puts the card back once with `Send it` first; `scripts/deskplain.py` holds the Plain writes and `scripts/plain-field.py` shows, takes or releases the triage claim. What a brief or a run learned about a tenant or a requester queues in `scripts/desk-harvest.py`; `m` on the pane asks all of it in one memory question. `scripts/desk-score.py` adds the picks per class (ran, bounced, failed, median time from pick to end).

## Who picks the first option

The brief's model has no tools, so it does not get to decide what leads. `scripts/desk-prepare.py` builds the menu and picks the first option from facts it can read (a validation note on the thread, examples the customer named, a reply of ours on top, a defer that already came back). The model ranks that menu and writes one question and one consequence for every option; the pane shows the pair of the option that leads. Three options show: the lead, the best alternative and one way out. Each has a short hint that says who does the work.

With `"autoValidate": true` in `config.json`, a new support thread whose triage brief nobody checked is validated in the background before the card asks anything. `python3 scripts/test_prepare.py` checks the rules without a model.

## The mod's layout: one core, the pane on top

The desk's behaviour lives in a core that draws nothing, so a second surface (the phone desk, below) runs the same desk.

| File                     | What it holds                                                                                                     |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------- |
| `mod/hooks/core/pure.ts` | Constants, the two tool contracts, and the rules that turn the gather's files into the view. No engine.           |
| `mod/hooks/core/desk.ts` | Every action with state: refresh, gather, prepare, pick, close, the live feed. It takes the engine interface `$`. |
| `mod/hooks/register.tsx` | The terminal pane: hooks, keys, the theme and the drawing. It calls the core.                                     |

Rules for a change:

- New behaviour goes into the core. The pane draws and calls.
- A function in the core that takes `$` is a function declaration, never an arrow in a `const`. The engine refuses the second form outside the hooks file.
- Each file declares the atoms it reads or writes, with the same `plugin` and `key` as the core. The engine does not accept an imported atom.
- The core never calls back into the pane with `$`. What the pane adds (its theme) goes through `surface.onConfig` and `look`.

## Plain words on the pane

Every card has a fixed shape. WHY says what put it on the desk, since when, and who waits. DECIDE is the one question. THEN says what the recommended pick sets in motion and what is at stake if nothing happens. The pane shows the three as labelled lines above the fact and the draft, and `desk_card` refuses a card that lacks one. Prepared briefs carry them too.

The pane is read by someone who has not opened the file, often at the end of a long day. A card's fact is one plain sentence under 140 characters. A batch or task draft is at most three numbered lines, each naming the thing in product words, whether it is still true, and the verb. File paths, code names, commit hashes, ids, status values and backticked code go into the file, the close note or the PR. PR numbers, thread refs, ticket ids, dates and amounts stay.

`desk_card` enforces it. It refuses a fact over 140 characters, a draft with more than three numbered items or an item over 220 characters, why, decide or then lines over 160, 160 or 300 characters, and any of these in any of the five fields: a backtick, a file path or a file name with a code extension, a slug path, a UUID, 8 or more hex characters with a digit, camelCase or PascalCase of three or more parts, snake_case, an ALL_CAPS token of six or more letters, kebab-case of three or more parts, a triage status value, or a function call. Links are skipped. The refusal names each word, so Claude rewrites and calls again. A customer reply skips the item cap, not the ban. `desk-prepare.py` gives the same rule to the headless run, whose `checks` and `openChecks` may still carry identifiers.

## Live events

With `"liveEvents": true` in `config.json`, the pane hears about a new Plain thread or a customer message within seconds, not at the next 10-minute gather.

- `desk-events.py poll` asks the support bot's adapter for the events after the stored cursor. It is one `ssh` round trip that runs `curl` on the box, the same path `luna-send.py` takes, so the token never leaves the box. The adapter holds the call up to 20 s and answers as soon as an event lands. Each event goes to `events.jsonl`; `desk-events.py tail` prints the last ones.
- `desk.py --event <json>` puts one event on `cards.json` in well under a second. A new thread gets its `today:<ref>` card at once, ranked like the gather ranks it. A customer message lifts the thread's card. A thread set to DONE loses its `today:` card. A reply or a triage note rewrites the caption.
- The mod runs the loop while the pane is open: poll, apply, redraw, poll again. It waits for a running gather, backs off 60 s after a failed round, and runs in one session per machine. The pane line says `live · last event 12:34Z`, `live · quiet` or `feed off: <reason>`.
- The gather stays the truth. It runs on its own clock and rewrites every card the events touched.
- `desk-events.py poll --stub <file>` reads a feed answer from a file, and `DESK_DIR` points both scripts at a copy of the desk, so a test never touches the live files.

## Pane keys

`1` to `9` select a card (ctrl+↑ / ctrl+↓ walk the list), `w` works it, `a` to `j` pick an option, `v` shows the options past the first three, `s` shows the card's raw status lines, `p` folds the Plain numbers, `h` hides the pane. The pane opens only in the session that ran `/desk-pane`.

## Setup (for a fork)

1. `./install.sh` links `mod/`, `skill/` and `scripts/` into `~/.claude/mods/desk`, `~/.claude/skills/desk` and `~/orbit-scratch/desk`.
2. Copy `config.example.json` to `~/orbit-scratch/desk/config.json` and fill it in.
3. Add `CLAUDE_CODE_PLUGIN_DIRS=$HOME/.claude/mods/desk` to the `env` block of `~/.claude/settings.json`.
4. Set `PLAIN_API_KEY` in your shell environment.

Data (`desk.json`, `cards.json`, caches, `config.json`) lives in `~/orbit-scratch/desk` and never enters the repo.

## Point the desk at other folders

The scripts find every file and folder through one resolver, `scripts/deskconfig.py`. Each folder has an environment variable. Without it the script uses the path in the right column, so a desk that runs there needs nothing.

| Variable          | What it is                                                          | Default                            |
| ----------------- | ------------------------------------------------------------------- | ---------------------------------- |
| `DESK_SCRATCH`    | The scratch root: local ticket folders (`<feature>/issues`), sweeps | `~/orbit-scratch`                  |
| `DESK_DIR`        | The desk folder: `desk.json`, `cards.json`, briefs, caches          | `<scratch>/desk`                   |
| `DESK_CONFIG`     | The company ids                                                     | `<desk>/config.json`               |
| `DESK_LOOP_DIR`   | The agent loop: `state.json`, `sweep-cache.json`                    | `<scratch>/agent-loop`             |
| `DESK_JEV_DIR`    | The loop helpers: the Plain reader, PR health, lane hints           | `<loop>/jev`                       |
| `DESK_ORBIT_REPO` | The app clone                                                       | `~/orbit`                          |
| `DESK_ORBOT_REPO` | The support bot clone (support memory)                              | `~/orbot`                          |
| `DESK_SKILLS_DIR` | The Claude skills folder                                            | `~/.claude/skills`                 |
| `DESK_HERMES_LOG` | The Hermes feedback log                                             | `<scratch>/hermes-feedback/LOG.md` |
| `DESK_SWEEPS_DIR` | The weekly error sweep                                              | `<scratch>/sentry-sweeps`          |
| `DESK_A2A_ENV`    | The A2A hub token file                                              | `~/.orbit-a2a/config.env`          |
| `DESK_AWS_DIR`    | The AWS login caches                                                | `~/.aws`                           |

Set the variables where the scripts start: the shell, the `env` block of `~/.claude/settings.json` for the pane, or the unit of a timer. Then run `./install.sh` again, so it links the scripts and the skill into the new folders. `python3 scripts/deskconfig.py` prints every path and says whether it exists.

A script that needs a folder, a file or a config key stops with one line that names it, for example `desk: loop helpers (jev) missing: /srv/desk/agent-loop/jev (set DESK_JEV_DIR)`. A script that does not need it still runs: without an AWS folder `sso-state.py` prints `no AWS`, and without the support bot clone the gather runs with no support memory.

Not on the resolver yet: `desk-execute.py`, `luna-send.py` and `desk-events.py` (they move with the send path), and the mod, which reads the desk folder at `~/orbit-scratch/desk`.

## The phone desk

`mobile/server.mjs` is a small Node server that runs the same core on its own `$` and serves one page (`mobile/web/index.html`). The page shows the open cards and their prepared briefs. A pick takes two taps and goes through `decide()` in the core, the same call the pane makes.

```sh
cp mobile/config.example.json mobile/config.json   # put your Tailscale login into "allow"
node mobile/server.mjs                              # listens on 127.0.0.1:47600
tailscale serve --bg 47600                          # puts it on your tailnet over HTTPS
```

- It needs Node 23.6 or newer. `mobile/loader.mjs` lets Node load the core's TypeScript as it is, and maps `claude-code` to `mobile/engine.mjs` (the state library for a Node process).
- Access: Tailscale Serve names the caller in a header, and the server admits only a login in `allow`. A request with no such header comes from the machine itself and is refused unless the config says `"local": true`.
- What the phone does: read the desk, start a gather, search the cards, pick an option (one tap, with five seconds for Undo; an option that sends to a customer takes two taps), and write to Claude on the desk host, with a picture or by dictation. A swipe to the right on a row takes the card's first option; a swipe to the left opens the card with the message field. The page installs on the home screen as an app. A pick the scripts run by themselves starts at once. A pick that needs a Claude session stays recorded and waits for the pane.
- What it does not do: start a session, close a card by hand, edit a draft.
- The server gathers only while a phone had the page open in the last two minutes, and only when the desk is due. The marker file of the gather keeps the pane and the server from running one at the same time.
- A new button is one entry in `ACTIONS` that makes one core call. Behaviour never goes into the server or the page.

## One desk on a host

The desk can live on a machine that is always on, so the phone works while the laptop sleeps. One machine then holds the desk folder and runs the gather, the prepare pass and the picks. The laptop is a second surface.

- `config.json` on the laptop names the host: `"deskHost": "<ssh alias>"`. On the host the key stays empty, and `"sendHost"` is `"local"` when the host is also the send host.
- The scratch root has the same path on both machines (on the host, a link at the laptop's path). A path in an argument or in a desk file then means the same file on both.
- A script that changes the desk calls `deskconfig.forward(__file__)` first. On the laptop it runs itself on the host over ssh and pulls the desk folder afterwards. On the host the call does nothing.
- `desk-sync.py tick` runs from the pane every ten seconds: it pulls the host's desk folder, and once a minute it merges the loop state and pushes the laptop's feeds. `desk-sync.py` lists what belongs to which machine.
- `sh install-beat.sh` (macOS) starts a launchd job that runs the same tick once a minute, so the host has the laptop's loop state and feeds while no pane is open. `sh install-beat.sh remove` stops it.
- The loop state has two writers (the agent loop on the laptop, the desk on the host). The sync merges it field by field against the copy of the last sync.
- `<desk>/.env` holds what belongs to one machine alone: a key, a folder variable.
- The phone server on the host gets `"gather": "always"` and `"home"` in `mobile/config.json`.

```sh
python3 scripts/check-linux.py            # here, on a Linux machine
python3 scripts/check-linux.py --docker   # in a python:3.12 Linux container
```

The check builds a made-up desk in a temporary folder, points every variable there, and runs `desk.py`, `desk-prepare.py`, `test_prepare.py` and `sso-state.py`. Plain, GitHub, Jev, Superset, A2A and the model are stubs. `open`, `pbcopy`, `afplay`, `ssh` and the other Mac tools are traps: a call fails the check. It also checks that a missing folder or key stops a script with one line, and that no script outside the resolver names a home path. `--desk <folder>` uses a copy of that folder instead of the made-up desk.

## What you must replace

The sources in `desk.py` are mine: an agent loop with a `state.json`, a terminal reader, a lane classifier, a support bot with its own memory repo and send path, a weekly error sweep. Each is one block in `desk.py` and one recipe in `CARDS.md`. Keep `add()`, the verbs, the deferral rules and the ranking; swap the sources for yours.

Names of customers and teammates and all ticket numbers in the comments are replaced with neutral ones. The dates and the lessons are real.

## Checks

```sh
claude plugin validate mod
claude plugin test mod
python3 scripts/test_prepare.py
python3 scripts/test_thread.py
python3 scripts/check-linux.py
node --test mobile/test/server.test.mjs
```

## License

MIT
