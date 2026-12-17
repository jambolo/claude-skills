# issue-fixes — Project Ledger

## Project
- project-name: issue-fixes
- artifacts-dir: docs
- develop-branch: develop
- current-milestone: done

## Milestones
| # | Name | Status  | Branch | Merge commit | Notes |
|--:|------|---------|--------|--------------|-------|
| 1 | Test harness | done | milestone/1-test-harness (deleted) | 23b7498 | archive tag archive/issue-fixes-m1 |
| 2 | Type safety and CI | done | milestone/2-type-safety-ci (deleted) | 02f70cb | archive tag archive/issue-fixes-m2 |
| 3 | Player decision logic | done | milestone/3-player-decisions (deleted) | 91b2b78 | archive tag archive/issue-fixes-m3 |
| 4 | Run loop and workers | done | milestone/4-run-loop-workers (deleted) | 33346af | archive tag archive/issue-fixes-m4 |
| 5 | Statistics and betting | done | milestone/5-statistics-betting (deleted) | d0a4f1d | archive tag archive/issue-fixes-m5 |
| 6 | UI behaviour | done | milestone/6-ui-behaviour (deleted) | 3d1908c | archive tag archive/issue-fixes-m6 |
| 7 | Strategy chart coverage | done | milestone/7-strategy-coverage (deleted) | 9fccfda | Charts supplied by owner in 6ca88e9 (4-8 deck files named 6D_*); archive tag archive/issue-fixes-m7 |
| 8 | Cleanup, strictness and docs | done | milestone/8-cleanup-docs (deleted) | aa031d2 | archive tag archive/issue-fixes-m8 |

## Events
<!-- lead-developer appends: milestone | event (planned / phase N done / evaluated /
     merged / escalated) | detail — for planned and phase N done, detail carries each
     agent invocation's reported tokens, tool uses, and duration -->
m1 | planned | planner: 79748 tokens, 24 tool uses, 274.5s
m1 | phase 1 done | decomposer: 74415 tokens, 23 tool uses, 322.6s; supervisor: 49891 tokens, 22 tool uses, 306.1s (needs-human: manual hot-path item) + resume 28311 tokens, 3 tool uses, 29.7s; 7 steps, s6 1 retry
m1 | escalated | phase 1 manual DoD item (Deck hot path allocation-neutral) confirmed by owner 2026-12-14
m1 | evaluated | milestone DoD PASS 6/6
m1 | merged | squash 23b7498 on develop; archive/issue-fixes-m1
m2 | planned | planner: 80256 tokens, 32 tool uses, 338.0s
m2 | phase 1 done | decomposer: 93232 tokens, 25 tool uses, 346.3s; supervisor: 61342 tokens, 27 tool uses, 673.9s; 14 steps, 0 retries
m2 | evaluated | milestone DoD PASS 11/11; manual visual check confirmed by owner 2026-12-14
m2 | merged | squash 02f70cb on develop; archive/issue-fixes-m2
m3 | planned | planner: 109088 tokens, 28 tool uses, 427.7s
m3 | phase 1 done | decomposer: 123283 tokens, 31 tool uses, 415.0s; supervisor: 45294 tokens, 23 tool uses, 412.0s; 8 steps, 0 retries; Monte Carlo H17 0.642% / S17 0.412%, BJ 4.51%
m3 | evaluated | milestone DoD PASS 7/7
m3 | merged | squash 91b2b78 on develop; archive/issue-fixes-m3
m4 | planned | planner: 117660 tokens, 20 tool uses, 442.1s
m4 | phase 1 done | decomposer: 114549 tokens, 32 tool uses, 388.6s; supervisor: 50255 tokens, 30 tool uses, 493.4s; 9 steps, 0 retries
m4 | evaluated | milestone DoD PASS 7/7; manual run-behaviour check confirmed by owner 2026-12-14
m4 | merged | squash 33346af on develop; archive/issue-fixes-m4
m5 | planned | planner: 125243 tokens, 22 tool uses, 390.0s
m5 | phase 1 done | decomposer: 128136 tokens, 31 tool uses, 334.9s; supervisor: 49464 tokens, 22 tool uses, 348.2s (needs-human: manual results check) + resume 28240 tokens, 3 tool uses, 11.2s; 9 steps, 0 retries
m5 | evaluated | milestone DoD PASS 8/8; manual results check confirmed by owner 2026-12-14
m5 | merged | squash d0a4f1d on develop; archive/issue-fixes-m5
m6 | planned | planner: 95132 tokens, 33 tool uses, 353.8s
m6 | phase 1 done | decomposer: 107253 tokens, 34 tool uses, 359.8s; supervisor: 58065 tokens, 27 tool uses, 424.1s (needs-human: manual behaviour check) + resume 28944 tokens, 3 tool uses, 12.4s; 10 steps, 0 retries
m6 | evaluated | milestone DoD PASS 8/8; manual behaviour check confirmed by owner 2026-12-14
m6 | merged | squash 3d1908c on develop; archive/issue-fixes-m6
m7 | escalated | precondition: charts incomplete (2 missing, 4 -old extras); owner supplied full set in 6ca88e9 with 6D_ naming for 4-8 deck charts
m7 | planned | planner: 75918 tokens, 25 tool uses, 249.2s
m7 | phase 1 done | decomposer: 81806 tokens, 25 tool uses, 255.3s; supervisor: 42086 tokens, 17 tool uses, 248.3s (needs-human: manual strategy check) + resume 27745 tokens, 2 tool uses, 10.2s; 6 steps, 0 retries
m7 | evaluated | milestone DoD PASS 7/7; manual strategy check first reported failing (stale dev server; jsdom repro by lead showed correct behaviour), then confirmed by owner 2026-12-14
m7 | merged | squash 9fccfda on develop; archive/issue-fixes-m7
m8 | planned | planner: 101168 tokens, 37 tool uses, 375.4s
m8 | phase 1 done | decomposer: 92730 tokens, 28 tool uses, 370.4s; supervisor: 52591 tokens, 21 tool uses, 312.6s; 8 steps, 0 retries
m8 | evaluated | milestone DoD PASS 8/8; manual final browser acceptance confirmed by owner 2026-12-15
m8 | merged | squash aa031d2 on develop; archive/issue-fixes-m8
project | evaluated | project DoD PASS 8/8 on develop at aa031d2; manual browser acceptance confirmed by owner 2026-12-15 (same session as m8 manual check, identical code)
