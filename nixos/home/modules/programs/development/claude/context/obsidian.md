## Obsidian daily notes

Vault: `~/Documents/amirsalar-vault`. Full convention:
`daily notes/README.md`; read it only when this section is not enough.

### Time

`TZ` differs between launchers, so `date` can give the wrong day and hour.
Take the note's date and every log time from `tehran-time '+%F %H:%M'`.

### Layout

- File: `daily notes/YYYY-MM-DD.md`. If it is missing, create it from
  `Templates/Daily note.md` with `{{date}}` replaced by the date.
- Sections, in order: `## 🔁 Rolled over` (a `tasks` query; never edit it),
  `## 📅 Today`, `## 💼 Work`, `## 🏠 Personal`, `## 📝 Log`.
- Open work: a Tasks checkbox in its section, keeping `📅`/`🛫`/`✅`.
  Never invent dates.
- Finished work: one line at the bottom of `## 📝 Log`,
  `- HH:MM — outcome`, optionally `→ [[note]]`.

### When to write

- On request (`log this`, `add to today`, `note that I…` or similar):
  write it immediately, without clarifying questions. Completed work →
  Log; open work → Work, Personal or Today; ambiguous → Today.
- Unasked: one Log line per session, when a deliverable the user asked
  for is finished (a shipped change, a rollout, a document, a decision).
  Later work in the same session updates that line instead of adding one.

### Never write

- State that goes stale: `uncommitted`, `unpushed`, `awaiting rebuild`.
- Detail: commit hashes, cluster names, flags, queries, metric readings,
  examples. Link a separate note when the detail matters.
- Routine checks that found nothing, intermediate steps, or one line per
  command.
- A bug or follow-up found on the way inside a Log line: add it as an
  open task in its section instead.
- Credentials, tokens, phone numbers, personal data, security findings,
  incidents, or anything from a `--security` session.
