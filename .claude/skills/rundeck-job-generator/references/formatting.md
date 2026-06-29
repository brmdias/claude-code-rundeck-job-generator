# YAML Formatting Reference

Detailed rules for Rundeck job YAML formatting, data types, and structures.

## Indentation Rules

- **Use 2 spaces per level** (NEVER tabs)
- **Consistent indentation throughout**
- **Array items:** `- ` (dash + space)
- Multi-line content starts on next line, indented 2 spaces from parent

### Example Structure

```yaml
options:
- name: first
  value: x
  description: First option
- name: second
  value: y
  description: Second option
```

---

## Multi-line Scripts

### Bash Scripts

Use `script: |-` (literal block, strip trailing newline):

```yaml
- description: Bash script example
  script: |-
    #!/bin/bash
    set -euo pipefail
    
    echo "Line 1"
    echo "Line 2"
  scriptInterpreter: bash
  interpreterArgsQuoted: false
```

### Python Scripts

Use `script: |` (literal block, preserve newline):

```yaml
- description: Python script example
  script: |
    #!/usr/bin/env python3
    import sys
    
    print("Line 1")
    print("Line 2")
  scriptInterpreter: python3
  interpreterArgsQuoted: false
```

### PowerShell Scripts

Use `script: |-` with required fields:

```yaml
- description: PowerShell script example
  script: |-
    $ErrorActionPreference = "Stop"
    
    Write-Host "Line 1"
    Write-Host "Line 2"
  scriptInterpreter: powershell.exe
  fileExtension: .ps1
  interpreterArgsQuoted: false
```

---

## Boolean Values

### In Structure Fields

Use unquoted `true`, `false`, `null`:

```yaml
executionEnabled: true
nodeFilterEditable: false
scheduleEnabled: true
```

### In Plugin Configuration Strings

Use quoted `'true'`, `'false'`:

```yaml
configuration:
  sslVerify: 'true'
  printResponse: 'true'
  logData: 'true'
  hideOutput: 'false'
```

**Rule:** Structure uses unquoted booleans, plugin config strings use quoted booleans.

---

## String Values

### Plain Strings

No quotes needed for simple alphanumeric strings:

```yaml
name: my-job-name
description: This is a description
group: genai/monitoring
```

### Strings with Special Characters

Use single quotes:

```yaml
description: 'This string has: special characters'
filter: 'name="value" AND status="active"'
```

### Inline JSON

Use single quotes for JSON strings:

```yaml
headers: '{"Content-Type":"application/json","Authorization":"Bearer token"}'
body: '{"key":"value","nested":{"data":"here"}}'
```

### Multi-line Strings

Use literal block scalars:

```yaml
description: |-
  This is a multi-line description.
  It can span several lines.
  Trailing newline is stripped.

description: |
  This is a multi-line description.
  It can span several lines.
  Trailing newline is preserved.
```

**Rule:** Use `|-` (strip) for most cases, `|` (preserve) for Python scripts.

---

## Number Values

### In Configuration Strings

Use quoted numbers:

```yaml
configuration:
  timeout: '30000'
  responseCode: '200'
  duration: '30'
  cycles: '1'
  threadcount: '1'
```

### In Structural Fields

Use unquoted numbers:

```yaml
sequence:
  keepgoing: false
  strategy: sequential
nodefilters:
  dispatch:
    threadcount: '1'    # Note: this is a STRING in the spec
```

**Rule:** Plugin configuration values are almost always quoted strings. Follow KB examples for each plugin.

---

## Arrays

### Simple Arrays

```yaml
values:
- development
- staging
- production
```

### Arrays of Objects

```yaml
options:
- name: first
  value: x
  required: true
- name: second
  value: y
  required: false
```

### Nested Arrays (Conditional Groups)

```yaml
conditionGroups:
- - key: ${option.environment}
    operator: ==
    value: Production
  - key: ${option.version}
    operator: '!='
    value: 1.0.0
- - key: ${option.environment}
    operator: ==
    value: Staging
```

---

## Objects

### Simple Objects

```yaml
configuration:
  key1: value1
  key2: value2
  key3: value3
```

### Nested Objects

```yaml
nodefilters:
  dispatch:
    excludePrecedence: true
    keepgoing: false
    rankOrder: ascending
    threadcount: '1'
  filter: ${option.node-filter}
```

---

## Variable Syntax in YAML

### Inside `script` Blocks

Use `@context.name@` syntax:

```yaml
script: |-
  #!/bin/bash
  set -euo pipefail
  
  OPTION_VALUE="@option.environment@"
  CAPTURED_DATA="@data.version@"
  JOB_NAME="@job.name@"
  
  echo "Environment: ${OPTION_VALUE}"
```

### Everywhere Else

