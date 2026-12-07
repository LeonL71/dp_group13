# 15-minute speaking plan

The deck is 23 slides (slide 13 is the live demo). The tables are prompts for the speaker, not scripts to
read aloud. Aim for **15:00**, leaving the required 5 minutes for Q&A.

| Section | Slides | Target |
| --- | --- | ---: |
| Title + outline | 1–2 | 0:45 |
| Project, screenshot, brief coverage | 3–5 | 2:15 |
| Architecture + patterns and use cases | 6–12 | 4:30 |
| Live demo (cut-off 1:30; fallback: screenshot slide 3, queue diagram slide 18) | 13 | 1:30 |
| Evaluation, extension cost, tests | 14–16 | 2:15 |
| UML | 17–18 | 1:00 |
| Resources, run/use, limits | 19–21 | 1:15 |
| AI cards + conclusion / Questions | 22–23 | 1:30 |
| **Total** | **23** | **15:00** |

## Cues

* **Slide 3 (screenshot):** 20 seconds. It proves the running app, the queued
  pick-and-place program and the generated panels; do not read the UI labels.
* **Slide 4 (brief):** point at the six requirement groups; do not read every
  bullet.
* **Slide 13 (live demo):** follow the slide; stop at 1:30 whatever happens and use the fallback if the window misbehaves.
* **Slides 6–12 (patterns):** one concrete use case per pattern. The table on
  slide 6 is a map, not a list to recite; spend the time on MVC, Observer, State
  and Strategy.
* **Slides 14–16 (evaluation):** explain the two own metrics (`Extension cost`,
  `Engine independence`) and one limitation each. Do not defend the scores as
  external grades; they are self-assessments.
* **Slides 17–18 (UML):** 45 seconds each. Follow the arrows, not every box;
  the full diagrams are in `docs/uml.md`.
* **Slide 19 (resources):** say that the only runtime dependency is Godot, and
  that the theme, PlantUML and LaTeX are documentation/build tools.
* **Slide 22 (AI):** name the tools and the use cases; do not read the cards.
  The cards are in `AI_USAGE.md`.

## Before the talk

Open the app once and click **Restore the original design** in the design panel, so that a
design saved earlier on that PC does not replace the stock arm.

## Rehearsal

Run the deck twice with a timer: once for content, once for the 15:00 cut. If a
table runs long, shorten the spoken example rather than the slide. The Q&A hand-
off is the final "Questions?" frame; keep the full UML and evaluation docs open
for reference.
