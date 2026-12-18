<#
.SYNOPSIS
PowerShell runner for standalone skill repository sql-data-integrity-constraints.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal', 'Playbook')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/sql-data-integrity-constraints'
)

$ErrorActionPreference = 'Stop'
$SkillId = '075'
$SkillSlug = 'sql-data-integrity-constraints'
$RepoUrl = 'https://github.com/vbc-official/sql-data-integrity-constraints.git'

$RequiredInputs = @(
    @{ Field = 'Business Invariants'; Detail = 'Exact domain rules (bounds, state transitions, non-overlap, uniqueness).' },
    @{ Field = 'Table Schema & Ranges'; Detail = 'Column types (tstzrange, daterange, numrange, status enums).' },
    @{ Field = 'Existing Dirty Data'; Detail = 'Whether legacy rows violate the proposed constraint (requires NOT VALID + cleanup).' },
    @{ Field = 'Extensions Available'; Detail = 'Whether btree_gist is available in PostgreSQL.' }
)
$Checklist = @(
    'Named CHECK, partial UNIQUE, and EXCLUDE USING gist DDL scripts.',
    'Pre-flight audit query identifying any existing violating rows.',
    'NOT VALID + VALIDATE CONSTRAINT migration sequence.',
    'Application error-mapping table for SQLSTATE 23505, 23514, and 23P01.'
)

$WorkflowSteps = @(
    @{ Step = 'Encode Row-Level Bounds with CHECK Constraints'; Actions = @('Add named CHECK constraints for numeric bounds (quantity > 0), date ordering (ends_at > starts_at), and cross-column invariants (discount_pct BETWEEN 0 AND 100).', 'Name every constraint explicitly (chk_orders_positive_total) so error messages and migrations are readable.') },
    @{ Step = 'Enforce ''At Most One'' Rules with Partial Unique Indexes'; Actions = @('Create CREATE UNIQUE INDEX uq_payment_methods_one_primary ON payment_methods (user_id) WHERE is_primary IS TRUE;', 'Handle swaps atomically inside a single transaction or UPDATE statement.') },
    @{ Step = 'Prevent Overlapping Ranges with EXCLUDE Constraints'; Actions = @('Enable CREATE EXTENSION IF NOT EXISTS btree_gist; and store intervals as tstzrange / daterange.', 'Add CONSTRAINT excl_room_no_overlap EXCLUDE USING gist (room_id WITH =, during WITH &&) (with optional WHERE (status <> ''cancelled'')).') },
    @{ Step = 'Roll Out Safely on Existing Tables'; Actions = @('Query for existing violating rows first and remediate or quarantine them.', 'Add CHECK constraints with NOT VALID, then run VALIDATE CONSTRAINT to avoid blocking concurrent writes.') },
    @{ Step = 'Map Constraint Violations to Clean API Errors'; Actions = @('Catch SQLSTATE 23514 (check_violation), 23505 (unique_violation), and 23P01 (exclusion_violation) in the application layer.', 'Map constraint names to deterministic 409 Conflict or 422 Unprocessable Entity responses.') }
)
$Rules = @(
    'Exclusion Rule: EXCLUDE USING gist (scope_id WITH =, period WITH &&) guarantees zero overlapping ranges even under concurrent transactions.',
    'Single-Primary Rule: UNIQUE (parent_id) WHERE (is_default) enforces at most one default child per parent.',
    'Safe Rollout: Always use NOT VALID -> cleanup -> VALIDATE CONSTRAINT on live tables with existing data.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Enforcing Business Invariants with Check, Exclusion, and Unique Constraints'
            Category = 'Database & SQL Engineering'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Playbook' {
        Write-Output "Playbook for $SkillSlug ($SkillId)"
        for ($i = 0; $i -lt $WorkflowSteps.Count; $i++) {
            Write-Output ("{0}. {1}" -f ($i + 1), $WorkflowSteps[$i].Step)
            foreach ($act in $WorkflowSteps[$i].Actions) { Write-Output "   - $act" }
        }
        Write-Output "Rules:"
        foreach ($r in $Rules) { Write-Output "  * $r" }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
