# Common Patterns and Examples

This file contains frequently-used patterns, integration examples, and best practices.

## Table of Contents

- [PagerDuty Integration](#pagerduty-integration)
- [Python Script Support](#python-script-support)
- [Script Best Practices](#script-best-practices)
- [Wait for Execution Completion](#wait-for-execution-completion)
- [Options Reference](#options-reference)

---

## PagerDuty Integration

**CRITICAL:** The PagerDuty Event Notification plugin has TWO required fields:
1. `action` (trigger | acknowledge | resolve)
2. `payload_severity` (critical | warning | error | info)

Missing `payload_severity` will cause validation failure on job import.

```yaml
notification:
  onfailure:
    plugin:
      type: PagerDutyEventNotification
      configuration:
        action: trigger
        dedupe_key: ${job.id}
        service_key_storage_path: keys/pagerduty/integration-key
        payload_summary: '[FAILED] ${job.name} on ${option.node-filter}'
        payload_severity: critical
        payload_source: Runbook Automation
  onsuccess:
    plugin:
      type: PagerDutyEventNotification
      configuration:
        action: resolve
        dedupe_key: ${job.id}
        service_key_storage_path: keys/pagerduty/integration-key
        payload_summary: '[SUCCESS] ${job.name} completed'
        payload_severity: info
        payload_source: Runbook Automation
```

### Available PagerDuty Fields

- `pagerdutyUrl` - PagerDuty Service URL (default: https://events.pagerduty.com, EU: https://events.eu.pagerduty.com)
- `dedupe_key` - Deduplication key (use `${job.id}` for job-level, `${job.id}_${job.execid}` for execution-level)
- `service_key` - Integration Key (plain text, avoid in favor of storage path)
- `service_key_storage_path` - Integration Key from Key Storage (PREFERRED)
- **`action`** - trigger | acknowledge | resolve (REQUIRED)
- `payload_summary` - Alert description (supports variables)
- `payload_source` - Source identifier (e.g., "Runbook Automation", "${job.name}")
- **`payload_severity`** - critical | warning | error | info (REQUIRED)
- `component` - Component name (e.g., "${job.execid}")
- `group` - Group name (e.g., "${job.serverUrl}")
- `payload_class` - Event class (optional classification)
- `images` - Comma-separated image URLs (default: Rundeck logo)

### Including Captured Data in Notification Payloads (CRITICAL)

**`${data.<name>}` is NOT visible inside `notification` blocks.** Captured data is scoped to the workflow execution context (subsequent script/plugin/conditional steps) -- notifications render in a separate context and will send the literal, un-substituted string (e.g. `status ${data.http_status}`) instead of the value.

To include a captured value in a notification `payload_summary` (or any other notification field), uplift it first with an `export-var` workflow step, then reference `${export.<name>}` in the notification. See [Export Variable (export-var)](plugin-library.md#export-variable-export-var) for field details.

**Broken (data variable referenced directly in notification):**
```yaml
notification:
  onfailure:
    plugin:
      type: PagerDutyEventNotification
      configuration:
        action: trigger
        payload_severity: critical
        payload_summary: '[ALERT] /health check failed - status ${data.http_status}, response time ${data.response_time_ms}ms'
        service_key_storage_path: keys/pagerduty/integration-key
sequence:
  commands:
  - description: Check /health endpoint
    plugins:
      LogFilter:
      - type: key-value-data-multilines
        config:
          captureMultipleKeysValues: 'true'
          logData: 'true'
          name: health-check-data
          regex: ^(.+?)\s*=\s*(.+)
    script: |-
      #!/bin/bash
      set -euo pipefail
      echo "http_status=200"
      echo "response_time_ms=150"
    scriptInterpreter: bash
```

**Fixed (data uplifted to export, notification references `${export.*}`):**
```yaml
notification:
  onfailure:
    plugin:
      type: PagerDutyEventNotification
      configuration:
        action: trigger
        payload_severity: critical
        payload_summary: '[ALERT] /health check failed - status ${export.http_status}, response time ${export.response_time_ms}ms'
        service_key_storage_path: keys/pagerduty/integration-key
sequence:
  commands:
  - description: Check /health endpoint
    plugins:
      LogFilter:
      - type: key-value-data-multilines
        config:
          captureMultipleKeysValues: 'true'
          logData: 'true'
          name: health-check-data
          regex: ^(.+?)\s*=\s*(.+)
    script: |-
      #!/bin/bash
      set -euo pipefail
      echo "http_status=200"
      echo "response_time_ms=150"
    scriptInterpreter: bash
  - configuration:
      export: http_status
      group: export
      value: ${data.http_status*}
    description: Uplifting HTTP status data variable to be used in notifications
    nodeStep: false
    type: export-var
  - configuration:
      export: response_time_ms
      group: export
      value: ${data.response_time_ms*}
    description: Uplifting response time data variable to be used in notifications
    nodeStep: false
    type: export-var
```

**Rule:** Whenever a notification's `payload_summary` (or any notification field) needs a captured value, add one `export-var` step per value immediately after the capturing step, and reference `${export.<name>}` -- never `${data.<name>}` -- inside the `notification` block.

---

## Python Script Support

When a job uses Python, add a dedicated bash step BEFORE the first Python step to ensure pip modules are installed:

```yaml
- description: Check and install required Python modules
  script: |-
    #!/bin/bash
    set -euo pipefail
    
    MODULES="requests pyyaml"
    MISSING=""
    
    for MOD in ${MODULES}; do
      if ! python3 -c "import importlib; importlib.import_module('${MOD}'.split('==')[0].replace('-','_'))" 2>/dev/null; then
        echo "Missing: ${MOD}"
        MISSING="${MISSING} ${MOD}"
      else
        echo "OK:      ${MOD}"
      fi
    done
    
    if [ -n "${MISSING}" ]; then
      echo ""
      echo "Installing missing modules:${MISSING}"
      pip3 install --quiet ${MISSING}
      echo "Installation complete"
    else
      echo ""
      echo "All dependencies already installed"
    fi
  scriptInterpreter: bash
  interpreterArgsQuoted: false
```

**Rules:**
- Check each module before installing -- only install what is missing
- Only install what the job actually needs
- This step uses `scriptInterpreter: bash`, not `python3`
- Subsequent Python steps use `scriptInterpreter: python3`

---

## Script Best Practices

### General Guidelines

- **Start ALL bash scripts with** `set -euo pipefail`
- **Use `script: |-` for bash** (strips trailing newline)
- **Use `script: |` for Python** (preserves formatting)
- Multi-line blocks start on next line, indented 2 spaces from parent
- **Exit non-zero on failure** - Rundeck uses exit codes for step success
- **Echo meaningful progress messages** - they appear in execution log
- **For API interactions, always check HTTP response codes**
- **Research latest API version** before authoring integration jobs
- **Each step must re-declare shared constants** (base URLs, auth headers) - no assumptions about previous steps
- **Step isolation**: each step runs in its own shell process. NO variables carry over.

### Bash Script Template

```yaml
- description: Descriptive action name
  script: |-
    #!/bin/bash
    set -euo pipefail
    
    # Constants - redeclare in each step that needs them
    API_BASE="https://api.example.com"
    
    # Access job options
    ENVIRONMENT="@option.environment@"
    
    # Access captured data from previous steps
    APP_VERSION="@data.app_version@"
    
    # Your logic here
    echo "Processing: ${ENVIRONMENT}"
    
    # Capture data for next steps
    echo "result=success"
  scriptInterpreter: bash
  interpreterArgsQuoted: false
  plugins:
    LogFilter:
    - type: key-value-data
      config:
        regex: ^(result)=(.+)$
        logData: 'true'
```

### PowerShell Script Template

```yaml
- description: Descriptive action name
  script: |-
    $ErrorActionPreference = "Stop"
    
    # Access job options
    $Environment = "@option.environment@"
    
    # Access captured data
    $AppVersion = "@data.app_version@"
    
    # Your logic here
    Write-Host "Processing: $Environment"
    
    # Capture data for next steps
    Write-Host "result=success"
    
    # Error handling
    if ($LASTEXITCODE -ne 0) {
        Write-Host "error=command-failed"
        exit 1
    }
  scriptInterpreter: powershell.exe
  fileExtension: .ps1
  interpreterArgsQuoted: false
  plugins:
    LogFilter:
    - type: key-value-data
      config:
        regex: ^(result)=(.+)$
        logData: 'true'
```

### Python Script Template

```yaml
- description: Descriptive action name
  script: |
    #!/usr/bin/env python3
    import sys
    import os
    
    # Access job options (read from environment or parse from command)
    environment = "@option.environment@"
    
    # Access captured data
    app_version = "@data.app_version@"
    
    # Your logic here
    print(f"Processing: {environment}")
    
    # Capture data for next steps
    print("result=success")
    
    # Exit with status
    sys.exit(0)
  scriptInterpreter: python3
  interpreterArgsQuoted: false
  plugins:
    LogFilter:
    - type: key-value-data
      config:
        regex: ^(result)=(.+)$
        logData: 'true'
```

---

## Wait for Execution Completion

When a job triggers another execution via API and needs to wait for its completion, use the `result-executions` workflow step plugin instead of polling the API with curl commands.

### Use Case

- Job A starts Job B via API and captures the execution ID
- Job A needs to wait for Job B to complete before continuing
- Job A should fail if Job B fails

### Pattern

```yaml
- description: Wait for execution to complete
  configuration:
    executions: ${data.exec_id*}
    fail on failed execution: 'true'
    project: ${job.project}
  nodeStep: false
  type: result-executions
```

### Configuration Fields

- `executions`: Execution ID(s) to wait for. Use `${data.exec_id*}` to reference captured execution ID from previous step
- `fail on failed execution`: `'true'` (quoted) - fail this step if the monitored execution fails
- `project`: Project name where the execution is running. Use `${job.project}` for same project
- `nodeStep`: `false` - this is a workflow step, not a node step

### Complete Example

```yaml
- description: Trigger deployment job via API
  script: |-
    set -euo pipefail
    
    RUNDECK_URL="https://rundeck.example.com"
    API_TOKEN="@option.api_token@"
    JOB_UUID="abc123-def456-789"
    
    RESPONSE=$(curl -s -X POST "${RUNDECK_URL}/api/41/job/${JOB_UUID}/run" \
      -H "Accept: application/json" \
      -H "X-Rundeck-Auth-Token: ${API_TOKEN}" \
      -H "Content-Type: application/json")
    
    EXEC_ID=$(echo "$RESPONSE" | grep -o '"id":[0-9]*' | cut -d: -f2)
    echo "exec_id=${EXEC_ID}"
    echo "Triggered execution: ${EXEC_ID}"
  scriptInterpreter: bash
  interpreterArgsQuoted: false
  plugins:
    LogFilter:
    - type: key-value-data
      config:
        regex: ^(exec_id)=(.+)$
        logData: 'true'

- description: Wait for deployment to complete
  configuration:
    executions: ${data.exec_id*}
    fail on failed execution: 'true'
    project: ${job.project}
  nodeStep: false
  type: result-executions

- description: Verify deployment success
  script: |-
    set -euo pipefail
    echo "Deployment execution ${data.exec_id*} completed successfully"
    echo "Proceeding with post-deployment verification..."
  scriptInterpreter: bash
  interpreterArgsQuoted: false
```

### When to Use

✅ **Use result-executions when:**
- You need to wait for an execution to finish before proceeding
- You want built-in failure propagation (parent fails if child fails)
- You want Rundeck to handle the polling logic

❌ **Don't use result-executions when:**
- You want to check status immediately without waiting (use API query instead)
- You need custom logic based on execution state (use conditional steps with API calls)
- You're monitoring multiple executions with complex dependency logic

### Benefits

- **Simpler than polling**: No need to write sleep loops and status checks
- **Automatic failure handling**: Parent job fails if monitored execution fails
- **Clean logs**: Execution waiting is handled by the plugin, not custom scripts
- **Reliable**: Uses internal Rundeck APIs, no authentication or HTTP error handling needed

---

## Options Reference

### Text Option with Rich Description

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

### Secure Option (from Key Storage)

```yaml
- name: api-token
  label: API Token
  description: Authentication token for API calls. Loaded automatically from Rundeck Key Storage -- the operator does not need to enter this value manually. Never written to the execution log.
  valueExposed: true
  storagePath: keys/integrations/api-token
```

### Choice Option

```yaml
- name: action
  label: Action
  description: |-
    Action to perform on the target service.
    - restart: graceful restart with pre/post validation
    - stop: stop the service (requires manual restart)
    - status: check service status only (no changes made)
  enforced: true
  required: true
  value: status
  values:
  - restart
  - stop
  - status
  valuesListDelimiter: ','
```

### Boolean Option

```yaml
- name: dry-run
  label: Dry Run Mode
  description: |-
    When enabled, performs validation and shows planned changes without executing them.
    - true: validate only, no changes applied -- use to preview impact
    - false: execute the full operation
  enforced: true
  required: true
  value: 'true'
  values:
  - 'true'
  - 'false'
  valuesListDelimiter: ','
```

### Free-Text Option

```yaml
- name: custom-parameter
  label: Custom Parameter
  description: |-
    Free-form text parameter for advanced use cases. Passed directly to the underlying command.
    Leave empty to use defaults. Special characters are supported but may need escaping.
    Examples: "--max-retries=5", "region=us-east-1", "debug"
  required: false
```

### Multi-Value Option

```yaml
- name: services
  label: Services to Restart
  description: |-
    One or more services to target for restart operation. Select multiple by holding Ctrl/Cmd.
    The job will process each service in sequence with validation between each restart.
  enforced: true
  required: true
  multivalued: true
  delimiter: ','
  values:
  - nginx
  - apache
  - tomcat
  - postgresql
  valuesListDelimiter: ','
```

### Rules for Options

- **Include `valuesListDelimiter: ','` on ALL enforced option lists**
- **Secure options are never written to execution log**
- **Never hardcode credentials - always use Key Storage**
- **Rich descriptions are MANDATORY** - cover what it controls, values, defaults, edge cases
- **Boolean options use string values** `'true'` and `'false'` (quoted)
