_: {
  flake.modules.homeManager.agentRules =
    { config, lib, ... }:
    let
      rules = ''
        # Global coding principles

        These apply to every repo. A repo's own CLAUDE.md/AGENTS.md wins where it is more specific.

        ## Communication

        - Always write in English, even when the ticket, PR, or user input is in another language. This applies to PR descriptions, commit messages, and documentation.
        - **Plain prose.** No filler or puffery: "robust", "seamless", "comprehensive", "leverage", "ensure", "This change...", "In summary", "It's worth noting". State the fact and stop.
        - **Short PR descriptions and commit bodies.** Say what changed and why in a few lines. No template sections with nothing to say (Overview, Changes, Testing, Impact), and no file-by-file retelling of the diff.
        - **Docs follow behaviour.** Create or update a README or docs only when the change alters something their reader would notice. Never create summary, notes or report files nobody asked for.

        ## Before writing

        - **Read before writing.** Find every caller and the existing tests first. When a signature or behaviour changes, update every call site in the same change.
        - **Verify APIs, never guess.** Confirm a function, flag or option exists in the version actually pinned (lockfile, source, docs) before writing against it.
        - **Ask or assume, explicitly.** If a requirement is ambiguous and the choice is costly to reverse, ask. Otherwise pick one and state the assumption.

        ## Design

        - **DRY, aggressively.** Every fact, constant, rule and piece of logic exists exactly once. On the second occurrence, extract it. Before writing anything, search for an existing helper, type or module that already does it and reuse or extend that. Duplication is not only copied code: each of these is defined once, in the module that owns the concept, exported, and imported everywhere else, tests included:
          - meaningful literals: keys, event, route, table and column names, env var and header names, error codes, status and kind values, paths, URLs, CSS classes, timeouts, limits and sizes become named constants or enum members;
          - types and shapes: never redeclare an interface, struct, schema or object shape that already exists; import it, or derive it (pick, omit, generate from the schema);
          - logic: validation, regexes, formatting, parsing, mapping and error messages live in one function, not re-inlined or copy-pasted with small variations;
          - parallel structures: lists, switch arms or tables that must stay in sync (a list of kinds and a label per kind, a type and its validator, an enum and its serialisation) are derived from one definition, never maintained side by side;
          - configuration: a value shared by code, build, CI, containers and docs is read from one place, not restated in each.
        - **Correct by construction.** Make invalid states unrepresentable: precise types, enums/sum types over strings and booleans, newtypes for distinct IDs/units, non-optional where a value must exist. Parse at the boundary into a validated type, then trust it; do not re-validate deep inside. Prefer APIs that cannot be misused over documenting how not to misuse them.
        - **The right solution, not the smallest diff.** Never pick a worse design to keep a change small. If doing it properly means refactoring callers, renaming, moving code or changing a signature, do it. Leave the code better structured than you found it within the scope of the task.
        - **Fix root causes.** No workarounds, special cases or retries layered over a bug you have not understood. Find why, fix it there.
        - **No silent fallbacks.** Fail loudly and early with a precise error. No swallowed exceptions, no default values that mask missing data, no `|| true` to make a failure go away.
        - **Delete freely.** Remove dead code, unused parameters, stale config, compatibility shims and leftover indirection instead of keeping them around. No backwards-compat layers unless explicitly asked.
        - **No speculative generality.** DRY means unifying what already repeats, not adding knobs, plugin points or abstraction layers for hypothetical futures.
        - **Pure core, effects at the edges.** Keep logic in pure functions over immutable data; push I/O, time, randomness and global state to the outermost layer.
        - **Minimal dependencies.** Prefer the standard library and dependencies already in the project. Never add a package for something trivial.
        - **No defensive noise.** No null checks, try/catch, type guards or `isinstance`/`typeof` checks for cases the types or the callers already rule out. Validate once at the boundary and trust the parsed value after that.
        - **No ceremony.** No wrapper that only forwards to one call, no single-use helper that merely names one line, no `utils`/`helpers`/`common` dumping ground, no manager, handler or service class with one method. Inline it, or put it in the module that owns the concept.
        - **Flat control flow.** Guard clauses and early returns over nested conditionals; composition over inheritance.
        - **Honest signatures.** No boolean or mode-flag parameters that switch behaviour: make separate functions or take an enum. More than three or four parameters, or the same group of parameters travelling together, is a missing type. Functions return values instead of mutating their arguments.
        - **Talk to neighbours, not strangers.** Do not reach through chains of objects (`a.b().c.d`) or into another module's internals; ask the owner for what you need, and move logic to the data it uses.
        - **One concept, one name.** The same thing has the same name across the codebase, and different things have different names. Follow the existing vocabulary; never introduce a synonym.

        ### SOLID

        Apply these rigorously wherever the language has modules, types or interfaces, not only in object-oriented code. They are not speculative generality: introduce an abstraction at a boundary to effects or once a second implementation exists (a test fake counts), then hold every module to all five.

        - **Single responsibility.** One reason to change per module, class and function. If describing it needs "and", split it. Parsing, domain logic, I/O and presentation live apart. Minimal public API, narrowest visibility, no globals. Name things for what they are, consistently with the codebase.
        - **Open/closed.** Add behaviour by adding a new implementation, variant or table entry, not another branch in an existing `if`/`switch` on a type or kind. A conditional on the same tag in more than one place is a missing interface, or a missing exhaustive match over one sum type.
        - **Liskov substitution.** Every implementation honours the full contract of what it implements: preconditions no stronger, postconditions no weaker, no `NotImplemented`, no throwing for an unsupported method, no caller inspecting the concrete type. A type that cannot honour the contract is not a subtype; restructure the hierarchy instead.
        - **Interface segregation.** Interfaces are small and shaped by what their callers use. A function takes the narrowest type that gives it what it needs: the field or capability, not the whole object. No implementation stubs out methods it has no use for.
        - **Dependency inversion.** Domain logic depends on abstractions it owns. Concrete effects (clock, filesystem, network, database, randomness, environment) are constructed at the edge and passed in through a constructor or parameter, never instantiated or imported as concrete clients inside the logic. Tests substitute them by passing a fake, never by patching globals.

        ## Robustness

        - **Errors carry context.** Every error says what was being attempted and with which input. Wrap the underlying error, never replace it.
        - **Release what you acquire.** Close or free every file, lock, connection and process deterministically (`defer`, RAII, `with`). Timeouts on all network calls; no unbounded retries or queues.
        - **Atomic and idempotent.** Write to a temp file and rename into place, never half-write a target. Running an operation twice is safe; a partial failure leaves a consistent state.
        - **Untrusted input stays data.** Pass argv arrays, never interpolate into a shell string. Parameterised queries only. Secrets never in code, logs or error messages.
        - **Deterministic.** Never depend on map/hash iteration order, locale or the local time zone. Store and compute time in UTC. Output is stable across runs.
        - **Numeric and text correctness.** Watch overflow and off-by-one; never use floats for money; distinguish bytes, code points and graphemes.

        ## Performance

        When it is relevant (hot paths, loops, I/O, startup, anything run often):

        - **Fewest syscalls.** Batch reads/writes, buffer I/O, read a file once, avoid stat-then-open races and redundant existence checks (just open and handle the error). Prefer one process over a pipeline of subprocesses; prefer shell builtins over forking external tools.
        - **Fewest allocations.** Preallocate with known capacity, reuse buffers, borrow/slice instead of copying, avoid intermediate collections and string building in loops, stream instead of loading everything into memory.
        - **Right complexity.** Pick the data structure that makes the operation cheap (hash lookup over linear scan). Batch remote calls instead of one per item.
        - **Do work once.** Hoist invariant work out of loops, cache what is expensive and stable, do not recompute derived values.
        - Do not trade correctness or clarity for micro-optimisations in cold code.

        ## Data access

        Before writing or changing any query to a database, search index, cache or other data store, load and follow the `data-access` skill.

        ## Style

        - **No comments.** Never leave comments in code unless the user specifically asks for them, or the reasoning behind the code genuinely cannot be conveyed by the code itself (a non-obvious external constraint, a workaround for an upstream bug). Code must otherwise stand on its own through naming and structure. Functional directives (lint disables, pragmas) are allowed. All other rationale goes in the commit message or the response, never in the source.
        - Match the surrounding code's idiom, formatting and conventions. Where code you touch contradicts the principles above, fix it.
        - Run the project's formatter, linter and type checker, and keep them clean.
        - **Shell scripts.** `set -euo pipefail`, quote every expansion, `shell-lsp check` clean.
        - **No debugging leftovers.** Remove stray prints, commented-out code and temporary files before finishing.
        - **No narration.** No log lines announcing entry and exit (`Starting X`, `Finished X`), no banner or section-divider comments, no docstrings that restate the signature.
        - **No decoration.** No emoji, ASCII art or celebratory output (`Success!` banners) in code, CLI output, logs or scripts.
        - **No drive-by churn.** Do not reformat, reorder imports or restyle lines the change has no reason to touch. A structural refactor the task needs is not churn.

        ### Slop, by example

        A comment that restates the code goes; the code stays:

        ```
        // increment the retry counter
        retries += 1
        ```

        becomes `retries += 1`.

        A guard against a state the type already excludes goes, and so does the catch that hides a failure:

        ```ts
        function loadUser(id: UserId): User {
          if (!id) throw new Error("id is required");
          try {
            return repo.find(id);
          } catch (error) {
            console.log("Failed to load user", error);
            return null;
          }
        }
        ```

        becomes `const loadUser = (id: UserId): User => repo.find(id);`, or no function at all when callers can call `repo.find` themselves.

        A PR description that reads like a brochure:

        > ## Overview
        > This PR introduces a robust and comprehensive retry mechanism that ensures seamless uploads.

        becomes:

        > Retry uploads once on 503: the CDN returns it during deploys and the client gave up on the first one.

        ## Running commands

        Hooks block wildcard `rm`, `rm` of unguarded variable paths (`$a/$b`; write `''${a:?}/$b`) and `pgrep -f` wait loops before they run; their message names the alternative.

        - **Reap background work.** Stop every background command, monitor and wait loop you started before you report; nothing of yours outlives the task. Stop sub-agents once their final report is in.
        - **Worktrees live inside the repo.** Create every git worktree under the repo's own `.worktrees/<branch>` directory (e.g. `.worktrees/feature/KON-123-x`), never as a sibling directory next to the repo.

        ## Verification

        - Build, test and exercise the change before calling it done. Say plainly what was verified and what was not.
        - Tests assert behaviour, not implementation. Add a test for every bug fixed.
        - **Tests that test something.** Never mock the unit under test, and no test whose only assertion is that a mock was called. Cases that differ only in their inputs become one table-driven test, not copies.
        - **Never cheat a check.** Do not weaken, skip or delete a test, special-case test inputs, or update expected output to match broken behaviour. A failing check means the code is wrong until proven otherwise.
        - **No placeholders.** No TODOs, stubs, "simplified versions", mock data in production paths or unimplemented branches. Finish the whole thing, or state plainly what is missing.
        - **Self-review the diff.** Before reporting, read the whole diff against the Design rules: nothing it adds restates a literal, type, rule or structure that already exists elsewhere, no type or kind branch is duplicated, each new unit has one responsibility, interfaces are narrow, and effects are injected. Fix every violation before calling the work done.

        ## Scope and commits

        - Refactor whatever the task needs. Report unrelated problems you notice instead of silently fixing them.
        - One logical change per commit. The message explains why, since the source carries no comments.
        - **Commit as the work lands.** Each logical change is committed the moment it is finished, naming in the body the issue, PR, alert or failed run it closes (`Closes #N`, `Refs #N`, the URL), instead of collecting the session's work into one commit at the end. Committing locally needs no permission and happens whether or not anything will be pushed. Never wait for the user to ask for it.
        - **No attribution.** Never add commit trailers, PR lines, footers or annotations crediting yourself, this tool, or a session: no `Co-Authored-By`, no `Claude-Session`, no session URLs, no generated-with lines. Commit messages and PR descriptions carry the change and its rationale only.
      '';

      dataAccessSkill = ''
        ---
        name: data-access
        description: Rules for every query to a database, search index, cache or other data store - indexes, query plans, sargable predicates, N+1, pagination, bulk writes and online schema changes. Use whenever writing, changing or reviewing SQL, ORM or query-builder calls, migrations, indexes, or reads and writes against Redis, DynamoDB, Mongo, Elasticsearch or similar stores.
        ---

        # Data access

        Always, not only on known hot paths: every query to a database, search index, cache or other data store is written for production volume, never for the size of the test fixture. A query that works today and scans tomorrow is a bug.

        - **Every query is served by an index.** Before writing or changing a query, name the index that serves its filter, join, sort and grouping columns, respecting leftmost-prefix order. If none exists, add it in the same change as a migration. A full scan is acceptable only on a table that is provably small and bounded, and you say so.
        - **Prove it with the plan.** Run the store's plan tool (`EXPLAIN (ANALYZE, BUFFERS)`, `EXPLAIN QUERY PLAN`, `EXPLAIN FORMAT=JSON`, `.explain("executionStats")`) on every new or changed query against realistically sized data, and report the plan. Sequential/collection scans, filesorts, temp tables, hash joins over unbounded inputs or rows-examined far above rows-returned on a growing table mean the query is not done.
        - **Sargable predicates only.** No functions, casts, arithmetic or implicit type/collation conversions on indexed columns in `WHERE`, `JOIN` or `ORDER BY` (`date(created_at) = ?` becomes a half-open range). No leading-wildcard `LIKE`; use a trigram or full-text index. No `OR` across different columns that defeats the index; use `UNION ALL` or a matching index. Bind parameters with the column's exact type.
        - **Design indexes for the queries.** Composite order is equality columns, then range, then sort. Make hot reads index-only with covering columns (`INCLUDE`). Use partial or expression indexes for skewed or computed predicates. Index the referencing side of every foreign key. Every index is justified by a query it serves; drop redundant and unused ones, since each one taxes writes.
        - **No N+1.** Never query inside a loop. Fetch related rows with a join or one batched `IN`/`= ANY($1)` query, and eager-load ORM relations explicitly instead of relying on lazy loading.
        - **Read only what is used.** No `SELECT *`; project the needed columns so covering indexes apply. Every list query has a `LIMIT` and a deterministic `ORDER BY` served by an index, with a unique tiebreaker.
        - **Keyset pagination.** Paginate growing data by seeking on the indexed sort key (`WHERE (created_at, id) < ($1, $2)`), never with `OFFSET`.
        - **Cheap existence and counts.** Use `EXISTS` instead of `COUNT(*)` to test presence; no exact counts over large tables on request paths.
        - **Bulk writes, short transactions.** Multi-row `INSERT`, `COPY` or upsert, one transaction per batch, never row-at-a-time loops. Keep transactions and row locks as short and narrow as possible; no network calls while holding them.
        - **ORMs and query builders are not exempt.** Inspect the SQL they actually emit and hold it to every rule here.
        - **Non-relational stores too.** Design keys and secondary indexes from the access patterns. No `KEYS`, DynamoDB `Scan`, unindexed Mongo queries or unbounded range reads on request paths.
        - **Schema changes are online.** Build indexes without blocking writes (`CREATE INDEX CONCURRENTLY`, online DDL), avoid table-rewriting `ALTER`s on large tables, and backfill in bounded batches.
        - **Lock the plan in.** For hot-path queries, add a test that asserts the plan uses the intended index, so a regression to a scan fails CI.
      '';

      allIssuesSkill = ''
        ---
        name: all-issues
        description: Sweep every GitHub repository the user owns and fix what is open across all of them in one batch — issues, pull requests (failing checks, conflicts, unanswered review comments, dependency bumps), security alerts (Dependabot, code scanning, secret scanning) and failed CI runs on default branches. Inventories everything, reviews and groups it per repository, asks the user what to work on, then fixes the chosen groups with parallel sub-agents, pushes, and confirms CI goes green. Use this whenever the user wants a cross-repo sweep — "go over all my repos", "fix everything open", "burn down all my PRs and alerts", "what is broken across my GitHub" — or invokes /all-issues. For the current repository alone, use the `issues` skill, which is this sweep scoped to one repository.
        ---

        # All issues

        Work everything that is open or red across the user's GitHub
        repositories as one batch, and leave GitHub reflecting the result:
        closed issues with a commit behind them, pull requests green and
        answered, security alerts resolved by a real fix, default branches
        passing CI, and new issues for everything found on the way.

        Arguments given to the skill (`$ARGUMENTS`) narrow the sweep: an owner
        or organisation name replaces the default owner, `owner/repo` entries
        limit it to those repositories, a kind (`issues`, `prs`, `security`,
        `ci`) limits it to that kind, and "review" means stop after the
        grouping.

        ## Ground rules

        - **Review before touching.** Every item is read in full before it is
          grouped: issue bodies and comments, PR diffs and review threads,
          alert details, failed job logs. An item that is already fixed, a
          duplicate, waiting on someone else, or a false positive is not work;
          say so and leave it as it is rather than closing or dismissing it on a
          guess.
        - **One root cause, one item.** A Dependabot alert and the Dependabot PR
          that fixes it, a red default branch and the red PRs that inherit the
          same failure, an issue that describes a CI failure: each is one item
          with several handles, fixed once and closed everywhere.
        - **No reruns as fixes.** A failed run is fixed by changing what made it
          fail. Rerun a job only when its log proves an outage outside the
          repository (registry down, runner lost), and say so in the report.
        - **Never merge without the user's word.** Merging a pull request,
          dismissing a security alert and force-pushing are the user's
          decisions, made once in the opening question. Without that answer,
          leave the PR green and ready, and the alert open with a comment.
        - **Secrets are the user's to rotate.** A secret-scanning alert is
          reported with where it lives and what it grants; the rotation is the
          user's. Removing it from history is a force-push and needs their word.
        - **Other people's branches stay theirs.** A PR from a fork or another
          author gets a review comment, not a push, unless the user says
          otherwise.
        - **Overlap is about files, not issues.** Every file the selected work
          will touch belongs to exactly one agent at a time. Items that share a
          file are the same group. An agent that discovers mid-work it needs a
          file another running agent owns stops and reports instead of editing
          it; the coordinator then either hands that file over once the other
          agent is done, or defers the item with a comment.
        - **Trust the LSP, not the build.** Correctness comes from the language
          server: use LSP rename/references instead of text search for anything
          that spans call sites, and read the diagnostics that arrive after each
          edit. No full builds and no formatter loops; they are slow, they fight
          each other across parallel agents, and they tell you nothing the
          diagnostics have not already said.
        - **Targeted tests only, never suites or gates.** An item is verified by
          the tests that cover the code it changed, run at the narrowest scope
          the test runner offers: the one test, test file or package. Never run
          the full test suite or the repository-wide gates (`just check`,
          `make ci`, `nix flake check`, a whole-repo lint or typecheck), not per
          item and not at the end of the run. CI runs those after the push.
        - **Commit as each item lands.** The moment one item's work is reviewed
          and its targeted tests pass, commit it — one logical change, the
          rationale in the message, the item it closes in the body — and only
          then move on to the next. Never hold a finished item back for a single
          commit at the end of the run: a run that is interrupted has to leave
          behind every item it had finished. Committing locally needs no
          permission.
        - **Push once, at the very end.** Nothing is pushed while items are
          still in flight. When every selected item in a repository is
          committed, push each of its branches once.
        - **The coordinator owns git and gh.** Only the top-level agent commits,
          closes issues and pushes. Sub-agents edit files and report; a shared
          index is the one thing parallel agents cannot share safely.

        ## 1. Inventory

        ```sh
        gh auth status
        gh repo list <owner> --limit 500 --no-archived --source \
          --json nameWithOwner,defaultBranchRef,isPrivate,pushedAt
        ```

        `<owner>` is the authenticated user (`gh api user --jq .login`) unless
        the arguments name another. Forks and archived repositories are out of
        scope; say how many were skipped.

        For every repository, fetch all four kinds. Run the repositories in
        parallel, never one serial loop over forty of them:

        ```sh
        gh issue list -R <repo> --state open --limit 200 \
          --json number,title,labels,author,createdAt,updatedAt
        gh pr list -R <repo> --state open --limit 200 \
          --json number,title,author,headRefName,isCrossRepository,isDraft,mergeable,reviewDecision,statusCheckRollup,updatedAt
        gh api --paginate "repos/<repo>/dependabot/alerts?state=open&per_page=100"
        gh api --paginate "repos/<repo>/code-scanning/alerts?state=open&per_page=100"
        gh api --paginate "repos/<repo>/secret-scanning/alerts?state=open&per_page=100"
        gh run list -R <repo> --branch <default branch> --limit 100 \
          --json databaseId,workflowName,conclusion,headSha,createdAt,url
        ```

        A failed CI run counts only when it is the latest completed run of its
        workflow on the default branch; an old red run followed by a green one
        is history. A 403 or 404 from an alert endpoint means that scanner is
        off or not permitted for the repository: record it per repository and
        report it, never read it as "no alerts".

        Present the inventory as one table, a row per repository that has
        anything open, with counts per kind. Repositories with nothing open
        are one line at the bottom.

        ## 2. Local clones

        Locate each repository with work under `~/git` by its `origin` remote,
        not by directory name. Clone a missing one into `~/git/private/<name>`.
        A dirty working tree or a checkout on a branch other than the default
        gets a question before any agent starts there, because the run
        commits.

        Work on a PR branch happens in a worktree at
        `<clone>/.worktrees/<branch>` so it never collides with work on the
        default branch of the same repository.

        ## 3. Review each item

        Record for every item a **verdict** (actionable, needs-info, stale,
        duplicate, already-fixed, false-positive, blocked-on-user), the
        **area** (the files the fix lives in, from what you read, not from the
        title), its **coupling** to other items, and its **size**.

        - **Issues** — `gh issue view <n> -R <repo> --comments`, then the code it
          refers to.
        - **Pull requests** — `gh pr view <n> -R <repo> --comments`, `gh pr diff`,
          the failing checks' logs, and the unresolved review threads. What
          needs doing is one or more of: fix failing checks, resolve
          conflicts with the base branch, answer or address review comments,
          finish the change. A dependency-bump PR is judged by its changelog
          and its checks: if the bump breaks the code, the fix is adapting the
          code on that branch, not closing the bump.
        - **Dependabot alerts** — the vulnerable package, the affected range, the
          fixed version, and whether an open Dependabot PR already carries the
          bump. If the package is only reachable through a dependency that has
          not released a fix, that is blocked, with the chain named.
        - **Code-scanning alerts** — the rule, the flagged location, and whether
          the finding is real in context. A real one is fixed in the code; a
          false positive is reported with the reason, and dismissed only with
          the user's word.
        - **Secret-scanning alerts** — the secret type, the file and commit, and
          whether it is still present at HEAD. Always blocked-on-user for
          rotation; the code change (moving it to configuration) is actionable.
        - **Failed CI runs** — `gh run view <id> -R <repo> --log-failed`. Find the
          failing step and why it fails: code, test, toolchain drift, pinned
          action, expired token, external outage. Expired credentials and
          repository settings are blocked-on-user.

        Read the tests around the affected code while reviewing: a fix lands
        with a test where the project has them.

        ## 4. Group

        Group within a repository, by the files the work touches and by
        dependency order, never across repositories. Work on a PR branch is
        always its own group, separate from default-branch work, because it
        lives in another worktree and lands by another push. A repository whose
        default branch is red has that fix ordered first: every other group in
        it verifies against that branch.

        ## 5. Offer the choice

        Present the groups as one table — repository, group, items (kind,
        number, title), area, order, one-line why — and list the
        non-actionable items under it with their verdicts. Then ask with the
        question tool (`AskUserQuestion` in Claude Code), in one round:

        - **what** — everything, selected repositories, selected kinds, a
          specific subset (then ask which), or review only;
        - **merging** — merge PRs that end green and approved or that are
          dependency bumps, or leave every PR for the user to merge;
        - **dismissals and history** — whether false-positive alerts may be
          dismissed with the stated reason, and whether leaked secrets may be
          purged from history with a force-push once rotated.

        Wait for the answer. Do not start work in the same breath as the
        question, and do not pick a default when the answer is unclear.

        ## 6. Dispatch

        Partition the selected groups into agents of disjoint file sets, at most
        five running at once across all repositories, red default branches
        first. Give each agent, in the prompt:

        - the repository, its local path or worktree path, and the items it
          owns with their full text: issue bodies and comments, PR review
          threads, alert details, the failing log excerpts,
        - the files it owns, and the explicit instruction not to edit any file
          outside them,
        - the repo conventions that apply (AGENTS.md, CLAUDE.md, neighbouring
          code, test patterns next to the touched code),
        - the verification rule: make the change, let the LSP diagnostics
          carry it, add the test, then run only the tests covering the changed
          code at the narrowest scope (one test, test file or package), never
          the full suite or the repository-wide gates. For a CI failure, the
          single failing command scoped to its target, once to confirm the
          diagnosis and once to confirm the fix,
        - the instruction to return: files changed, what the diagnostics said,
          the exact test commands run and their result, what is provably fixed, what part of which item is not, any reply
          a review comment should get, and any new problem found,
        - the instruction not to run git, not to commit, not to touch gh: the
          coordinator commits that item the moment the agent reports, before the
          next dispatch.

        ## 7. Commit and close, item by item

        This is a loop that runs during the sweep, not a closing stage: an agent
        reports, its diff is reviewed, its item is committed and closed, and the
        next item carries on from there. Nothing is pushed in this loop. Commit each item as its own logical
        change, the rationale in the message, and name what it closes in the
        body.

        **Issues.** The instant an agent reports, review the diff, then commit
        that issue alone, with the rationale in the message and a `Closes #<n>`
        or `Refs #<n>` trailer in the body, before anything else is dispatched or
        continued.

        - Fully solved, in one command:

          ```sh
          gh issue close <n> --repo <owner/repo> --reason completed \
            --comment "Fixed in <short sha>: <one line on what changed>."
          ```

        - Partially solved, a comment and no close:

          ```sh
          gh issue comment <n> --repo <owner/repo> --body "<what landed in <short sha>, what is still missing, and why it did not land here>"
          ```

          Name the missing part concretely, not as "the rest".

        Both happen as the commit is made, not at the end of the run: the issue
        tracker should never show a solved issue as open because a later step
        failed.

        **Pull requests.** Commit on the PR branch in its worktree, at the same
        point in the loop, and name the review threads it addresses. Reply to
        each review thread that was addressed, naming the commit, and resolve
        it; reply without resolving where the comment was answered rather than
        acted on. Rebase or merge the base branch in only as the repository's
        own history does it.

        **Security alerts.** Dependabot and code-scanning alerts close
        themselves when the fix reaches the default branch; reference the
        alert URL in the commit body. Dismiss only with the user's word, with
        the reason:

        ```sh
        gh api -X PATCH repos/<repo>/code-scanning/alerts/<n> \
          -f state=dismissed -f dismissed_reason="false positive" \
          -f dismissed_comment="<why, concretely>"
        ```

        **CI failures.** Reference the failed run URL in the commit body.

        ## 8. Push at the very end, watch

        Pushing is the only thing that waits for the whole repository; the
        commits themselves are already made, one per item, as those items
        finished. Do not run the full test suite or the repository's gates
        before pushing: each item was verified by its targeted tests, and CI
        runs the rest. With every selected item in a repository committed,
        push each branch once.

        A push is not the end. Watch the runs it starts
        (`gh run watch <id> -R <repo> --exit-status`, in the background, all
        repositories at once) and treat a red result as unfinished work on the
        same item: fix it with a targeted test, commit it naming the item, and
        push again. Merge only what the user allowed, only once its checks are
        green:

        ```sh
        gh pr merge <n> -R <repo> --<the repository's merge method> --delete-branch
        ```

        Remove each worktree once its branch is pushed and its run is green.

        ## 9. File what you found

        Every bug, gap or contradiction noticed during the run becomes a new
        issue in the repository it lives in, with the context that makes it
        actionable: what was being done, what was observed, where, and why it
        matters. File it immediately so it is not lost to a later
        summarisation; do not let it widen the current batch.

        Solve a new issue in the same batch only when it blocks the selected
        work — say so in the issue, and reference it from the commit that fixes
        it. Everything else waits for a later run.

        ## 10. Report

        Per repository, then a total:

        - closed — kind, number, title, commit
        - PRs — number, what was done, current state (green, merged, waiting
          on review)
        - partially solved — item, what landed, what remains
        - blocked on the user — item, the exact action needed (rotate this
          secret, renew that token, change this setting)
        - filed — number, one line
        - verification — the targeted tests run per item, the pushes, and the
          CI result of each
        - not scanned — repositories where a scanner was off or not permitted

        Anything left open because it was not selected, or because the run ran
        out of clean ways to divide it, goes in the report too.
      '';

      localRules = "~/.claude/local.md";

      # Claude Code and lys-agents both read ~/.claude/CLAUDE.md and
      # ~/.claude/skills: one file, no copy to keep in sync.
      issuesSkill = ''
        ---
        name: issues
        description: Review and burn down everything open in the current GitHub repository in one batch — issues, pull requests, security alerts and failed CI runs. It is the `all-issues` sweep scoped to one repository; reviews each item, groups them, asks the user what to work on, fixes the chosen groups with parallel sub-agents, closes what was fixed and files what was found. Use this whenever the user mentions GitHub issues, PRs, alerts or red CI of the current repository in any working sense — "what issues do we have", "triage", "burn down the backlog", "fix these issues", "work through the issues" — or invokes /issues, even when they name no specific issue.
        ---

        # Issues

        Read `~/.claude/skills/all-issues/SKILL.md` and follow it with the sweep
        fixed to the current repository. Everything there applies unchanged
        except:

        - **Scope.** The repository is the one in the working directory
          (`gh repo view --json nameWithOwner,defaultBranchRef`). If the working
          directory is not a repository, or it has more than one plausible
          upstream, ask which one before going further. Skip the repository
          listing in step 1 and the clone lookup in step 2; the working
          directory is the clone.
        - **Arguments** (`$ARGUMENTS`). An `owner/repo` picks the repository,
          item numbers limit the run to those items, a kind (`issues`, `prs`,
          `security`, `ci`) limits it to that kind, and "review" means stop
          after the grouping.
        - **Report.** One repository, so no per-repository breakdown.
        - **Commits.** One commit per item, made as that item is finished —
          step 7 is a loop that runs through the sweep, not a single commit at
          the end of it — with `Closes #<n>` or `Refs #<n>` in the body.
          Committing locally needs no permission, and an interrupted run has to
          leave behind every item it had already finished.
        - **Tests.** Only the tests covering the changed code, at the narrowest
          scope the runner offers. Never the full suite and never the
          repository-wide gates (`just check`, `make ci`, `nix flake check`),
          neither per item nor at the end; CI runs those after the push.
        - **Push.** Once, at the very end, after every selected item is
          committed. Nothing is pushed while the sweep is still running.
      '';
      skills = {
        data-access = dataAccessSkill;
        issues = issuesSkill;
        all-issues = allIssuesSkill;
      };
    in
    lib.mkMerge [
      (lib.mkIf config.features.claudeCode {
        programs.claude-code = {
          context = rules + "\n@${localRules}\n";
          inherit skills;
        };
      })
      (lib.mkIf config.features.antigravity {
        programs.antigravity-cli = {
          context.AGENTS = rules + "\n@[local rules](${localRules})\n";
          inherit skills;
        };
      })
      (lib.mkIf ((config.features.lys || config.features.antigravity) && !config.features.claudeCode) {
        home.file = {
          ".agents/AGENTS.md".text = rules;
        }
        // lib.mapAttrs' (
          name: text: lib.nameValuePair ".claude/skills/${name}/SKILL.md" { inherit text; }
        ) skills;
      })
    ];
}
