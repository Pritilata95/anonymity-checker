#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Pritilata Saha

# ==============================================================================
# Anonymity & Metadata Leak Scanner
# Usage: ./scan_anonymity.sh word1 word2 "full name" university
# ==============================================================================

if [ $# -eq 0 ]; then
    echo "Usage: $0 <keyword1> [keyword2] ..."
    echo "Example: $0 JohnDoe \"My University\" /Users/john"
    exit 1
fi

# ------------------------------------------------------------------------------
# 1. Dynamic Language & Directory Exclusion Setup
# ------------------------------------------------------------------------------
# Always ignore git and universal editor folders
IGNORE_DIRS=(".git" ".idea" ".vscode" ".cursor" ".vim" ".nvim" ".sublime-workspace" ".atom")

# Helper function to check if a file pattern exists in the repo (depth 4 for speed)
has_files() {
    find . -maxdepth 4 -not -path '*/.git/*' -name "$1" -print -quit 2>/dev/null | grep -q .
}

DETECTED_LANGS=()

# Python
if has_files "*.py" || has_files "*.ipynb" || has_files "requirements.txt" || has_files "pyproject.toml"; then
    DETECTED_LANGS+=("Python")
    IGNORE_DIRS+=(".venv" "venv" "env" "__pycache__" ".pytest_cache" ".mypy_cache" ".ruff_cache" ".ipynb_checkpoints" "*.egg-info" "build" "dist" ".spyproject")
fi

# JavaScript / TypeScript / Web
if has_files "*.js" || has_files "*.ts" || has_files "*.jsx" || has_files "*.tsx" || has_files "package.json"; then
    DETECTED_LANGS+=("JS/TS")
    IGNORE_DIRS+=("node_modules" ".next" ".nuxt" "dist" "build")
fi

# Java / Kotlin / Scala
if has_files "*.java" || has_files "*.kt" || has_files "*.scala" || has_files "pom.xml" || has_files "build.gradle*"; then
    DETECTED_LANGS+=("JVM")
    IGNORE_DIRS+=("target" ".gradle" "build" ".settings" ".metadata")
fi

# C / C++
if has_files "*.c" || has_files "*.cpp" || has_files "*.cc" || has_files "*.h" || has_files "CMakeLists.txt"; then
    DETECTED_LANGS+=("C/C++")
    IGNORE_DIRS+=("build" "out" "cmake-build-*")
fi

# C# / .NET
if has_files "*.cs" || has_files "*.csproj" || has_files "*.sln"; then
    DETECTED_LANGS+=("C#/.NET")
    IGNORE_DIRS+=("bin" "obj" ".vs")
fi

# Rust
if has_files "*.rs" || has_files "Cargo.toml"; then
    DETECTED_LANGS+=("Rust")
    IGNORE_DIRS+=("target")
fi

# Swift / Xcode
if has_files "*.swift" || has_files "Package.swift"; then
    DETECTED_LANGS+=("Swift")
    IGNORE_DIRS+=("DerivedData" ".build" ".xcodeproj" ".xcworkspace")
fi

# R
if has_files "*.R" || has_files "*.Rmd" || has_files "DESCRIPTION"; then
    DETECTED_LANGS+=("R")
    IGNORE_DIRS+=("renv" ".Rcheck" ".Rproj.user")
fi

# Deduplicate the IGNORE_DIRS array (portable across macOS Bash 3.2 and Linux Bash 4+)
DEDUPED_DIRS=()
while IFS= read -r line; do
    [ -n "$line" ] && DEDUPED_DIRS+=("$line")
done < <(printf "%s\n" "${IGNORE_DIRS[@]}" | sort -u)
IGNORE_DIRS=("${DEDUPED_DIRS[@]}")

# Combine all arguments into a case-insensitive regex pattern: (word1|word2|...)
PATTERN=$(IFS='|'; echo "$*")

# Build dynamic exclusion flags for 'find' and 'grep'
FIND_PRUNE=()
GREP_EXCLUDE=()
for dir in "${IGNORE_DIRS[@]}"; do
    FIND_PRUNE+=(-name "$dir" -prune -o)
    GREP_EXCLUDE+=(--exclude-dir="$dir")
done

echo "=================================================="
echo "Scanning for leaks matching: ($PATTERN)"
echo "Detected languages: ${DETECTED_LANGS[*]:-None}"
echo "Ignoring directories: ${IGNORE_DIRS[*]}"
echo "=================================================="

# ------------------------------------------------------------------------------
# 2. Run Anonymity & Metadata Checks
# ------------------------------------------------------------------------------

# Check 1: Filenames and Directory Names
echo -e "\n[1] Checking File and Folder Names..."
FOUND_FILES=$(find . "${FIND_PRUNE[@]}" -print | grep -iE "$PATTERN")
if [ -n "$FOUND_FILES" ]; then
    echo "$FOUND_FILES"
else
    echo "  -> Clean."
fi

# Check 2: File Contents with Line Numbers (ignores binary files and excluded dirs)
echo -e "\n[2] Checking File Contents (Filename : Line Number : Match)..."
FOUND_TEXT=$(grep -rnI "${GREP_EXCLUDE[@]}" -iE "$PATTERN" .)
if [ -n "$FOUND_TEXT" ]; then
    echo "$FOUND_TEXT"
else
    echo "  -> Clean."
fi

# Check 3: Git History & Local Config (if it's a git repo)
echo -e "\n[3] Checking Git Commit Logs & Config..."
if [ -d ".git" ]; then
    GIT_CONFIG=$(git config --list | grep -iE "$PATTERN")
    GIT_LOGS=$(git log --all --format="%H | Author: %an <%ae> | Committer: %cn <%ce> | %s" | grep -iE "$PATTERN")

    if [ -n "$GIT_CONFIG" ] || [ -n "$GIT_LOGS" ]; then
        [ -n "$GIT_CONFIG" ] && echo "  [Git Config Leak]:" && echo "$GIT_CONFIG"
        [ -n "$GIT_LOGS" ] && echo "  [Git Log Leak]:" && echo "$GIT_LOGS"
    else
        echo "  -> Clean."
    fi
else
    echo "  -> Not a git repository (skipped)."
fi

# Check 4: Embedded Metadata (PDFs, Images, Office Docs)
echo -e "\n[4] Checking Hidden File Metadata (PDFs, Images, etc.)..."
if command -v exiftool &> /dev/null; then
    EXIF_IGNORE=()
    for dir in "${IGNORE_DIRS[@]}"; do
        EXIF_IGNORE+=(-i "$dir")
    done

    FOUND_META=$(exiftool -r -q -q "${EXIF_IGNORE[@]}" -p '$Directory/$FileName -> $TagName: $Value' . 2>/dev/null | grep -iE "$PATTERN")
    if [ -n "$FOUND_META" ]; then
        echo "$FOUND_META"
    else
        echo "  -> Clean."
    fi
elif command -v pdfinfo &> /dev/null; then
    FOUND_PDF=0
    while IFS= read -r -d '' pdf; do
        META=$(pdfinfo "$pdf" 2>/dev/null | grep -iE "$PATTERN")
        if [ -n "$META" ]; then
            echo "  $pdf:"
            echo "$META" | sed 's/^/    /'
            FOUND_PDF=1
        fi
    done < <(find . "${FIND_PRUNE[@]}" -type f -iname "*.pdf" -print0)
    [ $FOUND_PDF -eq 0 ] && echo "  -> Clean (checked PDFs only; install 'exiftool' for images/docs)."
else
    echo "  -> 'exiftool' not found. Running basic string scan on binary files..."
    FOUND_BIN=$(grep -rna "${GREP_EXCLUDE[@]}" --include=\*.{pdf,png,jpg,jpeg,docx,xlsx,pptx} -iE "$PATTERN" .)
    if [ -n "$FOUND_BIN" ]; then
        echo "$FOUND_BIN"
    else
        echo "  -> Clean (basic scan)."
    fi
fi

echo -e "\n=================================================="
echo "Scan complete."
