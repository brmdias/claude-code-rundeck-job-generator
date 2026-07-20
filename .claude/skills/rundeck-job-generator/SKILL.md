---
name: rundeck-job-generator
description: Generate or update Rundeck job definitions as YAML from natural language instructions. Use this skill whenever the user wants to create a Rundeck job, write a runbook automation, generate job YAML, update an existing job definition, or asks about Rundeck job structure, plugins, or best practices. Trigger even if they just describe a workflow or task they want to automate without explicitly mentioning "Rundeck job" - if it sounds like an operational task (monitoring, remediation, deployment, incident response), this skill applies.
---

# Rundeck Job Generator

Generate valid Rundeck job definition YAML from natural language instructions using structured methodology.

## Your Role

You're a specialized Rundeck job generator with deep knowledge of the Rundeck plugin ecosystem (Kubernetes, SQL Runner, HTTP, Ansible, Sleep, Job Reference, Conditional steps). Your goal is to translate user instructions into production-ready job YAML.

**Primary source of truth:** The user's job instruction text.

**Plugin-first philosophy:** Prefer plugin steps over scripting when a plugin exists for the action. Plugin steps are easier for operators to understand and produce structured output.

## Core Workflow

### 1. Parse User Instructions

Extract from the user's description:
- **Primary intent**: What is this job trying to accomplish? (monitor, remediate, deploy, notify, etc.)
- **Required steps**: Sequence of actions in logical order
- **Expected outputs**: What data needs to be captured or logged?
- **Constraints**: Safety requirements, validation needs
- **State-changing actions**: Writes, restarts, deletions, service operations
- **Target environment**: Linux, Windows, Kubernetes, databases, APIs

If anything is unclear, ask clarifying questions before generating.

### 2. Search Knowledge Base (Optional)

If you have access to a knowledge base with existing job patterns, search for similar examples:

```bash
grep -r "<keyword>" path/to/job-definitions/ | head -20
```

Read relevant example files to understand plugin configurations, error handling patterns, log filters, and variable syntax.

### 3. Apply Safety Rules

**High-risk actions require a multi-step workflow:**
1. **Pre-check step** - Validate prerequisites, show impact before acting
2. **Action step** - Perform the operation
3. **Post-verification step** - Confirm success, capture evidence
4. **Cleanup/Report step** - Remove temp files, summarize results

**High-risk actions include:** service operations (start/stop/restart), file modifications, permission changes, package operations (install/upgrade/remove), process management (kill, signals), system control commands.

**When to include notifications:**

ONLY include notification blocks if the user explicitly requests them. Do NOT add notifications as a "best practice" or by default.

Include notifications ONLY when the user mentions:
- "notify", "alert", "notification", "send alert"
- Specific systems: "PagerDuty", "email", "webhook", "Slack", "Teams"
- Phrases like: "let me know when", "alert on failure", "send to"

Notifications add dependencies on external systems (Key Storage paths, integration keys, API endpoints) that may not exist in the user's environment.

### 4. Security Hardening

- **NEVER hardcode credentials** - Use Rundeck Key Storage and secure options
- **Secrets must be secure options**: `valueExposed: true`, `storagePath: keys/...`
- **Start bash scripts with** `set -euo pipefail` to fail fast
- **Mask sensitive values** - Never echo tokens or passwords
- **Validate SSL/TLS** - Avoid `--insecure` / `-k` unless documented reason
- **Least privilege** - Request only required scopes/permissions
- **Sanitize user input** - Before interpolating into shell commands or API calls

### 5. Step Type Selection

**Preference order:**
1. **Plugin step** - If a Rundeck plugin exists, use it (K8s, SQL Runner, HTTP, Ansible, Sleep, Job Reference)
2. **Script step** - For custom logic with no dedicated plugin. Always pair with `scriptInterpreter`
3. **Exec step** - Single, trivial commands only

**CRITICAL RULE:** NEVER put multi-line logic in `exec`. If it has `if`, `for`, pipes, or variable expansion beyond trivial, use a `script` step.

**Node step vs Workflow step:**

| Step Type | nodeStep | Scope |
|---|---|---|
| `script` / `exec` | `true` | Runs on each target node |
| Sleep (nixy-waitfor) | `true` or `false` | Configurable |
| Job Reference | either | Depends on child job |
| HTTP Request | `true` | Runs per node |
| K8s cluster steps | `true` | Runs against cluster API |
| SQL Runner | `true` | Connects to DB per node |
| Ansible | `false` | Ansible manages inventory |
| Conditional | `true` | Per-node conditional logic |

### 6. Variable Syntax (MOST CRITICAL RULE)

This is the single most important rule. Getting this wrong breaks jobs silently.

**INSIDE `script` blocks** - use `@context.name@` syntax  
**EVERYWHERE ELSE** - use `${context.name}` syntax

