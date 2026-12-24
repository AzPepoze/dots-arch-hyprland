---
name: github-actions
description: Facts about GitHub Actions CI and release workflows (tags, re-runs, checkout, artifacts, logs, runners) and the gh commands around them. Use when writing, fixing or testing a workflow, when tagging a release, or when a CI job fails.
---

# github-actions

Proven facts, one per bullet, each with how it was seen. Package building facts live in the `linux-packaging` skill.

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
