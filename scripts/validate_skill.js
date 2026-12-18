#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");

const SKILL_SPEC = {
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
};

function buildTemplate() {
  const tpl = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    tpl[item.field] = "";
  }
  return tpl;
}

function validateInput(payload) {
  const present = [];
  const missing = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const val = payload[item.field];
    if (val === undefined || val === null || String(val).trim() === "") missing.push(item.field);
    else present.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const score = total > 0 ? Math.round((present.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missing.length === 0, readinessPercent: score, presentFields: present, missingFields: missing };
}

function main() {
  const args = process.argv.slice(2);
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const target = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(target, JSON.stringify(buildTemplate(), null, 2) + "\n", "utf8");
    console.log("Created template:", target);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const result = validateInput(JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")));
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  if (args.includes("--checklist")) {
    SKILL_SPEC.checklist.forEach((item, i) => console.log(`${i + 1}. [ ] ${item}`));
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    requiredFields: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (require.main === module) {
  main();
}

module.exports = { SKILL_SPEC, buildTemplate, validateInput };
