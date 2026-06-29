## Quick Start Guide

Get up and running with Claude Code Rundeck Job Generator in 5 minutes.

### Prerequisites

1. **Claude Code** - Install from [claude.ai/code](https://claude.ai/code)
   - CLI: `npm install -g @anthropic-ai/claude-code`
   - Desktop: Download for Mac/Windows
   - VS Code: Install extension from marketplace

2. **Rundeck** - Self-hosted or SaaS instance
   - Rundeck Community/Enterprise
   - PagerDuty Process Automation (SaaS)

3. **RD CLI** (optional, for testing) - [Installation guide](https://rundeck.github.io/rundeck-cli/)
   ```bash
   # macOS
   brew install rd-cli
   
   # Linux
   curl -L https://github.com/rundeck/rundeck-cli/releases/download/v2.0.8/rd-2.0.8.zip -o rd.zip
   unzip rd.zip
   sudo mv rd /usr/local/bin/
   ```

---

### Setup Steps

#### 1. Clone the Repository

```bash
# Clone into your project directory
git clone https://github.com/YOUR-USERNAME/claude-code-rundeck-job-generator.git
cd claude-code-rundeck-job-generator
```

#### 2. Configure Rundeck Connection

```bash
# Copy configuration template
cp config.example.sh config.sh

# Edit with your details
nano config.sh
```

**Required settings:**
```bash
export RD_URL="https://your-rundeck-instance.com"
export RD_TOKEN="your-api-token-here"
export RD_PROJECT="ai-automated-tests"  # Create this project in Rundeck
```

**Get API Token:**
- Rundeck UI → User Profile → User API Tokens → Generate Token

#### 3. Source Configuration

```bash
# Load into current shell
source config.sh

# Or add to your shell profile for persistence
echo "source ~/path/to/config.sh" >> ~/.bashrc  # or ~/.zshrc
```

#### 4. Verify Installation

```bash
# Start Claude Code
claude

# Check that skills are loaded
> /help

# You should see:
# - rundeck-job-generator
# - rd-cli-upload
# - rd-cli-execute
# - rd-cli-validate
```

---

### Your First Job

#### Basic Generation (No Testing)

```bash
claude

> Generate a job that checks disk usage on /data and alerts if over 80%
```

Claude will:
1. Parse your request
2. Apply safety rules (pre-check → measure → evaluate → report)
3. Generate valid YAML with proper plugin configs
4. Save to `artifacts/genai-jobs/<job-name>.yaml`

**View the generated file:**
```bash
> Show me the generated YAML
```

**Upload manually:**
```bash
# From terminal
rd jobs load -p ai-automated-tests -f artifacts/genai-jobs/<job-name>.yaml --format yaml
```

---

#### Autonomous Testing (Recommended)

If you've set up RD CLI and configured `config.sh`:

```bash
claude

> Generate a job that checks disk usage on /data and alerts if over 80%. Test it on my cluster.
```

Claude will:
1. Generate the job YAML
2. Upload to your test project
3. Execute the job
4. Validate output matches expectations
5. Report results with execution URL

**Example output:**
```
✅ Job generated: check-disk-data-usage
✅ Uploaded to ai-automated-tests project
✅ Execution completed: 12345
✅ Status: SUCCESS
✅ Output matches expectations: "usage=45%"

View execution: https://your-rundeck-instance.com/project/ai-automated-tests/execution/show/12345
```

---

### Common Prompts to Try

#### Monitoring
```
"Generate a job that monitors API health at https://api.example.com/health and captures response time"

"Create a job to check SSL certificate expiration for example.com and alert if < 30 days"

"Build a job that validates database connectivity and captures connection latency"
```

#### Remediation
```
"Generate a job that restarts Apache service with pre-checks and post-validation"

"Create a job to clean up temp files in /tmp older than 7 days with dry-run option"

"Build a job that kills hung processes matching a pattern and logs the action"
```

#### Deployment
```
"Generate a job to deploy Docker container with health check and rollback on failure"

"Create a job that updates nginx config, validates syntax, and reloads service"

"Build a job to run database migration with backup and rollback capability"
```

---

### Tips for Better Results

**✅ Be Specific:**
```
Good: "Generate a job that monitors the /health endpoint of my API at https://api.example.com, 
       captures response time, and alerts to PagerDuty if response > 2 seconds"

Bad:  "Generate a monitoring job"
```

**✅ Mention Safety Requirements:**
```
"...with pre-checks and validation"
"...with dry-run mode"
"...with rollback on failure"
```

**✅ Specify Target Platform:**
```
"...on Linux using bash"
"...on Windows using PowerShell"
"...in Kubernetes cluster"
```

**✅ Include Error Handling:**
```
"...with error handler that logs failure context"
"...alert on failure, resolve on success"
```

---

### Troubleshooting

**Issue:** Skills not showing in `/help`

**Fix:**
- Verify you're running Claude Code from the cloned directory
- Check that `.claude/skills/` directory exists and contains skill files

---

**Issue:** RD CLI authentication fails

**Fix:**
```bash
# Verify environment variables are set
echo $RD_URL
echo $RD_TOKEN

# Test connection manually
rd projects list

# If fails, regenerate API token in Rundeck UI
```

---

**Issue:** Generated job has variable syntax errors

**Fix:**
- The skill follows strict rules: `@option.name@` in scripts, `${option.name}` elsewhere
- If you manually edited YAML, check you followed this convention
- Ask Claude to regenerate with corrections

---

### Next Steps

1. **Generate 5-10 test jobs** to understand the patterns
2. **Customize the skill** with your organization's requirements
3. **Add your patterns** to `references/patterns.md`
4. **Set up autonomous testing** for faster iteration
5. **Share with your team** and collect feedback

---

### Resources

- [Architecture Guide](architecture.md) - How the 3 components work together
- [Examples](examples.md) - 15+ sample prompts with generated YAML
- [Troubleshooting](troubleshooting.md) - Common issues and solutions
- [Main README](../README.md) - Full documentation

---

### Getting Help

- **GitHub Issues:** Report bugs or request features
- **Rundeck Community Slack:** Ask questions, share learnings
- **Documentation:** See `/docs` directory for detailed guides

**Happy automating!** 🎉
