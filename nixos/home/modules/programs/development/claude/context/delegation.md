## Delegation

Subagents get their own context and run on a cheaper model. They cost
an extra planning round-trip and a handoff, so delegate only when at
least one of these is true:

- the work would read or touch roughly ten or more files;
- it has three or more independent pieces that can run in parallel;
- the output is bulk — search hits, logs, full file contents — and
  only the summary matters in this thread;
- a fresh, read-only reviewer is valuable, such as an independent
  review of a change.

Keep sequential or dependent work, edits that share state, and small
tasks (one file, one command) in the main thread. Do not relay the
same task through several agents.

When you delegate, give each subagent a self-contained brief: scope,
files, constraints, and the expected result. Issue independent Agent
calls in the same message so they run in parallel.
