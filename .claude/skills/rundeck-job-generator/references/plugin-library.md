# Plugin Step Library

All formats validated from real Rundeck exports. Use exact field names and structures.

## Table of Contents

- [Job Reference (jobref)](#job-reference-jobref)
- [Sleep](#sleep)
- [HTTP Request](#http-request)
- [Ansible Module](#ansible-module)
- [Ansible Inline Playbook](#ansible-inline-playbook)
- [SQL Runner](#sql-runner)
- [Kubernetes - Create Object](#kubernetes---create-object)
- [Kubernetes - Delete Object](#kubernetes---delete-object)
- [Kubernetes - Describe Object](#kubernetes---describe-object)
- [Kubernetes - List Objects](#kubernetes---list-objects)
- [Kubernetes - Run Script in Container](#kubernetes---run-script-in-container)
- [JSON Array Iterator](#json-array-iterator)
- [Conditional Logic](#conditional-logic)

---

## Job Reference (jobref)

Calls another Rundeck job. Native step type -- no `type` field, use `jobref` directly.

```yaml
- description: Run downstream deployment job
  jobref:
    args: -option1 value -option2 value
    childNodes: true
    failOnDisable: true
    group: Deployment/AWS
    ignoreNotifications: true
    importOptions: true
    name: Target Job Name
    nodeStep: 'true'
    nodefilters:
      dispatch:
        nodeIntersect: true
    project: project-name
    uuid: dadc0afe-911b-4265-ba1f-5fe512cada39
```

- `args` passes options using `-optionName value` syntax
- `importOptions: true` forwards parent options to child
- `uuid` is optional but resilient to job renames
- `project` for cross-project references

---

## Sleep

Pauses execution. Workflow-level or node-level.

**PREFERRED: nixy-waitfor-sleep plugin** (supports both):

```yaml
- configuration:
    cycles: '1'
    interval: 30s
    progress: 'true'
  description: Wait for configuration to propagate
  nodeStep: true
  type: nixy-waitfor-sleep-workflow-node-step
```

**Configuration:**
- `cycles`: Number of sleep cycles (string)
- `interval`: Duration per cycle with unit suffix (e.g., `30s`, `5m`, `1h`)
- `progress`: Show progress indicator (`'true'` or `'false'`)
- `nodeStep`: `true` for node-level, `false` for workflow-level

**Alternative: Built-in sleep** (workflow-level only):

```yaml
- configuration:
    duration: '30'
  description: Wait for service stabilisation
  nodeStep: false
  type: sleep
```

- `duration`: Seconds as STRING -- must be LITERAL value, not `${option.name}`
- `nodeStep`: `false` always

**Preference reason:** nixy-waitfor-sleep is more flexible (node/workflow), shows progress, human-readable time units.

---

## HTTP Request

Makes HTTP calls from the target node.

```yaml
- configuration:
    remoteUrl: https://api.example.com/health
    method: GET
    headers: '{"Content-Type":"application/json"}'
    body: '{"key":"value"}'
    authentication: None
    responseCode: '200'
    timeout: '30000'
    sslVerify: 'true'
    printResponse: 'true'
    printResponseToFile: 'true'
    proxySettings: 'false'
  description: Check API health
  nodeStep: true
  type: edu.ohio.ais.rundeck.HttpWorkflowNodeStepPlugin
```

- `method`: GET, POST, PUT, DELETE, PATCH, HEAD, OPTIONS
- `authentication`: None, Basic, or OAuth
- `timeout`: MILLISECONDS as string (30000 = 30s)
- `responseCode`: step fails if actual code doesn't match
- `headers`/`body`: JSON strings with single quotes
- Only include fields you need

---

## Ansible Module

Runs a single Ansible module (ad-hoc command). Workflow step -- Ansible manages its own nodes.

```yaml
- configuration:
    ansible-base-dir-path: /etc/ansible
    ansible-become: 'true'
    ansible-become-method: sudo
    ansible-become-password-storage-path: keys/ansible/become-password
    ansible-become-user: root
    ansible-binaries-dir-path: /usr/bin
    ansible-inventory-inline: host1,host2,
    ansible-module: shell
    ansible-module-args: -a "uptime"
    ansible-ssh-auth-type: privateKey
    ansible-ssh-key-storage-path: keys/ansible/ssh-key
    ansible-ssh-timeout: '30'
  description: Run Ansible ad-hoc command
  nodeStep: false
  type: com.batix.rundeck.plugins.AnsibleModuleWorkflowStep
```

- `ansible-ssh-auth-type`: `privateKey` or `password`
- `ansible-module`: Ansible module name (`shell`, `copy`, `yum`, `service`, etc.)
- `nodeStep: false` -- Ansible manages targeting

---

## Ansible Inline Playbook

Runs an inline Ansible playbook defined in the job.

```yaml
- configuration:
    ansible-base-dir-path: /etc/ansible
    ansible-become: 'true'
    ansible-become-method: sudo
    ansible-become-user: root
    ansible-binaries-dir-path: /usr/bin
    ansible-disable-limit: 'true'
    ansible-playbook-inline: |-
      ---
      - hosts: all
        tasks:
          - name: Ensure nginx is running
            service:
              name: nginx
              state: started
    ansible-ssh-auth-type: password
    ansible-ssh-password-storage-path: keys/ansible/ssh-password
    ansible-ssh-timeout: '10'
    ansible-ssh-user: deploy
  description: Run inline Ansible playbook
  nodeStep: false
  type: com.batix.rundeck.plugins.AnsiblePlaybookInlineWorkflowStep
```

- `ansible-playbook-inline` contains YAML playbook as newline-escaped string
- `nodeStep: false`

---

## SQL Runner

Executes SQL via JDBC. Node step -- runs per node.

```yaml
- configuration:
    commit: 'true'
    format: json
    jdbcDriver: com.mysql.jdbc.Driver
    jdbcUrl: jdbc:mysql://dbhost:3306/mydb
    passwordStoragePath: keys/database/password
    scriptBody: SELECT * FROM users WHERE active = 1;
    statementDelimiter: /
    user: rundeck_svc
  description: Query active users
  nodeStep: true
  type: org.rundeck.sqlrunner.SQLRunnerNodeStepPlugin
```

- `jdbcDriver` common values: `com.mysql.jdbc.Driver`, `org.postgresql.Driver`, `com.microsoft.sqlserver.jdbc.SQLServerDriver`
- `format`: `json`, `csv`, or `table`
- Prefer `passwordStoragePath` over `password`
- `scriptBody` for inline SQL; `scriptPath` for `.sql` files
- `statementDelimiter`: separator for multiple statements (default `/`)

---

## Kubernetes - Create Object

Creates any K8s resource from an inline YAML manifest.

```yaml
- configuration:
    namespace: default
    objectType: Pods
    objectYaml: |-
      apiVersion: v1
      kind: Pod
      metadata:
        name: my-pod
      spec:
        containers:
          - name: app
            image: nginx:latest
    outputFormat: JSON
  description: Create Kubernetes object
  nodeStep: true
  type: kubernetes-clusters-create-object
```

- `objectType`: any K8s kind -- Pods, Deployments, Services, ConfigMaps, Secrets, Jobs, StatefulSets, DaemonSets, Ingresses, PVCs, etc.
- `objectYaml`: full K8s manifest -- supports `${option.name}` substitution inside
- `outputFormat`: JSON or YAML

---

## Kubernetes - Delete Object

```yaml
- configuration:
    namespace: default
    objectName: ${option.deployment}
    objectType: Deployments
    outputFormat: JSON
  description: Delete Kubernetes object
  nodeStep: true
  type: kubernetes-clusters-delete-object
```

---

## Kubernetes - Describe Object

```yaml
- configuration:
    namespace: default
    objectName: ${option.pod_name}
    objectType: Pods
    outputFormat: JSON
  description: Describe Kubernetes object
  nodeStep: true
  type: kubernetes-clusters-describe-object
```

---

## Kubernetes - List Objects

```yaml
- configuration:
    namespace: default
    objectType: Pods
    outputFormat: Simple List
    allNamespaces: 'true'
    fieldSelector: status.phase=Running
    labelSelector: app=nginx
  description: List Kubernetes objects
  nodeStep: true
  type: kubernetes-clusters-list-objects
```

- `outputFormat`: `Simple List` or `JSON`
- `allNamespaces`, `fieldSelector`, `labelSelector` are all optional

---

## Kubernetes - Run Script in Container

Spins up an ad-hoc container in the cluster, runs a script, tears it down.

```yaml
- configuration:
    containerImage: dtzar/helm-kubectl
    imagePullPolicy: IfNotPresent
    invocationCommand: sh -c
    namespace: default
    script: |-
      #!/bin/sh
      kubectl get pods --all-namespaces
      kubectl get nodes
  description: Run script in ad-hoc container
  nodeStep: true
  type: kubernetes-clusters-run-script
```

- `containerImage`: Docker image with tools (`dtzar/helm-kubectl`, `bitnami/kubectl`, `alpine/k8s`)
- `imagePullPolicy`: `IfNotPresent`, `Always`, or `Never`
- `invocationCommand`: shell entrypoint (`sh -c`, `bash -c`)
- Container inherits service account RBAC of namespace

---

## Common K8s Rules

- `objectType`: any Kubernetes kind
- `namespace`: target namespace (default: `default`)
- `outputFormat`: JSON, YAML, or Simple List (list only)
- All fields optional except `objectType`
- `${option.name}` works inside `objectYaml` and free-text fields (`namespace`, `objectName`, `script`, `remoteUrl`)
- **CRITICAL:** Validated config fields (`outputFormat`, `objectType`, `imagePullPolicy`, `duration`) must be LITERAL VALUES -- they do NOT accept `${option.name}` substitution

---

## JSON Array Iterator

Iterates over a JSON array and executes a script for each item. Commercial feature (Rundeck Enterprise / Runbook Automation).

**Two variants:**
1. **Workflow step** (RECOMMENDED): `iterate-json-command-plugin` - runs locally
2. **Node step**: `iterate-json-script-nodestep-plugin` - runs on remote nodes

### Recommended: Workflow Step Variant

```yaml
- type: iterate-json-command-plugin
  nodeStep: false
  description: Process each project
  configuration:
    jsonArray: '@data.projects_json@'
    printIterationData: 'false'
    stopIterationOnFailure: 'false'
    script: |-
      #!/bin/bash
      set -euo pipefail
      
      PROJECT="$vars.name"
      echo "Processing project: ${PROJECT}"
      
      # Access JSON object properties via $vars.property_name
```

**Configuration:**
- `jsonArray` - JSON array inline or from captured data (e.g., `'@data.projects_json@'`)
- `printIterationData` - Verbose logging (`'true'` or `'false'`)
- `stopIterationOnFailure` - Halt loop on first failure (`'true'` or `'false'`)
- `script` - Script content to execute for each item

**Key rules:**
- JSON array must be **array of objects**: `[{"name":"project1"},{"name":"project2"}]`
- Access properties via `$vars.property_name` (e.g., `$vars.name`, `$vars.id`)
- `nodeStep: false` always
- Use `@option.name@` for job options inside script
- Use `@data.name@` to reference captured data
- Does NOT require `scriptInterpreter` or `interpreterArgsQuoted`
- Does NOT support `errorhandler` blocks

### Common Pattern - Discover then Iterate

```yaml
# Step 1: Build JSON array and capture it
- description: Discover all projects
  script: |-
    #!/bin/bash
    set -euo pipefail
    
    # Build JSON array of objects (not simple strings!)
    JSON_ARRAY='[{"name":"project1"},{"name":"project2"}]'
    
    # Output for log filter to capture
    echo "projects_json=${JSON_ARRAY}"
  scriptInterpreter: bash
  interpreterArgsQuoted: false
  plugins:
    LogFilter:
    - type: key-value-data-multilines
      config:
        captureMultipleKeysValues: 'true'
        hideOutput: 'false'
        logData: 'true'
        name: discovery
        regex: ^(.+?)\s*=\s*(.+)

# Step 2: Iterate over captured JSON array
- type: iterate-json-command-plugin
  nodeStep: false
  description: Process each project
  configuration:
    jsonArray: '@data.projects_json@'
    printIterationData: 'false'
    stopIterationOnFailure: 'false'
    script: |-
      #!/bin/bash
      set -euo pipefail
      
      PROJECT="$vars.name"
      echo "Processing: ${PROJECT}"
```

**Use when:**
- Processing dynamic lists discovered at runtime
- Cross-project orchestration
- Batch operations over variable-length arrays
- Fan-out pattern where each item needs identical processing

---

## Conditional Logic

Conditional logic steps execute sub-steps only when runtime conditions are met. Commercial feature (Rundeck Enterprise / Runbook Automation).

**CRITICAL: Use ONLY this format.** Alternate formats fail import validation.

```yaml
- conditionGroups:
  - - key: ${option.environment}
      operator: ==
      value: Production
    - key: ${option.version}
      operator: '!='
      value: 1.0.0
  - - key: ${option.environment}
      operator: ==
      value: Staging
  description: Deploy to production or staging
  nodeStep: true
  subSteps:
  - description: Step that runs when conditions match
    exec: echo "Condition met"
  - description: Another conditional sub-step
    script: |-
      #!/bin/bash
      set -euo pipefail
      echo "Running conditional logic"
    scriptInterpreter: bash
    interpreterArgsQuoted: false
  type: conditional
```

**Logic model:**
- Within a condition group (inner array) = AND: all must be true
- Between condition groups (outer array) = OR: step executes if ANY group is true
- Example: `(environment==Production AND version!=1.0.0) OR (environment==Staging)`

**Available operators:** `==`, `!=`, `contains`, `matches`, `>`, `<`

**Key references (use `${}` syntax):**
- `${option.<name>}` - Job options
- `${node.<attr>}` - Node attributes (e.g., `${node.osFamily}`, `${node.hostname}`)
- `${data.<name>}` - Captured data
- `${job.<field>}` - Job context (e.g., `${job.name}`, `${job.project}`)

**Constraints:**
- Maximum 5 conditions per group and 5 groups per step
- CANNOT nest conditionals
- Sub-steps must match parent type
- ONLY works with `sequential` and `parallel` strategies (NOT `node-first`)
- `nodeStep: true` always

**Format rules:**
- Type: `type: conditional` (NEVER `conditional.logic`)
- Condition key: `key` (NEVER `field`)
- Operators: symbol-based `==`, `!=` (NEVER word-based)
- Sub-steps key: `subSteps` (NEVER `steps`)
- Condition groups: array of arrays with `- -` notation
