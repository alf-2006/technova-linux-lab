# TechNova Linux Lab

A Linux administration lab that builds a small company environment on Ubuntu from one command: accounts and groups, a document tree, ownership and modes, access proofs, and root-only archives. It runs in a GitHub Codespace or any disposable Ubuntu machine, and it is rebuilt rather than repaired.

![The test suite passing and the setup plan printed by the dry run](assets/terminal.png)

## What this is

An assignment for a systems administration course: set up and administer a company environment for a fictional firm, TechNova Solutions, as a team of five. The work is split into units, one per student, and each unit is a script with a matching Arabic guide in `docs/modules/` and a captured validation log in `evidence/validation/`.

The shape is deliberately boring, because that is what makes it reviewable. Every module does one thing, every module sources the same library for its guards and its log prefixes, every destructive step has a dry run, and the default test run touches nothing. Provisioning needs root and refuses to start on anything that is not Ubuntu. Nothing secret is stored: the configuration file holds identities, never passwords.

The scripts are in English; the guides, the assignment-facing report and the validation notes are in Arabic, because that is the language the course is taught and defended in.

## Screens

Both captures are the repository's own scripts running on Ubuntu 22.04, from this working tree. No output was edited; the only change is the path shown in the dry-run plan, shortened to `~/technova-linux-lab`.

The static suite green and the coordinator's plan: six checks pass without touching the machine, and `setup-company.sh --dry-run` prints the five modules it would run, in order, without creating anything.

![The workflow on GitHub: both jobs green on Ubuntu 24.04](assets/ci.png)

The same checks on GitHub Actions: `linux-lab.yml` runs the static job and then provisions identities and permissions on a disposable Ubuntu 24.04 runner, where the integration job can be root without risking a real machine.

## What it includes

**Accounts and groups.** `create-users.sh` creates `tn_staff`, four department groups and five employee accounts from `config/team.conf`, with fixed GIDs and UIDs. If an ID is already taken by something else it stops instead of adopting the account, so a re-run on a used machine fails loudly rather than quietly changing ownership.

**A company tree.** `create-files.sh` builds the department directories and the sample documents inside them, then `file-operations.sh` exercises copy, move, rename and delete against that tree. Every path is checked first: no symlinks, no `..`, nothing outside the repository.

**Ownership and modes.** `set-permissions.sh` applies one policy per department: 2750 on a department root, 2770 on shared space, no group write anywhere under `confidential`, and 700 on the archive directory owned by root. Setgid on the shared directories means a new file inherits the group instead of the creator's.

**Proof, not assertion.** `verify-permissions.sh` is 310 lines that run each check as the employee identity rather than as root, and require both outcomes: the access that should work does, and the access that should be refused is refused. A permission change that breaks either direction fails the run.

**Archives with a manifest.** `backup-company.sh` writes a timestamped archive plus a `sha256` manifest with mode 600, either the whole company tree or the Finance directory alone, then verifies the archive by restoring it to a scratch directory and comparing checksums.

**Five practical challenges.** `challenges.sh` runs the assignment's scenarios end to end: onboarding a new hire into Marketing, reaching a confidential file, recovering a lost file, restoring Finance from a backup, and finding what is filling the disk. Each one provisions its own state and cleans up after itself.

**A coordinator that can be trusted with root.** `setup-company.sh` takes a lock outside the repository so two runs cannot interleave, verifies the OS, requires root, and then runs the five modules in order. `--dry-run` prints that plan without privilege and without touching the filesystem.

**Monitoring and evidence.** `monitor-system.sh` prints a curated report (release, identity, sessions, top processes by CPU, memory, capacity) with no secrets in it. `record-session.sh` captures a practice session into `evidence/`, so the team's runs are text and review in a diff.

## Architecture

![Architecture](assets/architecture.svg)

The interactive version is [`assets/architecture.html`](assets/architecture.html). Open it in a browser and click a box to trace its edges. GitHub renders the SVG above but will not run the script inside the HTML file, so there it downloads instead of running.

```mermaid
flowchart LR
  subgraph Entry["Entry points"]
    Setup["setup-company.sh<br/>lock, OS check, root"]
    Tests["run-tests.sh<br/>static, --integration"]
    Monitor["monitor-system.sh"]
  end

  subgraph Modules["Modules"]
    Users["create-users.sh"]
    Files["create-files.sh<br/>file-operations.sh"]
    Perms["set-permissions.sh"]
    Verify["verify-permissions.sh"]
    Backup["backup-company.sh"]
  end

  subgraph Guards["Guards and config"]
    Common["scripts/lib/common.sh<br/>paths, root, exit codes"]
    Conf["config/team.conf<br/>identities only"]
    Env[".devcontainer/<br/>Ubuntu 24.04"]
  end

  subgraph Host["Host and proof"]
    State[("Ubuntu accounts, groups,<br/>modes 2750 / 2770, 700")]
    Evidence[("evidence/ and docs/")]
    CI["GitHub Actions<br/>ubuntu-24.04"]
  end

  Setup --> Users
  Setup --> Backup
  Tests --> Verify
  Users --> Common
  Perms --> Common
  Backup --> Common
  Users --> Conf
  Users --> State
  Verify --> Evidence
  Tests -.-> CI
  Env -.-> CI
```

Four layers, and the boundary that matters is the last one: the repository carries scripts, configuration and evidence, never state. Accounts, ownership and modes exist on the host and are lost when the container is rebuilt, which is why `setup-company.sh` is idempotent enough to re-run and why the CI job provisions a throwaway machine rather than trusting a developer's.

## Design map

There is no visual design here; the "design" is a contract that the scripts have to keep with each other, and it is worth writing down because every module depends on it. The tokens come from `config/team.conf` and `scripts/lib/common.sh`.

