---
name: rd-cli-validate
description: Validate Rundeck job execution output against expected patterns. Use when you need to verify that a job execution produced the expected results.
---

# RD CLI Validate Skill

Validate Rundeck job execution output against expected patterns and success criteria.

## Your Role

You fetch execution logs, analyze output, and determine if the job execution met expectations.

## Prerequisites

- RD CLI installed and configured
- Valid execution ID
- Expected output pattern or success criteria

## Workflow

### 1. Configure Connection

Verify RD CLI environment variables are set:

```bash
# Verify connection
rd projects list
```

### 2. Get Execution Status

First, verify execution completed:

```bash
rd executions info <execution-id>
```

**Capture:**
- Status (succeeded, failed, aborted)
- Job name
- Duration
- Node count

### 3. Fetch Execution Logs

Get full execution output:

```bash
rd executions follow <execution-id>
```

**Output format:**
```
[timestamp] [node] [step] log message
[timestamp] [node] [step] log message
...
```

**Save to file for analysis:**
```bash
rd executions follow <execution-id> > /tmp/execution-<execution-id>.log
```

### 4. Extract Captured Data

If job uses log filters to capture data:

```bash
rd executions info <execution-id> --outformat json | jq '.job.outputContext.data'
```

**Expected output:**
```json
{
  "key1": "value1",
  "key2": "value2"
}
```

### 5. Pattern Matching

Search logs for expected patterns:

**Exact string match:**
```bash
grep -q "Expected output text" /tmp/execution-<execution-id>.log
```

**Regex pattern:**
```bash
grep -E "pattern.*regex" /tmp/execution-<execution-id>.log
```

**Multiple patterns (all must match):**
```bash
grep -q "pattern1" /tmp/execution-<execution-id>.log && \
grep -q "pattern2" /tmp/execution-<execution-id>.log
```

**Count occurrences:**
```bash
grep -c "pattern" /tmp/execution-<execution-id>.log
```

### 6. Validate Success Criteria

Check all success criteria:

**Status check:**
```bash
if [ "$STATUS" = "succeeded" ]; then
  echo "✓ Execution status: SUCCESS"
else
  echo "✗ Execution status: $STATUS (expected: succeeded)"
fi
```

**Output pattern check:**
```bash
if grep -q "$EXPECTED_PATTERN" /tmp/execution-<execution-id>.log; then
  echo "✓ Output contains expected pattern"
else
  echo "✗ Expected pattern not found in output"
fi
```

**Data capture check:**
```bash
CAPTURED_VALUE=$(rd executions info <execution-id> --outformat json | jq -r '.job.outputContext.data.keyname')
if [ "$CAPTURED_VALUE" = "$EXPECTED_VALUE" ]; then
  echo "✓ Captured data matches expectation"
else
  echo "✗ Captured: $CAPTURED_VALUE, Expected: $EXPECTED_VALUE"
fi
```

**Step count check:**
```bash
STEP_COUNT=$(grep -c "^\[.*\]\[.*\]\[STEP-" /tmp/execution-<execution-id>.log)
if [ "$STEP_COUNT" -ge "$EXPECTED_STEPS" ]; then
  echo "✓ All expected steps executed"
else
  echo "✗ Only $STEP_COUNT of $EXPECTED_STEPS steps completed"
fi
```

## Arguments

When invoked via skill, expect:
```
/rd-cli-validate <execution-id> "<expected-pattern>" [project] [additional-criteria]
```

**Parameters:**
- `execution-id` - Rundeck execution ID (required)
- `expected-pattern` - String or regex pattern to find in output (required)
- `project` - Target project (optional, defaults to $RD_PROJECT)
- `additional-criteria` - Optional additional validation rules

**Examples:**
```
/rd-cli-validate 12345 "disk usage: [0-9]+%"
/rd-cli-validate 12345 "success=true" my-test-project status=succeeded
/rd-cli-validate 12345 "Application started" my-test-project data.port=8080
```

## Validation Types

### 1. Status Validation

Verify execution status:
```
Expected: succeeded
Actual: <status>
Result: ✓ PASS / ✗ FAIL
```

### 2. Pattern Validation

Search for specific text or regex in output:
```
Pattern: "disk usage: [0-9]+%"
Matches: 3 occurrences found
Result: ✓ PASS
```

### 3. Data Capture Validation

Verify log filter captured expected keys:
```
Expected Data:
  - status=success
  - count=5
Captured Data:
  - status=success ✓
  - count=5 ✓
Result: ✓ PASS
```

### 4. Error Handler Validation

Confirm error handler triggered if expected:
```
Expected: Error handler on step 2
Found: "error=disk-check-failed" in output
Result: ✓ PASS
```

### 5. Multi-Step Validation

Verify all steps executed:
```
Expected Steps: 4
Executed Steps:
  1. Pre-check ✓
  2. Execute ✓
  3. Verify ✓
  4. Cleanup ✓
Result: ✓ PASS
```

