---
name: rd-cli-execute
description: Execute a Rundeck job using RD CLI and wait for completion. Use when you need to run a job and get its execution status and ID.
---

# RD CLI Execute Skill

Execute Rundeck jobs via RD CLI and monitor execution status.

## Your Role

You trigger job executions, monitor progress, and return execution results.

## Prerequisites

- RD CLI installed and configured
- Valid authentication to target cluster (`$RD_URL` and `$RD_TOKEN`)
- Job UUID or job name

## Workflow

### 1. Configure Connection

Verify RD CLI environment variables are set:

```bash
# Verify connection
rd projects list
```

### 2. Execute Job

**By UUID (preferred):**
```bash
rd run -p <project> -i <job-uuid>
```

**By name:**
```bash
rd run -p <project> -j <job-name>
```

**With options:**
```bash
rd run -p <project> -i <job-uuid> -- -option1 value1 -option2 value2
```

**Expected output:**
```
Execution started: [<execution-id>]
```

**Capture:** Execution ID from output (numeric value in brackets).

### 3. Follow Execution

Follow the execution in real-time until completion:

```bash
rd executions follow --eid <execution-id>
```

**Behavior:**
- Streams job output in real-time
- Blocks terminal until job completes
- Automatically exits when execution finishes
- Exit code reflects execution status (0 = success, non-zero = failure)

**Expected output:**
```
[execution output streams here...]
Execution <execution-id> completed with status: succeeded
```

### 4. Get Execution Details

After follow completes, optionally fetch structured details:

```bash
rd executions info -e <execution-id>
```

**Capture:**
- Final status (succeeded, failed, aborted)
- Duration
- End time
- Output summary

## Arguments

When invoked via skill, expect:
```
/rd-cli-execute <job-identifier> [project] [options]
```

**Parameters:**
- `job-identifier` - Job UUID or job name (required)
- `project` - Target project (optional, defaults to $RD_PROJECT)
- `options` - Job options as key=value pairs (optional)

**Examples:**
```
/rd-cli-execute a1b2c3d4-e5f6-7890-abcd-ef1234567890
/rd-cli-execute "test-monitor-api" my-test-project environment=dev
/rd-cli-execute <uuid> my-test-project node-filter=my-runner-node
```

## Execution Flow

Simple implementation:

```bash
#!/bin/bash
EXECUTION_ID=$1

# Follow execution until completion
rd executions follow --eid $EXECUTION_ID

# Check exit code
if [ $? -eq 0 ]; then
  echo "✅ Execution completed successfully"
  rd executions info -e $EXECUTION_ID
else
  echo "❌ Execution failed"
  rd executions info -e $EXECUTION_ID
  exit 1
fi
```

## Error Handling

**Job not found:**
```
Error: Job '<uuid>' not found in project '<project>'
Solution: Verify job UUID, check job was uploaded successfully
```

**Execution failed to start:**
```
Error: Failed to execute job
Solution: Check job has executionEnabled: true, verify authentication
```

**Node filter no match:**
```
Error: No nodes matched the filter
Solution: Verify node-filter matches available nodes, check node availability
```

**Missing required options:**
```
Error: Required option 'xyz' not provided
Solution: Check job definition, provide missing options in execution command
```

**Execution interrupted:**
```
Error: Follow command interrupted (Ctrl+C)
Solution: Execution continues running on server, check status with: rd executions query -i <execution-id>
```

## Output Format

Return structured results:

```
✅ Job execution completed

**Execution ID:** <execution-id>
**Status:** <succeeded|failed|aborted>
**Duration:** <duration>

**Job Details:**
- Name: <job-name>
- Project: <project-name>
- Started: <start-time>
- Ended: <end-time>

**Execution URL:** $RD_URL/project/<project>/execution/show/<execution-id>

**Next Step:** Use /rd-cli-validate to check execution output
```

If execution fails:
```
❌ Job execution failed

**Execution ID:** <execution-id>
**Status:** FAILED
**Duration:** <duration>

**Execution URL:** $RD_URL/project/<project>/execution/show/<execution-id>

**Troubleshooting:**
- Check execution logs for error details
- Verify node connectivity
- Check plugin dependencies
```

## Execution with Options

**Simple options:**
```bash
rd run -p <project> -j <uuid> -- -environment dev -action restart
```

**Secure options:**
```bash
# Secure options must be passed interactively or via file
rd run -p <project> -j <uuid> -- -password @secure.txt
```

**Multi-value options:**
```bash
rd run -p <project> -j <uuid> -- -servers server1,server2,server3
```

## Status Values

**Running states:**
- `running` - Execution in progress
- `scheduled` - Queued for execution

**Completed states:**
- `succeeded` - Execution completed successfully (exit code 0)
- `failed` - Execution failed (non-zero exit code or error)
- `aborted` - Execution manually killed
- `timedout` - Execution exceeded timeout limit
- `failed-with-retry` - Execution failed but will retry

## Best Practices

- **Always follow** execution to completion using `rd executions follow --eid`
- **Capture execution ID** immediately from run command output
- **Use UUID** instead of job name for more reliable execution
- **Provide required options** to avoid execution failures
- **Check node availability** before executing node-targeted jobs
- **Stream output** provides real-time feedback on long-running jobs

## Reference

**RD CLI Documentation:**
- Run job: `rd run --help`
- Query execution: `rd executions query --help`
- Get execution info: `rd executions info --help`
- Follow execution: `rd executions follow --help`
- Kill execution: `rd executions kill --help`

**Useful commands:**
```bash
# Follow execution logs in real-time
rd executions follow --eid <execution-id>

# Get execution output
rd executions follow <execution-id>

# Kill running execution
rd executions kill <execution-id>

# List recent executions
rd executions list -p <project> --recent 10
```
