#!/usr/bin/env python3
"""Python runner and input validator for sql-data-integrity-constraints."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "075",
  "slug": "sql-data-integrity-constraints",
  "title": "Enforcing Business Invariants with Check, Exclusion, and Unique Constraints",
  "description": "Encodes domain invariants directly in PostgreSQL using CHECK constraints, EXCLUDE USING GiST for non-overlapping ranges, and conditional unique indexes.",
  "category": "Database & SQL Engineering",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Business Invariants",
      "detail": "Exact domain rules (bounds, state transitions, non-overlap, uniqueness)."
    },
    {
      "field": "Table Schema & Ranges",
      "detail": "Column types (tstzrange, daterange, numrange, status enums)."
    },
    {
      "field": "Existing Dirty Data",
      "detail": "Whether legacy rows violate the proposed constraint (requires NOT VALID + cleanup)."
    },
    {
      "field": "Extensions Available",
      "detail": "Whether btree_gist is available in PostgreSQL."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Encode Row-Level Bounds with CHECK Constraints",
      "actions": [
        "Add named CHECK constraints for numeric bounds (quantity > 0), date ordering (ends_at > starts_at), and cross-column invariants (discount_pct BETWEEN 0 AND 100).",
        "Name every constraint explicitly (chk_orders_positive_total) so error messages and migrations are readable."
      ]
    },
    {
      "stepTitle": "Enforce 'At Most One' Rules with Partial Unique Indexes",
      "actions": [
        "Create CREATE UNIQUE INDEX uq_payment_methods_one_primary ON payment_methods (user_id) WHERE is_primary IS TRUE;",
        "Handle swaps atomically inside a single transaction or UPDATE statement."
      ]
    },
    {
      "stepTitle": "Prevent Overlapping Ranges with EXCLUDE Constraints",
      "actions": [
        "Enable CREATE EXTENSION IF NOT EXISTS btree_gist; and store intervals as tstzrange / daterange.",
        "Add CONSTRAINT excl_room_no_overlap EXCLUDE USING gist (room_id WITH =, during WITH &&) (with optional WHERE (status <> 'cancelled'))."
      ]
    },
    {
      "stepTitle": "Roll Out Safely on Existing Tables",
      "actions": [
        "Query for existing violating rows first and remediate or quarantine them.",
        "Add CHECK constraints with NOT VALID, then run VALIDATE CONSTRAINT to avoid blocking concurrent writes."
      ]
    },
    {
      "stepTitle": "Map Constraint Violations to Clean API Errors",
      "actions": [
        "Catch SQLSTATE 23514 (check_violation), 23505 (unique_violation), and 23P01 (exclusion_violation) in the application layer.",
        "Map constraint names to deterministic 409 Conflict or 422 Unprocessable Entity responses."
      ]
    }
  ],
  "rules": [
    "Exclusion Rule: EXCLUDE USING gist (scope_id WITH =, period WITH &&) guarantees zero overlapping ranges even under concurrent transactions.",
    "Single-Primary Rule: UNIQUE (parent_id) WHERE (is_default) enforces at most one default child per parent.",
    "Safe Rollout: Always use NOT VALID -> cleanup -> VALIDATE CONSTRAINT on live tables with existing data."
  ],
  "pitfalls": [
    "Checking for overlapping bookings with a SELECT before INSERT in application code, which fails under concurrent requests.",
    "Using anonymous/unnamed CHECK constraints, making it impossible to drop or map errors reliably later.",
    "Using nullable columns in a standard UNIQUE (a, b) constraint without NULLS NOT DISTINCT (PG 15+) when multiple NULLs should be disallowed."
  ],
  "checklist": [
    "Named CHECK, partial UNIQUE, and EXCLUDE USING gist DDL scripts.",
    "Pre-flight audit query identifying any existing violating rows.",
    "NOT VALID + VALIDATE CONSTRAINT migration sequence.",
    "Application error-mapping table for SQLSTATE 23505, 23514, and 23P01."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
