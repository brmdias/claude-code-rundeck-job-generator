#!/bin/bash
# Claude Code Rundeck Job Generator - Setup Script
# This script helps verify your installation is correct

set -e

echo "═══════════════════════════════════════════════════════════════"
echo "  Claude Code Rundeck Job Generator - Setup Verification"
echo "═══════════════════════════════════════════════════════════════"
echo ""

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track failures
FAILURES=0

# Check function
check() {
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓${NC} $1"
    else
        echo -e "${RED}✗${NC} $1"
        FAILURES=$((FAILURES + 1))
    fi
}

# 1. Check directory structure
echo "1. Checking directory structure..."
[ -d ".claude/skills/rundeck-job-generator" ]
check "Skill directory exists"

[ -f ".claude/skills/rundeck-job-generator/SKILL.md" ]
check "Skill definition exists"

[ -d ".claude/skills/rundeck-job-generator/references" ]
check "References directory exists"

[ -f ".claude/skills/rd-cli-upload/SKILL.md" ]
check "Upload skill exists"

[ -f ".claude/skills/rd-cli-execute/SKILL.md" ]
check "Execute skill exists"

[ -f ".claude/skills/rd-cli-validate/SKILL.md" ]
check "Validate skill exists"

[ -f ".claude/agents/rundeck-job-tester.md" ]
check "Testing agent exists"

echo ""

# 2. Check configuration
echo "2. Checking configuration..."
[ -f "config.sh" ]
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓${NC} config.sh exists"

    source config.sh 2>/dev/null

    [ -n "$RD_URL" ]
    check "RD_URL is set"

    [ -n "$RD_TOKEN" ]
    check "RD_TOKEN is set"

    [ -n "$RD_PROJECT" ]
    check "RD_PROJECT is set"

    if [ -n "$RD_URL" ]; then
        echo "   URL: $RD_URL"
    fi
    if [ -n "$RD_PROJECT" ]; then
        echo "   Project: $RD_PROJECT"
    fi
else
    echo -e "${RED}✗${NC} config.sh not found"
    echo -e "${YELLOW}  → Run: cp config.example.sh config.sh${NC}"
    echo -e "${YELLOW}  → Edit config.sh with your Rundeck details${NC}"
    FAILURES=$((FAILURES + 1))
fi

echo ""

# 3. Check RD CLI
echo "3. Checking RD CLI..."
if command -v rd &> /dev/null; then
    echo -e "${GREEN}✓${NC} RD CLI is installed"
    RD_VERSION=$(rd version 2>/dev/null | head -1)
    echo "   Version: $RD_VERSION"

    # Test connection if config exists
    if [ -f "config.sh" ]; then
        source config.sh 2>/dev/null
        if [ -n "$RD_URL" ] && [ -n "$RD_TOKEN" ]; then
            if rd projects list > /dev/null 2>&1; then
                echo -e "${GREEN}✓${NC} Successfully connected to Rundeck"

                # Check if test project exists
                if rd projects list 2>/dev/null | grep -q "$RD_PROJECT"; then
                    echo -e "${GREEN}✓${NC} Test project '$RD_PROJECT' exists"
                else
                    echo -e "${YELLOW}⚠${NC} Test project '$RD_PROJECT' not found"
                    echo -e "${YELLOW}  → Create it in Rundeck UI before testing${NC}"
                fi
            else
                echo -e "${RED}✗${NC} Failed to connect to Rundeck"
                echo -e "${YELLOW}  → Check RD_URL and RD_TOKEN in config.sh${NC}"
                FAILURES=$((FAILURES + 1))
            fi
        fi
    fi
else
    echo -e "${RED}✗${NC} RD CLI not found"
    echo -e "${YELLOW}  → Install: https://rundeck.github.io/rundeck-cli/${NC}"
    echo -e "${YELLOW}  → macOS: brew install rd-cli${NC}"
    FAILURES=$((FAILURES + 1))
fi

echo ""

# 4. Check Claude Code
echo "4. Checking Claude Code..."
if command -v claude &> /dev/null; then
    echo -e "${GREEN}✓${NC} Claude Code CLI is installed"
else
    echo -e "${YELLOW}⚠${NC} Claude Code CLI not found"
    echo -e "${YELLOW}  → Install: https://claude.ai/code${NC}"
    echo -e "${YELLOW}  → Or use Desktop/VS Code extension${NC}"
fi

echo ""

# 5. Create artifacts directory
echo "5. Setting up artifacts directory..."
mkdir -p artifacts/genai-jobs
if [ -d "artifacts/genai-jobs" ]; then
    echo -e "${GREEN}✓${NC} Artifacts directory ready"
    touch artifacts/genai-jobs/.gitkeep
else
    echo -e "${RED}✗${NC} Failed to create artifacts directory"
    FAILURES=$((FAILURES + 1))
fi

echo ""

# Summary
echo "═══════════════════════════════════════════════════════════════"
if [ $FAILURES -eq 0 ]; then
    echo -e "${GREEN}✓ Setup complete! All checks passed.${NC}"
    echo ""
    echo "Next steps:"
    echo "  1. Start Claude Code: claude"
    echo "  2. Test: /help (should show rundeck skills)"
    echo "  3. Generate your first job!"
    echo ""
    echo "Example prompt:"
    echo '  "Generate a job that checks disk usage on /data and alerts if over 80%"'
else
    echo -e "${RED}✗ Setup incomplete. $FAILURES check(s) failed.${NC}"
    echo ""
    echo "Please fix the issues above and run this script again."
fi
echo "═══════════════════════════════════════════════════════════════"
echo ""

exit $FAILURES