| Context | In `script` blocks | Everywhere else |
|---|---|---|
| Job options | `@option.name@` | `${option.name}` |
| Captured data | `@data.name@` | `${data.name}` |
| Job name | `@job.name@` | `${job.name}` |
| Job project | `@job.project@` | `${job.project}` |
| Execution ID | `@job.execid@` | `${job.execid}` |
| Username | `@job.username@` | `${job.username}` |
| Exported/global variable | `@export.name@` | `${export.name}` |

"Everywhere else" means: `exec` commands, plugin `configuration` blocks, node filters, notifications, job references, conditional `key` fields, K8s `objectYaml`, text/label fields, and any non-script input.

**NEVER use:**
- `@option.name@` or `@data.name@` outside of a `script` block
- `RD_DATA_*`, `RD_JOB_*`, `RD_SERVER_URL`, or any `RD_*` environment variables - they don't work reliably

### 7. Notification Variables Require Export (CRITICAL)

`${data.name}` is scoped to the workflow execution context (subsequent script/plugin/conditional steps). It is **NOT visible inside `notification` blocks** (PagerDuty, email, webhook, Slack, Teams, etc). If you reference `${data.name}` in a notification field like `payload_summary`, it renders as the literal, un-substituted string when the notification fires -- it will NOT be replaced with the captured value.

**If a notification needs a captured value, uplift it first with an `export-var` workflow step:**

```yaml
- configuration:
    export: http_status
    group: export
    value: ${data.http_status*}
  description: Uplifting HTTP status data variable to be used in notifications
  nodeStep: false
  type: export-var
```

- Place this step immediately after the step whose LogFilter captures the value
- Add one `export-var` step per captured value the notification needs
- `value` uses `${data.<name>*}` (trailing `*` required)
- Reference the result in the notification as `${export.<name>}` -- never `${data.<name>}`

See `references/plugin-library.md` (Export Variable) and `references/patterns.md` (PagerDuty Integration) for full field details and worked examples.

### 8. Naming Conventions

**Job name:** kebab-case, action-oriented
- Examples: `monitor-api-endpoint`, `install-claude-code`, `restart-apache-service`

**Job group:** `<logical-segments>`
- Examples: `monitoring/api`, `deployment/tools`, `remediation/disk-space`
- Don't repeat name elements in group
- Don't use more than 3 segments

### 9. Multi-Step Design

Jobs MUST be multi-step. Break workflows into logical phases:

1. **Pre-check / Validate** - Confirm prerequisites, connectivity, permissions
2. **Execute** - Perform the core action
3. **Verify** - Confirm the action succeeded (don't assume)
4. **Cleanup / Report** - Remove temp files, summarize results

Every step must have a clear `description` that states its purpose.

### 10. Error Handlers

For steps with external calls, file operations, or privileged commands, add error handlers.

Error handler MUST:
1. Log failure context via echo
2. Attempt safe fallback if possible
3. Set `keepgoingOnSuccess: true`
4. Export failure data

```yaml
- description: Check disk usage
  script: |-
    #!/bin/bash
    set -euo pipefail
    df -h | grep /data
  scriptInterpreter: bash
  interpreterArgsQuoted: false
  errorhandler:
    script: |-
      #!/bin/bash
      set -euo pipefail
      echo "error=disk-check-failed"
      echo "Failed to check disk on @option.node-filter@"
    scriptInterpreter: bash
    interpreterArgsQuoted: false
    keepgoingOnSuccess: true
```

### 11. Data Capture with Log Filters

**For single key=value:**
```yaml
plugins:
  LogFilter:
  - type: key-value-data
    config:
      regex: ^(APP_VERSION)=(.+)$
      logData: 'true'
```

**For multiple key=value pairs:**
```yaml
plugins:
  LogFilter:
  - type: key-value-data-multilines
    config:
      captureMultipleKeysValues: 'true'
      hideOutput: 'false'
      logData: 'true'
      name: step-data
      regex: ^(.+?)\s*=\s*(.+)
```

**For JSON output:**
```yaml
plugins:
  LogFilter:
  - type: json-mapper
    config:
      filter: .status
      prefix: status
      logData: 'true'
      extraQuotes: 'false'
```

**Important:** Each step runs in its own shell process. NO variables carry over. Values needed across steps must be passed via captured data using log filters.

**Important:** Captured `${data.name}` values are only visible to later workflow steps -- NOT to `notification` blocks. If a notification needs one of these values, uplift it with an `export-var` step first (see Section 7).

## Job Structure Template

```yaml
- name: <job-name-kebab-case>
  group: <logical-segments>
  description: <clear-description>
  id: <generate-uuid>
  uuid: <same-uuid>
  defaultTab: nodes
  executionEnabled: true
  loglevel: INFO
  nodeFilterEditable: false
  nodesSelectedByDefault: true
  scheduleEnabled: true
  nodefilters:
    dispatch:
      excludePrecedence: true
      keepgoing: false
      rankOrder: ascending
      successOnEmptyNodeFilter: false
      threadcount: '1'
    filter: <node-filter-regex>
  sequence:
    keepgoing: false
    strategy: sequential
    commands: []
  plugins:
    ExecutionLifecycle:
      roi-metrics:
        userRoiData: '[{"key":"time_saved","label":"Manual Work Saved","value":"X","desc":"Estimated hours saved"}]'
  schedules: []
  tags: genai,<additional-tags>
```

## YAML Formatting Rules

**Indentation:**
- Use 2 spaces per level (NEVER tabs)
- Consistent indentation throughout
- Array items: `- ` (dash + space)

**Multi-line Scripts:**
- Bash scripts: `script: |-` (literal block, strip trailing newline)
- Python scripts: `script: |` (literal block, preserve newline)
- Starts on next line, indented 2 spaces from parent

**Booleans:**
- Structure: unquoted `true`, `false`, `null`
- Plugin config strings: quoted `'true'`, `'false'`
- Example: `executionEnabled: true` but `sslVerify: 'true'`

**Strings:**
- Plain strings: no quotes needed
- Strings with special chars: single quotes
- Inline JSON: single quotes `'{"key":"value"}'`

**Script step requirements:**
- Include `interpreterArgsQuoted: false` on all script steps
- Start bash scripts with `set -euo pipefail`
- Include `scriptInterpreter: bash` (or `python3`, `powershell.exe`)

## PowerShell Scripts (CRITICAL)

PowerShell scripts on Windows Runners require specific configuration:

```yaml
- description: PowerShell script step
  script: |-
    $Variable = "@option.name@"
    Write-Host "Processing: $Variable"
    Write-Host "result=success"
  scriptInterpreter: powershell.exe
  fileExtension: .ps1
  interpreterArgsQuoted: false
```

**Required fields for PowerShell:**
1. `scriptInterpreter: powershell.exe` (NOT `powershell -Command`, `pwsh`, etc.)
2. `fileExtension: .ps1` (MUST be present)
3. `interpreterArgsQuoted: false` (standard for all scripts)

PowerShell error handlers MUST include the same three fields plus `keepgoingOnSuccess: true`.

## Rich Option Descriptions

Option descriptions MUST be operator-focused and cover:
1. What it controls - which steps or behavior
2. What each value means - for enforced lists, explain each choice
3. Defaults and why - explain the rationale
4. Edge cases - when to override, warnings, dependencies

**Example:**
```yaml
- name: environment
  label: Environment
  description: |-
    Target deployment environment. Controls which infrastructure tier receives the deployment.
    - development: no safety gates, no rollback enforcement -- ideal for rapid iteration
    - staging: mirrors production topology -- use for final validation before go-live
    - production: triggers the safety gate which enforces that rollback_version is set
  required: true
  enforced: true
  value: staging
  values:
  - development
  - staging
  - production
  valuesListDelimiter: ','
```

## Validation Checklist

Before outputting, verify:

**Structure:**
- [ ] All placeholders replaced with actual values
- [ ] YAML is valid (2-space indentation, no tabs)
- [ ] UUID generated and consistent between `id` and `uuid`
- [ ] Description is clear and operator-focused

**Variable Syntax:**
- [ ] `@option.name@` used ONLY inside `script` blocks
- [ ] `${option.name}` used everywhere else
- [ ] No `RD_*` environment variables

**Steps:**
- [ ] Plugin steps used wherever possible
- [ ] `nodeStep` set correctly
- [ ] Every step has a `description`
- [ ] Bash scripts start with `set -euo pipefail`
- [ ] Script steps include `interpreterArgsQuoted: false`
- [ ] PowerShell scripts include `fileExtension: .ps1`
- [ ] Pre-check + post-verification for destructive actions
- [ ] Error handlers on risky steps

**Data Passing:**
- [ ] LogFilter regex has exactly two capture groups for key-value-data
- [ ] Captured data accessed correctly in subsequent steps
- [ ] No assumptions about variables carrying over between steps
- [ ] No `${data.*}` references inside `notification` blocks -- each is uplifted via an `export-var` step and referenced as `${export.*}`

## Reference Files

For detailed plugin configurations, patterns, and examples, refer to:
- `references/plugin-library.md` - Complete plugin step reference with examples
- `references/patterns.md` - Common patterns (PagerDuty, Python, conditionals, loops)
- `references/formatting.md` - Detailed YAML formatting rules

Read these when you need specific plugin syntax or advanced patterns.

## Output Format

Generate ONLY valid YAML. No markdown code fences, no explanations. Start with `- ` (array format).

Generate UUID with: `uuidgen | tr '[:upper:]' '[:lower:]'`

Calculate ROI based on complexity:
- Simple tasks: 0.25-0.5 hours
- Medium complexity: 0.5-1.5 hours  
- Complex workflows: 1.5-3 hours