## Error Handling

**Execution not found:**
```
Error: Execution '<execution-id>' not found
Solution: Verify execution ID, check project access
```

**Logs unavailable:**
```
Error: Failed to fetch execution logs
Solution: Check API permissions, verify execution completed
```

**Pattern not found:**
```
Warning: Expected pattern not found in output
Pattern: "<expected-pattern>"
Output excerpt: <first-100-chars>
Solution: Review full logs, adjust pattern, check if job logic is correct
```

**Unexpected failure:**
```
Warning: Job failed but was expected to succeed
Status: failed
Error: <error-message-from-logs>
Solution: Debug job logic, check node connectivity, verify plugin availability
```

## Output Format

Return comprehensive validation results:

```
## Validation Results: Execution <execution-id>

### Status Check
✅ Status: succeeded

### Pattern Matching
✅ Pattern found: "disk usage: 45%"
   - Occurrences: 1
   - Location: Step 2 output

### Data Capture
✅ Captured data:
   - status = "success"
   - usage = "45"
   - threshold = "80"

### Step Execution
✅ All steps completed:
   1. Check prerequisites ✓
   2. Measure disk usage ✓
   3. Evaluate threshold ✓
   4. Report results ✓

### Overall Result
✅ VALIDATION PASSED

**Execution URL:** $RD_URL/project/<project>/execution/show/<execution-id>
```

If validation fails:
```
## Validation Results: Execution <execution-id>

### Status Check
❌ Status: failed (expected: succeeded)

### Pattern Matching
❌ Pattern NOT found: "disk usage: [0-9]+%"
   - Output excerpt: "Error: df command not found..."

### Step Execution
⚠️ Partial execution:
   1. Check prerequisites ✓
   2. Measure disk usage ✗ (failed here)
   3. Evaluate threshold ⊘ (not reached)
   4. Report results ⊘ (not reached)

### Overall Result
❌ VALIDATION FAILED

**Root Cause:** df command not available on target node

**Recommendations:**
- Install sysstat package on target node
- Add pre-check step to verify df availability
- Use alternative disk check method (du command)

**Execution URL:** $RD_URL/project/<project>/execution/show/<execution-id>
```

## Advanced Validation

### Time-based Validation

Check execution duration:
```bash
DURATION=$(rd executions info <execution-id> | grep "Duration:" | awk '{print $2}')
if [ "$DURATION" -lt 60 ]; then
  echo "✓ Execution completed within expected time (< 60s)"
fi
```

### Node-specific Validation

Verify execution on all target nodes:
```bash
EXPECTED_NODES=3
ACTUAL_NODES=$(rd executions follow <execution-id> | grep -o "^\[.*\]\[node-" | sort -u | wc -l)
if [ "$ACTUAL_NODES" -eq "$EXPECTED_NODES" ]; then
  echo "✓ Executed on all $EXPECTED_NODES nodes"
fi
```

### Error Rate Validation

Check error handler invocation rate:
```bash
ERROR_COUNT=$(grep -c "error=" /tmp/execution-<execution-id>.log)
if [ "$ERROR_COUNT" -eq 0 ]; then
  echo "✓ No errors encountered"
else
  echo "⚠️ $ERROR_COUNT errors handled"
fi
```

## Best Practices

- **Always check status first** before pattern matching
- **Provide specific patterns** rather than generic checks
- **Examine full logs** if validation fails (don't rely on excerpts)
- **Consider partial success** (some steps passed, others failed)
- **Capture context** around matched patterns for debugging
- **Test patterns** against example output before implementing validation

## Reference

**RD CLI Documentation:**
- Execution info: `rd executions info --help`
- Execution logs: `rd executions follow --help`
- Output formats: `--outformat json|yaml|csv`

**Useful commands:**
```bash
# Get execution info as JSON
rd executions info <execution-id> --outformat json

# Get execution state data
rd executions info <execution-id> --outformat json | jq '.job.outputContext'

# Filter logs by step
rd executions follow <execution-id> | grep "\[STEP-"

# Get only error output
rd executions follow <execution-id> | grep -i "error\|fail\|exception"

# Count successful steps
rd executions follow <execution-id> | grep -c "SUCCESS"
```

## JSON Output Context Structure

When using `--outformat json`, execution context includes:

```json
{
  "job": {
    "outputContext": {
      "data": {
        "key1": "value1",
        "step1.key2": "value2"
      },
      "shared": {
        "globalKey": "globalValue"
      }
    }
  }
}
```

Access captured data:
```bash
# Get specific key
jq -r '.job.outputContext.data["keyname"]'

# Get all captured data
jq '.job.outputContext.data'

# Get step-specific data
jq '.job.outputContext.data | to_entries | map(select(.key | startswith("step1.")))'
```
