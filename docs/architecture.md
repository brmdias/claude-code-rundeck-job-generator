# Architecture

How Claude Code Rundeck Job Generator works under the hood.

## Overview

The system uses three coordinated components to transform natural language into tested Rundeck jobs:

```
User Request (Plain English)
    ↓
┌─────────────────────┐
│   1. SKILL          │  ← AI instructions for generating jobs
│   job-generator     │
└─────────────────────┘
    ↓
┌─────────────────────┐
│   2. CONTEXT FILES  │  ← Reference library (patterns, plugins, rules)
│   references/       │
└─────────────────────┘
    ↓
┌─────────────────────┐
│   3. SUBAGENT       │  ← Autonomous testing (upload → run → validate)
│   job-tester        │
└─────────────────────┘
    ↓
Production-Ready Rundeck Job YAML
```

---

## Component 1: Skill (Job Generator)

**Location:** `.claude/skills/rundeck-job-generator/SKILL.md`

**Purpose:** AI instructions that define how to generate Rundeck jobs from natural language.

### What It Contains

**Role Definition:**
```markdown
You're a specialized Rundeck job generator with deep knowledge of the 
Rundeck plugin ecosystem. Your goal is to translate user instructions 
into production-ready job YAML.
```

**Core Workflow:**
1. **Parse** user instructions → extract intent, steps, constraints
2. **Search** knowledge base for similar patterns (optional)
3. **Apply** safety rules (pre-check → action → verify)
4. **Select** step types (plugin > script > exec)
5. **Handle** variable syntax correctly
6. **Generate** valid YAML

**Critical Rules:**
- Variable syntax (most important!)
  - `@option.name@` inside `script` blocks
  - `${option.name}` everywhere else
- Security hardening (no hardcoded credentials)
- Multi-step design (pre-check → action → verify → cleanup)
- Plugin-first philosophy
- Error handlers on risky steps

**Validation Checklist:**
- YAML structure valid
- Variable syntax correct
- All steps have descriptions
- Bash scripts start with `set -euo pipefail`
- PowerShell scripts include `fileExtension: .ps1`
- Pre-check/post-verification for destructive actions

### How It Works

When you say:
```
"Generate a job that monitors disk usage and alerts if over 80%"
```

The skill:
1. Parses: "monitor" (intent), "disk usage" (what), "80%" (threshold), "alerts" (action)
2. Applies safety: pre-check → measure → evaluate → report
3. Selects plugins: `exec` for `df`, log filter for capture
4. Handles variables: `@option.threshold@` in script, `${data.usage}` in conditional
5. Generates: 4-step job with error handlers and ROI calculation

**Output:** Pure YAML, no explanations, no markdown fences

---

## Component 2: Context Files

**Location:** `.claude/skills/rundeck-job-generator/references/`

**Purpose:** Reference library the skill reads during generation.

### Three Core Files

#### 1. patterns.md

Common integration patterns and templates:

- **PagerDuty Integration** - Event notification plugin with required fields
- **Python Script Support** - Module installation check pattern
- **Wait for Execution** - result-executions plugin pattern
- **Script Templates** - Bash, PowerShell, Python with proper syntax
- **Options Reference** - Secure, choice, boolean, multi-value patterns

**Example Pattern:**
```yaml
## PagerDuty Integration

notification:
  onfailure:
    plugin:
      type: PagerDutyEventNotification
      configuration:
        action: trigger  # REQUIRED
        payload_severity: critical  # REQUIRED
        dedupe_key: ${job.id}
        service_key_storage_path: keys/pagerduty/integration-key
```

#### 2. plugin-library.md

25+ plugin configurations with exact field names:

- Job Reference (jobref)
- Sleep (nixy-waitfor)
- HTTP Request
- Ansible Module/Playbook
- SQL Runner
- Kubernetes (create/delete/describe/list/run)
- JSON Array Iterator
- Conditional Logic

**Example Plugin:**
```yaml
## HTTP Request

- description: Call API endpoint
  configuration:
    url: ${option.api-url}
    method: POST
    headers: |
      Authorization: Bearer ${option.api-token}
      Content-Type: application/json
    authentication: None
    sslVerify: 'true'
  nodeStep: true
  type: httpRequest
```

#### 3. formatting.md

YAML formatting rules and best practices:

- Indentation (2 spaces, no tabs)
- Multi-line scripts (`|-` for bash, `|` for Python)
- Boolean handling (unquoted in structure, quoted in plugin config)
- String quoting rules
- Script step requirements

