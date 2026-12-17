# Anonymity & Metadata Leak Scanner

A lightweight, dependency-free Bash utility designed to detect accidental identity leaks in code repositories before double-blind peer review submissions (such as ESWC, NeurIPS, ACL, etc.).

## What It Checks

1. **Filenames & Directories:** Scans file and folder names for matching keywords.
2. **File Contents:** Searches text files and outputs exact file paths, line numbers, and matching lines.
3. **Git History & Config:** Checks local `.git` configurations and commit logs for author/committer names and emails.
4. **Embedded File Metadata:** Inspects hidden properties (such as PDF author fields, image EXIF tags, and document metadata).
5. **Smart Exclusions:** Automatically detects the programming languages in your repository (Python, JS/TS, JVM, C/C++, C#, Rust, Swift, R) and skips their respective virtual environments, caches, build artifacts, and IDE folders.

## Prerequisites & Optional Tools

The script runs out of the box on **macOS**, **Linux**, and **Windows** (via **Git Bash** or **WSL**) using standard Unix utilities (`bash`, `find`, `grep`, `git`).

* **Windows Users:** Install [Git for Windows](https://gitforwindows.org) and run the script inside the **Git Bash** terminal (or use Windows Subsystem for Linux). Standard Command Prompt (`cmd`) and PowerShell are not supported natively.

For deep metadata inspection inside PDFs, images, and Office documents, installing **ExifTool** is strongly recommended:

* **Ubuntu / Debian / WSL:**
  ```bash
  sudo apt update && sudo apt install libimage-exiftool-perl
  ```
* **macOS (Homebrew):**
  ```bash
  brew install exiftool
  ```
* **Windows (winget):**
  ```powershell
  winget install OliverBetz.ExifTool
  ```
*(If `exiftool` is not installed, the script automatically falls back to `pdfinfo` or a basic binary string scan.)*

## Usage

1. Make the script executable (macOS/Linux):
   ```bash
   chmod +x scan_anonymity.sh
   ```

2. Run the script from the root of your repository, passing any identifying keywords (names, usernames, institutions, local file paths, grant numbers) as arguments:
   ```bash
   ./scan_anonymity.sh "Jane Doe" "jdoe" "University Name" "/Users/jane" "grant-123"
   ```

> **Note:** Remember to remove `scan_anonymity.sh` (or store it outside your repository directory) before pushing to your anonymous or burner Git repository.

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
