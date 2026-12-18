# Enforcing Business Invariants with Check, Exclusion, and Unique Constraints (Thực thi Quy tắc Nghiệp vụ bằng Check, Exclusion và Unique Constraints)

> **Category / Danh mục:** Database & SQL Engineering | **Repository:** `vbc-official/sql-data-integrity-constraints` | **License:** MIT

- **EN:** Encodes domain invariants directly in PostgreSQL using CHECK constraints, EXCLUDE USING GiST for non-overlapping ranges, and conditional unique indexes.
- **VI:** **Thực thi Quy tắc Nghiệp vụ bằng Check, Exclusion và Unique Constraints** - Mã hóa các bất biến nghiệp vụ trực tiếp trong PostgreSQL bằng ràng buộc CHECK, EXCLUDE USING GiST chống chồng chéo khoảng giá trị và chỉ mục unique có điều kiện.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **Enforcing Business Invariants with Check, Exclusion, and Unique Constraints** (**Thực thi Quy tắc Nghiệp vụ bằng Check, Exclusion và Unique Constraints**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Preventing invalid states such as negative quantities, end_date < start_date, or invalid enum transitions.
- Enforcing non-overlapping time ranges, room bookings, or IP/pricing tiers without race conditions.
- Guaranteeing at most one default/active record per parent entity (e.g., one primary payment method per user).

**Sample Prompts (EN / VI):**
- *"Use `sql-data-integrity-constraints` to execute Enforcing Business Invariants with Check, Exclusion, and Unique Constraints for my current project."*
- *"Áp dụng skill `sql-data-integrity-constraints` (Thực thi Quy tắc Nghiệp vụ bằng Check, Exclusion và Unique Constraints) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for Enforcing Business Invariants with Check, Exclusion, and Unique Constraints."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Application validation can be bypassed by concurrent requests, scripts, or migrations; database constraints are the final source of truth.
- Use PostgreSQL EXCLUDE USING GiST with btree_gist to enforce non-overlapping range invariants atomically at commit time.
- Use partial unique indexes (WHERE is_primary = true) to enforce 'at most one' per group cleanly.

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Business Invariants** | Exact domain rules (bounds, state transitions, non-overlap, uniqueness). |
| **Table Schema & Ranges** | Column types (tstzrange, daterange, numrange, status enums). |
| **Existing Dirty Data** | Whether legacy rows violate the proposed constraint (requires NOT VALID + cleanup). |
| **Extensions Available** | Whether btree_gist is available in PostgreSQL. |

**Sample JSON Payload (`input.json`):**
```json
{
  "Business Invariants": "<Exact domain rules (bounds, state transitions, n>",
  "Table Schema & Ranges": "<Column types (tstzrange, daterange, numrange, st>",
  "Existing Dirty Data": "<Whether legacy rows violate the proposed constra>",
  "Extensions Available": "<Whether btree_gist is available in PostgreSQL.>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

### Step 1: Encode Row-Level Bounds with CHECK Constraints
  - Add named CHECK constraints for numeric bounds (quantity > 0), date ordering (ends_at > starts_at), and cross-column invariants (discount_pct BETWEEN 0 AND 100).
  - Name every constraint explicitly (chk_orders_positive_total) so error messages and migrations are readable.

### Step 2: Enforce 'At Most One' Rules with Partial Unique Indexes
  - Create CREATE UNIQUE INDEX uq_payment_methods_one_primary ON payment_methods (user_id) WHERE is_primary IS TRUE;
  - Handle swaps atomically inside a single transaction or UPDATE statement.

### Step 3: Prevent Overlapping Ranges with EXCLUDE Constraints
  - Enable CREATE EXTENSION IF NOT EXISTS btree_gist; and store intervals as tstzrange / daterange.
  - Add CONSTRAINT excl_room_no_overlap EXCLUDE USING gist (room_id WITH =, during WITH &&) (with optional WHERE (status <> 'cancelled')).

### Step 4: Roll Out Safely on Existing Tables
  - Query for existing violating rows first and remediate or quarantine them.
  - Add CHECK constraints with NOT VALID, then run VALIDATE CONSTRAINT to avoid blocking concurrent writes.

### Step 5: Map Constraint Violations to Clean API Errors
  - Catch SQLSTATE 23514 (check_violation), 23505 (unique_violation), and 23P01 (exclusion_violation) in the application layer.
  - Map constraint names to deterministic 409 Conflict or 422 Unprocessable Entity responses.

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- Exclusion Rule: EXCLUDE USING gist (scope_id WITH =, period WITH &&) guarantees zero overlapping ranges even under concurrent transactions.
- Single-Primary Rule: UNIQUE (parent_id) WHERE (is_default) enforces at most one default child per parent.
- Safe Rollout: Always use NOT VALID -> cleanup -> VALIDATE CONSTRAINT on live tables with existing data.

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Checking for overlapping bookings with a SELECT before INSERT in application code, which fails under concurrent requests.
- [!] Using anonymous/unnamed CHECK constraints, making it impossible to drop or map errors reliably later.
- [!] Using nullable columns in a standard UNIQUE (a, b) constraint without NULLS NOT DISTINCT (PG 15+) when multiple NULLs should be disallowed.

### Verification Checklist
- [ ] Named CHECK, partial UNIQUE, and EXCLUDE USING gist DDL scripts.
- [ ] Pre-flight audit query identifying any existing violating rows.
- [ ] NOT VALID + VALIDATE CONSTRAINT migration sequence.
- [ ] Application error-mapping table for SQLSTATE 23505, 23514, and 23P01.

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/sql-data-integrity-constraints.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\sql-data-integrity-constraints` (Windows) or `~/.gemini/config/plugins/sql-data-integrity-constraints` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/sql-data-integrity-constraints/` into `.agents/skills/sql-data-integrity-constraints` or `.claude/skills/sql-data-integrity-constraints`.

### Repository Layout / Cấu trúc tệp
```text
sql-data-integrity-constraints/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/sql-data-integrity-constraints/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