### Why Context Files Matter

- **Skill** = HOW to think (process, rules, validation)
- **Context Files** = WHAT to reference (patterns, plugins, examples)
- **Together** = Consistent, production-ready output

Without context files, the skill would rely solely on AI training data (which may be outdated or incomplete).

With context files, the skill uses YOUR organization's proven patterns and latest plugin configurations.

---

## Component 3: Subagent (Job Tester)

**Location:** `.claude/agents/rundeck-job-tester.md`

**Purpose:** Autonomous testing workflow that validates generated jobs end-to-end.

### Workflow Steps

```
1. Parse User Request
   ↓
2. Generate Job YAML (calls job-generator skill)
   ↓
3. Upload to Cluster (rd-cli-upload skill)
   ↓
4. Execute Job (rd-cli-execute skill)
   ↓
5. Validate Results (rd-cli-validate skill)
   ↓
6. Report to User
```

### Supporting Skills

**rd-cli-upload:**
- Configures RD CLI connection
- Validates YAML syntax
- Uploads job to test project
- Returns job UUID

**rd-cli-execute:**
- Triggers job execution
- Polls status every 5 seconds
- Maximum wait: 5 minutes
- Returns execution ID and status

**rd-cli-validate:**
- Fetches execution logs
- Checks for expected patterns
- Verifies captured data
- Validates all steps executed
- Returns pass/fail with details

### Error Handling

Each stage can fail independently:

**Generation fails:**
- Ask user for clarification
- Retry with refined instructions

**Upload fails:**
- YAML syntax error → Fix and retry
- Plugin not found → Use alternative (script step)
- Authentication error → Check $RD_TOKEN

**Execution fails:**
- Examine logs for root cause
- Check node filter matches
- Verify plugin dependencies

**Validation fails:**
- Compare expected vs actual output
- Identify which step failed
- Suggest improvements

### Why Autonomous Testing?

**Manual approach:**
1. Generate YAML
2. Review YAML
3. Upload via UI or CLI
4. Execute job
5. Check logs
6. Verify output

**Time:** 15-30 minutes per job

**Autonomous approach:**
1. Generate and test in one command

**Time:** 30 seconds per job

**Benefits:**
- ✅ 95% faster iteration
- ✅ Catches issues before production
- ✅ Consistent validation criteria
- ✅ Learning loop (failures improve future generations)

---

## Data Flow Diagram

```mermaid
graph TD
    Start([User: Generate disk monitor job]) --> Parse[Skill: Parse Request]
    
    Parse --> Search[Skill: Search Patterns]
    Search --> Rules[Skill: Apply Safety Rules]
    Rules --> Generate[Skill: Generate YAML]
    
    Generate --> Save[Save to artifacts/genai-jobs/]
    Save --> Upload[rd-cli-upload]
    
    Upload --> Execute[rd-cli-execute]
    Execute --> Poll[Poll Status Loop]
    Poll --> |Still running| Wait[Wait 5s]
    Wait --> Poll
    Poll --> |Complete| Validate[rd-cli-validate]
    
    Validate --> Logs[Fetch Logs]
    Logs --> Match[Pattern Match]
    Match --> Data[Check Data]
    Data --> Steps[Verify Steps]
    
    Steps --> Report[Generate Report]
    Report --> User([User: Test Results + Execution URL])
    
    style Start fill:#e1f5ff
    style Generate fill:#ffe1f5
    style Upload fill:#fff4e1
    style Execute fill:#fff4e1
    style Validate fill:#fff4e1
    style Report fill:#e1ffe1
    style User fill:#e1f5ff
```

---

## File System Layout

```
claude-code-rundeck-job-generator/
│
├── .claude/
│   ├── skills/
│   │   ├── rundeck-job-generator/
│   │   │   ├── SKILL.md              ← Generation logic
│   │   │   └── references/
│   │   │       ├── patterns.md       ← Integration templates
│   │   │       ├── plugin-library.md ← Plugin configs
│   │   │       └── formatting.md     ← YAML rules
│   │   │
│   │   ├── rd-cli-upload/
│   │   │   └── SKILL.md              ← Upload logic
│   │   │
│   │   ├── rd-cli-execute/
│   │   │   └── SKILL.md              ← Execution logic
│   │   │
│   │   └── rd-cli-validate/
│   │       └── SKILL.md              ← Validation logic
│   │
│   └── agents/
│       └── rundeck-job-tester.md     ← Testing workflow
│
├── artifacts/
│   └── genai-jobs/                   ← Generated YAML files
│
├── docs/                             ← Documentation
│
└── examples/
    └── generated-jobs/                ← Sample YAML with prompts
```

