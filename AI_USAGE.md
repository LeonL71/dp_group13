# AI usage cards

This file records the AI tools used for the Robotic Arm Simulation. It follows
the course requirement to cite AI use and describe its use case. The cards are
deliberately concrete: what the tool did, what was checked, and what remains the
team's responsibility.

Project: **Robotic Arm Simulation — Design Patterns (Group 13)**  
Authors: Leon Lamot, Jakob Ludwig  
Period: November–December 2026

---

## Card 1 — Claude Code (Anthropic)

| Field | Entry |
| --- | --- |
| **Tool / model** | Claude Code (Anthropic) |
| **Version** | Current 2026 release; no pinned build was recorded |
| **When used** | Implementation, refactoring and error-fixing phases (exact dates: team to fill in) |
| **Tasks** | Generated the code for adding new parts to the robot at run time (joints/arms, grips, sensors); refactored the code; fixed errors; helped write tests and documentation |
| **Inputs** | The project source, the proposal requirements, compiler/test output and design notes. No personal or confidential data. |
| **Representative prompt (paraphrased)** | "Draft headless tests for the command queue and list the untested transitions." |
| **Outputs** | Code suggestions, test scaffolding, documentation drafts; the test suggestions were run and corrected against the model |
| **Verification** | Every change was reviewed and adapted; the headless suite reports 171 tests / 674 assertions; the app was launched and checked; `core/` was scanned for engine services |
| **Human responsibility** | Architecture, pattern selection, the decision to accept or reject a suggestion, and every submitted claim |

**Use case in one sentence:** use an AI coding assistant to accelerate routine
GDScript, test and documentation work while the team keeps the design and
verification.

---

## Card 2 — Freebuff (DeepSeek Flash 4.1)

| Field | Entry |
| --- | --- |
| **Tool / model** | Freebuff coding agent, DeepSeek Flash 4.1 |
| **Version** | DeepSeek Flash 4.1; Freebuff agent as available in December 2026 |
| **When used** | Project start (initial structure and basic physics; exact dates: team to fill in) and December 2026 (documentation and presentation) |
| **Tasks** | Created the initial program structure and the basic physics (Ultra mode); structuring the documentation; drafting PlantUML sources; reviewing and repairing the LaTeX/Beamer deck; cross-checking slide claims against the source |
| **Inputs** | The repository, test output, the proposal and the course requirements. No personal or confidential data. |
| **Representative prompt (paraphrased)** | "Cross-check the Beamer deck against the current code and the course requirements; list factual mismatches." |
| **Outputs** | Documentation text, UML sources and renders, LaTeX edits, review notes; every factual change was checked against the source |
| **Verification** | Claims were checked against the current source and a fresh test run; the deck compiles with Tectonic; diagrams are generated from the committed PlantUML sources |
| **Human responsibility** | Final wording, design decisions, evaluation scores and submission |

**Use case in one sentence:** use an AI agent to turn the implemented design into
consistent documentation and slides, then verify every factual claim against the
code.

---

## Card 3 — Claude Code (Anthropic), final review

| Field | Entry |
| --- | --- |
| **Tool / model** | Claude Code, Claude Sonnet 5.5 |
| **When used** | 6 December 2026, pre-submission review |
| **Tasks** | Reviewed the local candidate (README, docs, deck, UML); ran the Godot 4.7.2 import, headless suite (171 tests on 7 December) and a 180-frame launch; removed the unused `CommandQueue.insert_at`; rejected damaged design and program files; fixed launch paths in README/usage; added `.gdignore` to keep Godot from importing `presentation/` and `docs/uml/` |
| **Inputs** | The repository working tree and the project proposal. No personal data. |
| **Verification** | Commands and results are listed in the handoff; the deck PDF could not be rebuilt (no LaTeX installed) |
| **Human responsibility** | Everything in the submission |

> **Team to confirm:** the roles above on Cards 1 and 2 come from the team's statement (6 Dec 2026); the dates, exact models and prompts were not verifiable by the reviewer. The statement on
> Card 2 that the deck "compiles with Tectonic" was not re-checked here.

---

## What the AI did not decide

* The architecture (MVC, Observer, State, Strategy and the supporting patterns)
  comes from the proposal and the team's design work.
* The evaluation scores are the team's self-assessment, backed by the evidence in
  [`docs/evaluation.md`](docs/evaluation.md).
* AI output was treated as a draft: it was compiled, tested, read and corrected
  before it became part of the submission.