Use `${context.name}` syntax:

```yaml
configuration:
  remoteUrl: https://api.example.com/${option.environment}/health
  headers: '{"X-Job-Name":"${job.name}"}'
  
filter: ${option.node-filter}

description: Deploy to ${option.environment}

jobref:
  args: -environment ${option.environment} -version ${data.version}
```

### PowerShell Variable Assignment

Use `@option.name@` in PowerShell scripts:

```yaml
script: |-
  $Environment = "@option.environment@"
  $Version = "@data.version@"
  
  Write-Host "Processing: $Environment"
```

**Do NOT use `${option.name}` inside PowerShell scripts** - this conflicts with PowerShell variable syntax.

---

## Special Considerations

### Validated Configuration Fields

Some plugin configuration fields are validated at job import time and MUST be literal values (not variables):

**Cannot use variables:**
- `outputFormat` (must be literal: `JSON`, `YAML`, `Simple List`)
- `objectType` (must be literal K8s kind: `Pods`, `Deployments`, etc.)
- `imagePullPolicy` (must be literal: `IfNotPresent`, `Always`, `Never`)
- `duration` (must be literal number string: `'30'`, `'60'`)
- `method` (must be literal: `GET`, `POST`, etc.)

**Can use variables:**
- `objectYaml` (full manifest with variable substitution)
- `namespace` (can be `${option.namespace}`)
- `objectName` (can be `${option.pod_name}`)
- `remoteUrl` (can be `https://api.example.com/${option.environment}/endpoint`)
- `script` (variables resolved before execution)

---

## Common Mistakes to Avoid

### ❌ Incorrect: Using @ syntax outside scripts

```yaml
configuration:
  remoteUrl: https://api.example.com/@option.environment@/health  # WRONG
```

### ✅ Correct: Using ${} syntax in configuration

```yaml
configuration:
  remoteUrl: https://api.example.com/${option.environment}/health  # RIGHT
```

---

### ❌ Incorrect: Using RD_* environment variables

```yaml
script: |-
  #!/bin/bash
  echo "Job ID: ${RD_JOB_ID}"        # WRONG - unreliable
  echo "Data: ${RD_DATA_VERSION}"    # WRONG - unreliable
```

### ✅ Correct: Using @ syntax in scripts

```yaml
script: |-
  #!/bin/bash
  echo "Job ID: @job.id@"            # RIGHT
  echo "Data: @data.version@"        # RIGHT
```

---

### ❌ Incorrect: Multi-line logic in exec

```yaml
- exec: |
    if [ -f /tmp/file ]; then
      cat /tmp/file
    else
      echo "File not found"
    fi
```

### ✅ Correct: Multi-line logic in script

```yaml
- script: |-
    #!/bin/bash
    set -euo pipefail
    
    if [ -f /tmp/file ]; then
      cat /tmp/file
    else
      echo "File not found"
    fi
  scriptInterpreter: bash
  interpreterArgsQuoted: false
```

---

### ❌ Incorrect: PowerShell without fileExtension

```yaml
- script: |-
    Write-Host "Hello"
  scriptInterpreter: powershell.exe
  interpreterArgsQuoted: false
```

### ✅ Correct: PowerShell with fileExtension

```yaml
- script: |-
    Write-Host "Hello"
  scriptInterpreter: powershell.exe
  fileExtension: .ps1
  interpreterArgsQuoted: false
```

---

### ❌ Incorrect: Assuming variables carry over between steps

```yaml
- description: Step 1
  script: |-
    #!/bin/bash
    MY_VAR="value"
    
- description: Step 2
  script: |-
    #!/bin/bash
    echo "${MY_VAR}"    # WRONG - MY_VAR is not defined here
```

### ✅ Correct: Capturing and passing data

```yaml
- description: Step 1
  script: |-
    #!/bin/bash
    MY_VAR="value"
    echo "my_var=${MY_VAR}"
  plugins:
    LogFilter:
    - type: key-value-data
      config:
        regex: ^(my_var)=(.+)$
        logData: 'true'
    
- description: Step 2
  script: |-
    #!/bin/bash
    echo "@data.my_var@"    # RIGHT - access captured data
```

---

## UUID Generation

Generate UUID for job `id` and `uuid` fields:

```bash
uuidgen | tr '[:upper:]' '[:lower:]'
```

Example output: `a3f2c8d1-4b6e-4f3a-9c2d-7e8f1a5b3c4d`

Both `id` and `uuid` fields must use the same value:

```yaml
- name: my-job-name
  id: a3f2c8d1-4b6e-4f3a-9c2d-7e8f1a5b3c4d
  uuid: a3f2c8d1-4b6e-4f3a-9c2d-7e8f1a5b3c4d
```