| Group | GID | Members |
| --- | --- | --- |
| `tn_staff` | 24000 | all five employees |
| `tn_it` | 24001 | Ahmed Eid, Mostafa Ahmed |
| `tn_hr` | 24002 | Yasmin Ragab |
| `tn_finance` | 24003 | Yasmin Hassan |
| `tn_marketing` | 24004 | Mariam Mostafa |

| Employee | UID | Department | Practice account |
| --- | --- | --- | --- |
| Ahmed Eid | 24101 | IT | `tn_ahmed_eid` |
| Yasmin Ragab | 24102 | HR | `tn_yasmin_ragab` |
| Yasmin Hassan | 24103 | Finance | `tn_yasmin_hassan` |
| Mariam Mostafa | 24104 | Marketing | `tn_mariam_mostafa` |
| Mostafa Ahmed | 24105 | IT | `tn_mostafa_ahmed` |

| Contract | Value | Enforced by |
| --- | --- | --- |
| Success | exit `0` | every script |
| Failure | exit `1`, message on stderr | `tn_die` |
| Wrong usage | exit `2`, message on stderr | `tn_usage_error` |
| Log prefixes | `[INFO]`, `[ERROR]`, `[USAGE ERROR]` | `tn_log`, `tn_die`, `tn_usage_error` |
| Department root | `2750`, group-owned | `set-permissions.sh` |
| Shared directory | `2770`, setgid | `set-permissions.sh` |
| Confidential | no group write at any depth | `set-permissions.sh` |
| Archive directory | `700`, `root:root` | `backup-company.sh` |
| Repository root | resolved through `BASH_SOURCE`, never the working directory | `common.sh` |
| Paths | no symlinks, no `..`, nothing outside the repository | `tn_path_is_safe_dir` |

The identity table is fixed on purpose. A lab where every student's machine invents its own UIDs cannot be verified from a screenshot or a log, so the config pins them, and `create-users.sh` treats a collision as a stop condition rather than something to work around.

## Stack

| Layer | Choice |
| --- | --- |
| Language | Bash 5, `set -Eeuo pipefail` in every script |
| Linting | ShellCheck, required by the test suite and by CI |
| Tests | `tests/run-tests.sh`: static by default, `--integration` with root |
| CI | GitHub Actions on `ubuntu-24.04`, static job then integration job |
| Environment | Dev container on Ubuntu 24.04, `vscode` user, post-create check |
| Docs | Markdown, Arabic, one guide per module |
| Dependencies | None at runtime beyond coreutils, `sudo`, `tar`, `sha256sum` |

## Run it

In a Codespace (`Code → Codespaces → Create codespace on main`) or any Ubuntu machine:

```bash
bash scripts/check-env.sh              # what the host has and what is missing
bash scripts/setup-company.sh --dry-run # the plan, no privilege, no changes
bash tests/run-tests.sh                 # six checks, nothing mutated
sudo bash scripts/setup-company.sh      # the lab: users, files, modes, proof, backup
sudo bash scripts/challenges.sh all     # the five practical scenarios
sudo bash tests/run-tests.sh --integration
```

The first three are safe anywhere. The two `sudo` lines really change the machine: they create accounts, write under `lab/`, and archive it. Do not run them on anything you would miss.

`setup-company.sh` refuses to run on a system that is not Ubuntu, refuses to run without root, and refuses to run twice at once. If it stops because a UID or GID is already in use, the answer is to look at the existing account, not to force the run.

## Environment

| Requirement | Why |
| --- | --- |
| Ubuntu | `setup-company.sh` checks `/etc/os-release` and stops elsewhere |
| `sudo` (passwordless in the codespace) | provisioning runs as root |
| ShellCheck | the static suite fails without it |
| `getfacl` / `setfacl` | checked by `check-env.sh` for the permissions unit |
| `script`, `flock`, `namei` | session recording, the setup lock, path inspection |

Nothing is read from a `.env` file and no secret is required: the configuration holds names, groups and IDs only.

## Repository layout

```
config/team.conf               identities: groups, GIDs, employees, UIDs
scripts/lib/common.sh          repository root, path guards, root check, log prefixes
scripts/setup-company.sh       the coordinator: lock, OS check, five modules in order
scripts/create-users.sh        groups and employee accounts
scripts/create-files.sh        the company tree and its sample documents
scripts/file-operations.sh     copy, move, rename, delete, safely
scripts/set-permissions.sh     ownership and modes per department
scripts/verify-permissions.sh  access proofs, run as each employee
scripts/backup-company.sh      archive plus sha256 manifest, full or Finance only
scripts/challenges.sh          the five practical scenarios
scripts/monitor-system.sh      a curated host report
scripts/check-env.sh           what the host provides and what is missing
scripts/record-session.sh      capture a practice session into evidence/
tests/run-tests.sh             static suite; --integration with root
.github/workflows/linux-lab.yml  the two CI jobs
.devcontainer/                 Ubuntu 24.04 image and post-create check
docs/modules/                  one Arabic guide per unit
evidence/validation/           captured validation output per unit
lab/                           runtime state, gitignored: company tree and archives
```

## Where it runs

Two places, and they are meant to be the same place. In a Codespace the dev container builds Ubuntu 24.04, runs `check-env.sh` once at creation, and leaves Explorer and a terminal open; that is the whole interface, no desktop and no VNC. In CI the workflow runs the static suite on every push and then the integration job on a fresh Ubuntu 24.04 runner, where it can create accounts as root without consequences.

What does not travel is the state. Clone the repository onto another machine and the accounts, the ownership and the modes are gone; only the scripts, the config and the evidence came with it. That is the intended behaviour, and the reason the setup script is safe to run again.
