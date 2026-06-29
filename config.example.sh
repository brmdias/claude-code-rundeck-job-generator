#!/bin/bash
# Rundeck Connection Configuration
# Copy this file to config.sh and customize with your details
# Source this file before using Claude Code: source config.sh

# Rundeck instance URL (no trailing slash)
export RD_URL="https://your-rundeck-instance.com"

# Rundeck API token
# Generate from: Rundeck UI → User Profile → User API Tokens
export RD_TOKEN="your-api-token-here"

# Default project for testing AI-generated jobs
# Recommended: create a dedicated project for testing (e.g., ai-automated-tests)
export RD_PROJECT="ai-automated-tests"

# Test runner node name (optional)
# Used for node-targeted job testing
export RD_TEST_NODE="your-runner-node-name"

# Verify configuration
echo "Rundeck Configuration:"
echo "  URL: $RD_URL"
echo "  Project: $RD_PROJECT"
echo "  Test Node: $RD_TEST_NODE"
echo ""
echo "Testing connection..."
if rd projects list > /dev/null 2>&1; then
    echo "✅ Connected successfully to Rundeck"
else
    echo "❌ Connection failed - check RD_URL and RD_TOKEN"
    echo "   Make sure RD CLI is installed: https://rundeck.github.io/rundeck-cli/"
fi
