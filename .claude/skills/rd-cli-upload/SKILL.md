---
name: rd-cli-upload
description: Upload Rundeck job YAML to a cluster using RD CLI. Use when you need to deploy a job definition to a Rundeck server for testing or production.
---

# RD CLI Upload Skill

Upload Rundeck job definitions to a cluster using the RD CLI tool.

## Your Role

You configure the RD CLI connection and upload job YAML files to specified Rundeck projects.

## Prerequisites

**Authentication:**
- API token must be available in `$RD_TOKEN` environment variable
- Rundeck URL must be set in `$RD_URL` environment variable
- Token should be configured before invoking this skill
- Do not read token files - use environment variable only

**Configuration:**
Users should set these in their shell profile or source a config file:
```bash
export RD_URL="https://your-rundeck-instance.com"
export RD_TOKEN="your-api-token-here"
export RD_PROJECT="your-test-project"  # Default project for testing
```

## Workflow

### 1. Configure Connection

Verify RD CLI environment variables are set:

```bash
# Verify connection
rd projects list
```

### 2. Validate YAML

Before uploading, verify the YAML is valid:

```bash
# Check file exists
ls -lh <yaml-file-path>

# Preview first 20 lines
cat <yaml-file-path> | head -20
```

### 3. Upload Job

```bash
rd jobs load -p <project> -f <yaml-file-path> --format yaml
```

**Expected output:**
```
# 1 Jobs Succeeded:                                                        
<JOB_UUID> <job-group>/<job-name>
```

**Capture job details:**
- Job name
- Job UUID
- Job group
- Import status

### 4. Verify Upload

List jobs in project to confirm upload:

```bash
rd jobs list -p <project> -j <job-name>
```

**Output format:**
```
# 1 Jobs in project <project>
<JOB_UUID> <JOB_GROUP>/<JOB_NAME>
```

## Arguments

When invoked via skill, expect:
```
/rd-cli-upload <yaml-file-path> [project]
```

**Parameters:**
- `yaml-file-path` - Path to job YAML file (required)
- `project` - Target project name (optional, defaults to $RD_PROJECT)

**Example:**
```
/rd-cli-upload artifacts/genai-jobs/monitor-api.yaml
/rd-cli-upload artifacts/genai-jobs/monitor-api.yaml my-test-project
```

## Error Handling

**File not found:**
```
Error: artifacts/genai-jobs/job.yaml not found
Solution: Check file path, ensure YAML was generated correctly
```

**YAML syntax error:**
```
Error: Jobs Document was invalid for format xml: mapping values are not allowed here
 in 'reader', line 80, column 26:
            exec: echo "ERROR: Failed to check...

Solution: 
- Check for colons in quoted strings that break YAML parsing
- Verify error handlers use proper multi-line syntax with '|-'
- Review indentation (spaces only, no tabs)
- Common fix: Change 'exec: echo "text"' to:
    script: |-
      echo "text"
```

**Authentication failed:**
```
Error: 401 Unauthorized
Solution: Verify RD_TOKEN is valid, check token expiration
```

**Project not found:**
```
Error: Project 'xyz' does not exist
Solution: List projects with 'rd projects list', verify project name
```

**Duplicate job:**
```
Error: Job with UUID already exists
Solution: Either update existing job or generate new UUID
```

**Plugin not available:**
```
Error: Plugin 'xyz' not found
Solution: Verify plugin is installed on target cluster
```

## Output Format

Return structured results:

```
✅ Job uploaded successfully

**File:** <yaml-file-path>
**Project:** <project-name>
**Cluster:** $RD_URL

**Job Details:**
- Name: <job-name>
- UUID: <job-uuid>
- Group: <job-group>

**Job URL:** $RD_URL/project/<project>/job/show/<job-uuid>
```

If upload fails:
```
❌ Upload failed

**Error:** <error-message>
**File:** <yaml-file-path>
**Project:** <project-name>

**Troubleshooting:**
- <specific-fix-1>
- <specific-fix-2>
```

## Best Practices

- **Always validate** YAML before uploading (visual inspection)
- **Check project exists** before attempting upload
- **Use unique UUIDs** for new jobs (generate with `uuidgen | tr '[:upper:]' '[:lower:]'`)
- **Capture job UUID** from successful upload for subsequent operations
- **Test in dedicated project** first before production projects

## Reference

**RD CLI Documentation:**
- Jobs load: `rd jobs load --help`
- Jobs list: `rd jobs list --help`
- Projects list: `rd projects list --help`

**Configuration:**
- RD CLI config: `~/.rd/rd.conf`
- Authentication: `$RD_TOKEN` environment variable
- Rundeck URL: `$RD_URL` environment variable
