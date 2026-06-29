# Troubleshooting

Common issues and how to fix them.

## Table of Contents

- [Setup Issues](#setup-issues)
- [Generation Issues](#generation-issues)
- [Upload Issues](#upload-issues)
- [Execution Issues](#execution-issues)
- [Validation Issues](#validation-issues)

---

## Setup Issues

### Skills Not Showing in `/help`

**Symptom:** When you run `/help` in Claude Code, the rundeck skills don't appear.

**Cause:** Claude Code isn't running from the correct directory, or `.claude/skills/` doesn't exist.

**Fix:**
```bash
# 1. Verify you're in the right directory
pwd
# Should show: /path/to/claude-code-rundeck-job-generator

# 2. Check skills directory exists
ls -la .claude/skills/
# Should show: rundeck-job-generator, rd-cli-upload, rd-cli-execute, rd-cli-validate

# 3. Restart Claude Code from this directory
claude
```

---

### RD CLI Not Found

**Symptom:** `rd: command not found` when running RD CLI skills.

**Cause:** RD CLI not installed or not in PATH.

**Fix:**
```bash
# macOS
brew tap rundeck/rundeck-cli
brew install rundeck-cli

# Linux - download and install
curl -L https://github.com/rundeck/rundeck-cli/releases/download/v2.0.8/rd-2.0.8.zip -o rd.zip
unzip rd.zip
sudo mv rd /usr/local/bin/
chmod +x /usr/local/bin/rd

# Verify installation
rd version
```

---

### Environment Variables Not Set

**Symptom:** `401 Unauthorized` or `Connection refused` errors from RD CLI.

**Cause:** $RD_URL and $RD_TOKEN not configured.

**Fix:**
```bash
# 1. Check if variables are set
echo $RD_URL
echo $RD_TOKEN

# 2. If empty, source config file
source config.sh

# 3. Verify connection
rd projects list

# 4. If still fails, regenerate API token
# Rundeck UI → User Profile → User API Tokens → Generate New Token
# Update config.sh with new token
```

---

## Generation Issues

### Variable Syntax Errors in Generated YAML

**Symptom:** Generated job fails with "variable not found" or shows literal text like `@option.name@`.

**Cause:** Variable syntax rule violated (most common error).

**Rule:**
- **Inside `script` blocks:** Use `@option.name@`, `@data.key@`
- **Everywhere else:** Use `${option.name}`, `${data.key}`

**Fix:**
If you manually edited YAML, check every variable reference.

**Example - Wrong:**
```yaml
- description: Check disk
  exec: df -h | grep @option.mount_point@  # ❌ WRONG
```

**Example - Correct:**
```yaml
- description: Check disk
  exec: df -h | grep ${option.mount_point}  # ✅ CORRECT for exec

- description: Check disk
  script: |-
    MOUNT="@option.mount_point@"  # ✅ CORRECT for script
    df -h | grep "$MOUNT"
  scriptInterpreter: bash
```

**Prevention:** Let the skill generate the YAML. Don't manually edit unless necessary.

---

### Generated Job Too Generic

**Symptom:** Generated job doesn't match your specific requirements.

**Cause:** Prompt was too vague.

**Fix:** Provide more specific prompts.

**Bad Prompt:**
```
Generate a monitoring job
```

**Good Prompt:**
```
Generate a job that monitors the /health endpoint at https://api.example.com,
captures response time and status code, and alerts to PagerDuty if:
- Response time > 2 seconds
- Status code is not 200
Include the response time in the PagerDuty alert summary.
```

**Key elements of good prompts:**
- Specific URLs/endpoints
- Expected outputs
- Threshold values
- Error conditions
- Integration systems (PagerDuty, Slack, etc.)

---

### Missing Pre-checks or Verification Steps

**Symptom:** Generated job performs action without validation.

**Cause:** Didn't mention safety requirements in prompt.

**Fix:** Explicitly request safety steps.

**Improved Prompt:**
```
Generate a job that restarts Apache service WITH:
- Pre-check: validate config syntax (apachectl configtest)
- Pre-check: check if Apache is running
- Action: restart service
- Post-verification: confirm service is running
- Post-verification: confirm service is accepting connections on port 80
Include error handlers on each step.
```

---

## Upload Issues

### YAML Syntax Error: "mapping values are not allowed"

**Symptom:** Upload fails with error like:
```
Error: Jobs Document was invalid: mapping values are not allowed here
 in 'reader', line 80, column 26:
            exec: echo "ERROR: Failed..."
```

**Cause:** Error handlers using `exec:` instead of `script: |-` syntax.

**Fix:** Find the error handler and change to proper multi-line syntax.

**Wrong:**
```yaml
errorhandler:
  exec: echo "ERROR: Failed to check disk" && exit 1  # ❌ WRONG
```

**Correct:**
```yaml
errorhandler:
  script: |-
    echo "ERROR: Failed to check disk"
    exit 1
  scriptInterpreter: bash
  interpreterArgsQuoted: false
  keepgoingOnSuccess: true
```

**Prevention:** The skill should generate correct syntax. This usually only happens if you manually edited the YAML.

---

### Plugin Not Found Error

**Symptom:** Upload fails with:
```
Error: Plugin 'xyz' not found or not available
```

**Cause:** Plugin referenced in YAML is not installed on your Rundeck cluster.

**Fix - Option 1:** Install the plugin on your Rundeck cluster
1. Rundeck UI → System Menu → Plugins
2. Search for the plugin
3. Install if available

**Fix - Option 2:** Use alternative approach
```
> The SQL Runner plugin is not available on my cluster. 
  Generate the job using a script step with psql command instead.
```

**Prevention:** Update `plugin-library.md` to remove plugins not available in your environment.

---

### Duplicate Job UUID Error

**Symptom:** Upload fails with:
```
Error: Job with UUID 'abc-123-def-456' already exists
```

**Cause:** Job with same UUID already uploaded.

**Fix - Option 1:** Delete existing job
```bash
rd jobs purge -p <project> -j <job-uuid>
```

**Fix - Option 2:** Update mode (overwrites existing job)
```bash
rd jobs load -p <project> -f job.yaml --format yaml --duplicate update
```

**Fix - Option 3:** Generate new UUID
```
> Generate the same job with a new UUID
```

---

### Authentication Failed (401)

**Symptom:**
```
Error: 401 Unauthorized
```

**Cause:** API token invalid, expired, or not set.

**Fix:**
```bash
# 1. Check token is set
echo $RD_TOKEN

# 2. Test connection
rd projects list

# 3. If fails, regenerate token
# Rundeck UI → User Profile → User API Tokens → Generate New Token

# 4. Update config.sh
export RD_TOKEN="new-token-here"

# 5. Source config
source config.sh

# 6. Verify
rd projects list
```

---

## Execution Issues

### Node Filter No Match

**Symptom:** Execution fails immediately with:
```
Error: No nodes matched the filter
```

**Cause:** Node filter in job doesn't match any available nodes.

**Fix - Check available nodes:**
```bash
# List all nodes in project
rd nodes list -p <project>
```

**Fix - Update node filter:**
If job targets specific tags/names that don't exist:
```
> Update the job to use node filter: tags:linux
```

Or for local execution (Rundeck server):
```
> Update the job for local execution on Rundeck server (no node filter)
```

---

### Execution Timeout

**Symptom:** Job execution still running after 5 minutes, validate skill reports timeout.

**Cause:** Job contains long-running operation or is hung.

**Fix - Check execution manually:**
1. Open execution URL provided in timeout message
2. Check logs for last completed step
3. Identify if job is hung or legitimately long-running

**Fix - Increase timeout:**
If job legitimately takes > 5 minutes, you'll need to check status manually:
```bash
# Check execution status
rd executions query -p <project> -i <execution-id>

# Follow logs in real-time
rd executions follow <execution-id>
```

---

### Missing Required Options

**Symptom:** Execution fails immediately with:
```
Error: Required option 'xyz' not provided
```

**Cause:** Job has required options but none were provided during execution.

**Fix - Provide options:**
```bash
rd run -p <project> -j <uuid> -- -option1 value1 -option2 value2
```

Or in Claude Code:
```
> Execute the job with these options: environment=dev, action=restart
```

---

### Permission Denied

**Symptom:** Execution fails with permission errors in logs.

**Cause:** Runner doesn't have permissions for the operation, or trying to access Key Storage without permission.

**Fix - Runner permissions:**
Check if runner user has permissions for the operation (e.g., restart service, write to directory).

**Fix - Key Storage:**
Ensure the job's ACL permissions allow reading from Key Storage path:
- Rundeck UI → System → Access Control
- Grant read permission to Key Storage path

---

## Validation Issues

### Pattern Not Found in Output

**Symptom:** Validation fails with:
```
❌ Pattern NOT found: "expected-pattern"
```

**Cause:** Job output doesn't contain expected text, or pattern is wrong.

**Fix - Check actual output:**
1. Open execution URL from validation report
2. Review execution logs
3. Compare expected vs actual output

**Common causes:**
- Expected pattern has typo
- Job logic doesn't produce expected output
- Pattern is too specific (looking for exact text when should use regex)

**Example - Too specific:**
```
Expected: "usage=75%"  # ❌ Only matches exact 75%
Actual:   "usage=68%"  # Doesn't match

Better:   "usage=[0-9]+%"  # ✅ Matches any percentage
```

---

### Execution Succeeded But Validation Failed

**Symptom:** Execution status is SUCCESS but validation reports failure.

**Cause:** Job completed without errors but didn't produce expected output.

**Fix - Review job logic:**
The job may be missing steps or not capturing data correctly.

**Example Issue:**
```yaml
# Missing log filter - data not captured
- description: Check disk
  exec: df -h | awk '{print "usage=" $5}'
  # ❌ No LogFilter, data not captured
```

**Fix:**
```yaml
- description: Check disk
  exec: df -h | awk '{print "usage=" $5}'
  plugins:
    LogFilter:
    - type: key-value-data
      config:
        regex: ^(usage)=(.+)$
        logData: 'true'
  # ✅ Now captures usage data
```

---

### Step Count Mismatch

**Symptom:** Validation reports fewer steps executed than expected.

**Cause:** Job failed partway through, or has conditional steps that were skipped.

**Fix - Check logs:**
1. Identify which step failed
2. Check error handler output
3. Determine if conditional steps were correctly skipped

**Example - Conditional step correctly skipped:**
```
Expected Steps: 4
Executed Steps: 3

Step 1: Check health ✓
Step 2: Conditional restart ⊘ (skipped - health was OK)
Step 3: Verify health ✓
Step 4: Report ✓

This is correct behavior - restart was only needed if health failed.
```

---

## Getting More Help

### Check Documentation

- [Quickstart Guide](quickstart.md) - Setup verification
- [Architecture](architecture.md) - How it works
- [Examples](examples.md) - Working examples with prompts

### Community Resources

- **Rundeck Community Slack** - `#process-automation` channel
- **GitHub Issues** - Report bugs or request features
- **Rundeck Docs** - [docs.rundeck.com](https://docs.rundeck.com)

### Debugging Checklist

Before asking for help, verify:

- [ ] Environment variables set ($RD_URL, $RD_TOKEN)
- [ ] RD CLI installed and can connect (`rd projects list`)
- [ ] Skills showing in `/help` command
- [ ] Test project exists in Rundeck
- [ ] Prompt was specific (not generic)
- [ ] Job uploaded successfully (if testing)
- [ ] Execution completed (check logs)
- [ ] Expected pattern is correct

Include in bug reports:
- Your prompt (what you asked Claude)
- Generated YAML (or relevant excerpt)
- Error message (exact text)
- Execution logs (if job ran)
- Rundeck version
- Plugins installed

---

## Still Stuck?

If you've tried the troubleshooting steps and still can't resolve the issue:

1. **Search GitHub Issues** - Someone may have hit the same problem
2. **Open New Issue** - Include debugging checklist items
3. **Ask in Rundeck Slack** - Community is helpful and responsive

**Remember:** Most issues are:
- Environment setup (40%)
- Variable syntax errors (30%)
- Vague prompts (20%)
- Plugin not available (10%)

Work through the checklist systematically and you'll find the issue!
