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

### 3. Monitor Execution

Poll execution status until completion:

```bash
rd executions query -p <project> -i <execution-id>
```

**Expected output:**
```
Execution <execution-id>:
  Status: running | succeeded | failed
  Project: <project>
  User: <username>
  Job: <job-name>
  Started: <timestamp>
```

**Polling strategy:**
- Check status every 5 seconds
- Maximum wait: 5 minutes (300 seconds)
- If still running after 5 minutes, report timeout

### 4. Get Execution Details

Once completed, fetch full details:

```bash
rd executions info <execution-id>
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

## Status Polling Loop

Implement execution monitoring:

```bash
#!/bin/bash
EXECUTION_ID=$1
PROJECT=$2
MAX_WAIT=300  # 5 minutes
INTERVAL=5    # 5 seconds
ELAPSED=0

while [ $ELAPSED -lt $MAX_WAIT ]; do
  STATUS=$(rd executions query -p $PROJECT -i $EXECUTION_ID | grep "Status:" | awk '{print $2}')
  
  if [ "$STATUS" = "succeeded" ] || [ "$STATUS" = "failed" ] || [ "$STATUS" = "aborted" ]; then
    echo "Execution completed with status: $STATUS"
    exit 0
  fi
  
  sleep $INTERVAL
  ELAPSED=$((ELAPSED + INTERVAL))
done

echo "Execution timeout after ${MAX_WAIT} seconds"
exit 1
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

**Execution timeout:**
```
Warning: Execution still running after 5 minutes
Solution: Job may be hung, check execution manually, consider increasing timeout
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

If execution times out:
```
⚠️ Execution timeout

**Execution ID:** <execution-id>
**Status:** Still running after 5 minutes
**Elapsed:** 300 seconds

**Execution URL:** $RD_URL/project/<project>/execution/show/<execution-id>

**Actions:**
- Check execution manually at URL above
- Job may be hung or running long operation
- Consider killing execution if stuck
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

- **Always wait** for execution to complete before validation
- **Capture execution ID** immediately from run command output
- **Use UUID** instead of job name for more reliable execution
- **Provide required options** to avoid execution failures
- **Check node availability** before executing node-targeted jobs
- **Set realistic timeout** based on expected job duration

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