---

## Interaction Patterns

### Pattern 1: Generation Only

```
User → Skill → YAML File
```

**Use when:** You want to review YAML before uploading, or upload manually.

**Command:**
```
> Generate a job that monitors API health
```

**Result:** YAML saved to `artifacts/genai-jobs/<job-name>.yaml`

---

### Pattern 2: Autonomous Testing

```
User → Agent → Skill → Upload → Execute → Validate → Report
```

**Use when:** You want end-to-end validation with zero manual steps.

**Command:**
```
> Generate a job that monitors API health. Test it on my cluster.
```

**Result:** Test report with execution URL

---

### Pattern 3: Iterative Refinement

```
User → Agent → [Test Fails] → User refines prompt → Agent → [Test Passes]
```

**Use when:** First generation doesn't match expectations.

**Example:**
```
User: "Generate a monitoring job"
Agent: [generates, tests, fails - too generic]

User: "Generate a job that monitors /health endpoint at https://api.example.com, 
       captures response time, alerts if response > 2 seconds"
Agent: [generates, tests, passes - specific requirements met]
```

---

## Key Design Decisions

### 1. Skills vs Inline Logic

**Why skills?**
- Reusable across conversations
- Updatable without changing agent code
- Shareable across team
- Version controllable

**Why not inline?**
- Would require repeating logic in every prompt
- Harder to maintain consistency
- Can't leverage community improvements

---

### 2. Context Files vs AI Training Data

**Why context files?**
- Always up-to-date with latest plugins
- Reflects YOUR organization's patterns
- Avoids hallucinated plugin configurations
- Faster than web search

**Why not training data alone?**
- Training data may be outdated
- Doesn't know your specific patterns
- Can't reference your job library

---

### 3. Autonomous Testing vs Manual

**Why autonomous?**
- 95% time savings
- Consistent validation
- Catches issues earlier
- Learning loop

**Why not manual only?**
- Too slow for rapid iteration
- Inconsistent validation criteria
- Easy to skip validation
- Doesn't inform future generations

---

### 4. Dedicated Test Project

**Why?**
- Isolates testing from production
- Safe environment for experimentation
- Easy cleanup of test artifacts
- Clear separation of concerns

**Why not production project?**
- Risk of affecting live jobs
- Clutter with test artifacts
- Harder to identify test jobs

---

## Security Model

### Secrets Management

- API tokens stored in environment variables (not in code)
- Rundeck jobs use Key Storage for credentials
- Secure options use `storagePath: keys/...`
- No hardcoded secrets in generated YAML

### Execution Isolation

- Test jobs run in dedicated project
- Test runner has limited permissions
- No access to production resources
- Logs sanitized before reporting

### YAML Validation

- Syntax validation before upload
- Plugin availability check
- Variable syntax validation
- No script injection vulnerabilities

---

## Extending the System

### Add Organization Patterns

Edit `references/patterns.md`:

```markdown
## Internal Monitoring API

\`\`\`yaml
- description: Call internal monitoring
  configuration:
    url: https://monitoring.internal.company.com/api/v1/metrics
    method: POST
    headers: |
      Authorization: Bearer ${option.api-token}
  type: httpRequest
\`\`\`
```

### Enforce Company Policies

Edit `SKILL.md` → Security Hardening:

```markdown
- **Company requirement**: All production jobs must include approval gate
- **Naming convention**: Jobs must follow `<team>-<action>-<target>` format
- **Required tags**: All jobs must include `team:<team-name>`, `env:<environment>`
```

### Add Custom Plugins

Edit `references/plugin-library.md`:

```markdown
## Custom Plugin: ServiceNow Integration

\`\`\`yaml
- description: Create ServiceNow incident
  configuration:
    instance: ${option.snow-instance}
    table: incident
    ...
  type: servicenow-step
\`\`\`
```

---

## Next Steps

1. **Read** [Quickstart Guide](quickstart.md) for setup
2. **Try** [Examples](examples.md) to see it in action
3. **Customize** skills and patterns for your org
4. **Share** learnings back to community

---

## Resources

- [Quickstart](quickstart.md) - 5-minute setup
- [Examples](examples.md) - 15+ sample prompts
- [Troubleshooting](troubleshooting.md) - Common issues
- [Main README](../README.md) - Full documentation
