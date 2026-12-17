"""Recalculate the game's eight single-choice examples using only Python 3.9+."""
import argparse
import json
import math
from pathlib import Path

# Trust, disclosure and boundary openness at the start of the story.
START = (0.25, 0.12, 0.15)
FIELDS = ("trust", "disclosure", "boundary")
# Trust propensity, response speed, boundary strength and rejection sensitivity.
# None of the three chapter events has a positive disclosure weight.
ACTORS = {"warm": (0.8, 0.8, 0.25, 0.4), "reserved": (0.25, 0.22, 0.85, 0.65)}
CASES = (
    ("support", 1, 0), ("support", 0.65, 0),
    ("boundary_respect", 1, 0), ("boundary_violation", 1, 0.75),
)


def example(actor, kind, intensity, severity):
    trust, speed, boundary, sensitivity = ACTORS[actor]
    pace = 0.35 + 1.3 * speed
    gain = pace * (0.35 + 1.3 * trust)
    if kind == "boundary_violation":
        loss = 0.7 + 0.8 * sensitivity
        guarded = loss * (1 + 0.5 * boundary)
        effects = (-0.7 * loss, -0.8 * guarded, -guarded)
    elif kind == "boundary_respect":
        effects = (0.5 * gain, 0, 0.55 * pace * (1 - 0.7 * boundary))
    elif kind == "support":
        effects = (0.8 * gain, 0, 0)
    else:
        raise ValueError(kind)

    result = {}
    for field, value, weight in zip(FIELDS, START, effects):
        if weight < 0:
            strength = -weight * intensity * (1 + 4 * severity ** 2) * 0.23
            result[field] = value - min(0.4, value * (1 - math.exp(-strength)))
        else:
            strength = weight * intensity * 0.034
            result[field] = value + min(0.04, (1 - value) * (1 - math.exp(-strength)))
    return {
        "personality": actor,
        "event": {"kind": kind, "intensity": intensity, "severity": severity},
        "expected": result,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Check the committed examples without writing files.")
    args = parser.parse_args()
    cases = [example(actor, *event) for actor in ACTORS for event in CASES]
    if not args.check:
        print(json.dumps(cases, indent=2))
        return
    path = Path(__file__).with_name("python-reference.json")
    saved = json.loads(path.read_text(encoding="utf-8"))
    if len(saved) != len(cases):
        raise SystemExit(f"Expected {len(cases)} cases, found {len(saved)}")
    for index, (actual, target) in enumerate(zip(cases, saved), 1):
        for key in ("personality", "event"):
            if actual[key] != target[key]:
                raise SystemExit(f"Case {index}: different {key}")
        for key in FIELDS:
            if not math.isclose(actual["expected"][key], target["expected"][key],
                                rel_tol=0, abs_tol=1e-12):
                raise SystemExit(f"Case {index}: different {key}")
    print(f"PASS {len(cases)} cases, {len(FIELDS) * len(cases)} values")


if __name__ == "__main__":
    main()
