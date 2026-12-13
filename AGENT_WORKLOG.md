# HW5 Agent Worklog

Claude Code was the only AI tool.

| Date | Tool/task | Student review | Evidence |
| --- | --- | --- | --- |
| 2026-12-13 | Claude Code (Opus 5.5): read the task, design spec, implementation plan. | I asked for a spec first, like in the homeworks before. The agent noticed that this repo is a template, not a fork, and that the grader replaces `ArchitectureTests`, so our tests go to a separate target. I decided to do the bonus because it is small. I read the spec and the plan in Plannotator and approved them. | `artifacts/docs/superpowers/` (`5055111`) |
| 2026-12-13 | Claude Code (Opus 5.5): created the public repo from the template. | The agent asked me before creating the repo, and I said yes. | This repository |
| 2026-12-13 | Claude Code (Sonnet 5.5 subagents): five tasks, test first, with a review after every task. | I chose the mode where one agent writes code and another agent reviews every task. The review of task 1 found that the agent added an overflow check too early, so it was moved to task 2. | `c51ca9a`…`040decd` |
| 2026-12-13 | Claude Code (Opus 5.5): final review of the whole branch, then fixes. | The main finding was important: `@testable import` in one test file breaks the release build, and a build error gives 0 points for everything. We changed it to a normal `import` and checked the release build. | `7bff4b5` |
| 2026-12-13 | Claude Code (Opus 5.5): drafts of `PLAN.md`, this worklog and the PR text. | I asked the agent to stop before the push and the PR, because I wanted to check these files myself. | This file |

## Final review

- Disclosure: Claude Code only. Opus 5.5 ran the session, the spec, the plan and the final review. Subagents used Sonnet 5.5 for code and task reviews, and Haiku 5.5 for short re-reviews.
- Rejected or revised:
  - Revised: the increment overflow check moved from task 1 to task 2, after the task review.
  - Rejected: `@testable import` in the tests, because it breaks the release build.
  - Rejected: committing the raw `swift package dump-package` output, because it has my local folder path. `artifacts/target-dependencies.json` keeps only the dependency list.
  - I did not let the agent push or open the PR alone.
- Local tests: 2026-12-13, Swift 6.4.2, commit `7bff4b5`, `swift test` → `Executed 36 tests, with 0 failures` and `Executed 2 tests, with 0 failures` (`artifacts/swift-test-output.txt`). `swift build -c release --build-tests` → `Build complete!`.
- CI: 2026-12-13, `macos-15`, commit `5718684`, `swift test` → `Executed 38 tests, with 0 failures`. PR run: https://github.com/Daria-Korotych/apd-hw-5/actions/runs/49046618149, push run: https://github.com/Daria-Korotych/apd-hw-5/actions/runs/49046613910. The failed run on the first template commit is the starter, which does not build by design.
- Risks: the quantity overflow check has no test, because it needs about `Int.max` adds. My Swift is newer than the CI one, so CI is the real check.
