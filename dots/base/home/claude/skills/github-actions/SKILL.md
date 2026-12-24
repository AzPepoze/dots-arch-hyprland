---
name: github-actions
description: Facts about GitHub Actions CI and release workflows (skipping needless runs, path filters, concurrency, caching, tags, re-runs, checkout, artifacts, logs, runners) and the gh commands around them. Use when writing, fixing or testing a workflow, when tagging a release, when a CI job fails, or when CI runs too often or too long.
---

# github-actions

Proven facts, one per bullet, each with how it was seen. Package building facts live in the `linux-packaging` skill.

## Run only when needed

Each workflow and job runs only for changes that can alter its result. Any other change, such as a docs edit, starts nothing. Check this whenever you write or edit a workflow.

- **Run by folder:** a build or test workflow lists in `paths` the folders and files its result depends on. It runs when at least one changed file matches.
  - Read the repo first to find them: source and test folders, build files, lockfile, scripts the workflow calls, and the workflow file itself.
  - A change to a file missing from the list does not start the workflow, so update the list when a folder is added or moved.
  - Example (use the repo's real names):
    ```yaml
    on:
      push:
        branches: [main]
        paths:
          - 'src/**'
          - 'tests/**'
          - '<build file>'
          - '<lockfile>'
          - '.github/workflows/<this file>.yml'
    ```
  - `paths-ignore` is the reverse: it skips the workflow when every changed file matches.
  - One event takes only one of the two. To mix, use `paths` with `!` patterns after the positive ones.
  - `push` and `pull_request` can share one list with a YAML anchor: `paths: &name` on the first, `paths: *name` on the second.
    - Source: https://docs.github.com/en/actions/reference/workflows-and-actions/reusing-workflow-configurations
  - Path filters are ignored for tag pushes, so a tag release still runs.
  - Source: https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax
- **Required checks:** a workflow skipped by path, branch or commit message leaves its check "Pending" and blocks the merge. A job skipped by `if` reports "Success".
  - For a required check, let the workflow start and skip its heavy jobs with `if`.
  - Source: https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks
- **No double runs:** `pull_request` already runs on every new commit of the PR. A `push` trigger with no branch filter runs for the same commit again, so limit it to the main branch.
  - Source: https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows
- **Drop outdated runs:** `concurrency` with group `${{ github.workflow }}-${{ github.ref }}` and `cancel-in-progress: true` stops the older run when a new commit arrives.
  - Not for publish or deploy jobs: it can cancel them halfway.
  - Source: https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency
- **Skip one commit:** `[skip ci]` in the commit message skips `push` and `pull_request` workflows only.
  - Source: https://docs.github.com/en/actions/how-tos/manage-workflow-runs/skip-workflow-runs
- **Don't rebuild dependencies:** cache them with a key that holds `hashFiles('<lockfile>')`. Entries unused for 7 days are removed.
  - Source: https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching
- **After a failure:** `gh run rerun <run-id> --failed` re-runs only the failed jobs and the jobs that depend on them.
  - Source: https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs

## Keep workflows short

- **Long commands go in a script:** a step calls a script in the repo instead of holding a long `run` block. Short commands stay inline; no script for one line.
  - The same command in several workflows (package lists, version checks) becomes one script with an argument.
  - A script can be run in a clean clone before the release; an inline step cannot.
  - Moving a package list: run the old block and the new script with fake package managers that log their arguments, then compare the two logs.
- **Check the files:** `docker run --rm -v "$PWD":/r:ro -w /r rhysd/actionlint:latest .github/workflows/*.yml`.
  - It can report a new runner label (such as `ubuntu-26.04`) as unknown while GitHub runs it fine.

## Releases from a tag

- A job behind `if: startsWith(github.ref, 'refs/tags/v')` never runs on branches, so its first real run is the release itself. Run its steps in a clean clone before tagging.
  - Seen on a release where every package built and only the publish job failed.
- A re-run uses the same commit and ref as the first run, so a workflow fix on a branch does not reach it. Move the tag to the fixed commit, or use a new version.
  - Source: https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs

## Checkout and actions

- `actions/checkout` does not fetch submodules by default. A later `git archive` of a submodule then fails with `not a tree object`. Set `submodules: true` in every job that reads them.
  - Seen by running the same script in a clone with and without submodules.
- Not every action has a moving major tag such as `v4`. Check with `git ls-remote --tags <repo url>`.

## Artifacts and logs

- `actions/download-artifact` can take a file from another run with `run-id` and `github-token` (needs `actions: read`).
- `gh run download <run-id> -p '<pattern>' -D <folder>` gets the built files of a run whose release failed, to test the next steps locally.
- `gh run view <run-id> --log-failed` prints only the failed steps.
- `gh api .../jobs/<id>/logs` refuses logs with colours unless `--allow-escape-sequences` is given.

## Runners

- Tests that check for a desktop library pass locally and fail on a runner that lacks it. Replace that check in the test.
