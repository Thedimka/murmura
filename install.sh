#!/bin/bash

set -euo pipefail

readonly SCRIPT_URL="https://raw.githubusercontent.com/Thedimka/murmura/master/murmura"
readonly CHECKSUM_URL="https://raw.githubusercontent.com/Thedimka/murmura/master/murmura.sha256"
readonly INSTALL_DIR="/usr/local/bin"
readonly SCRIPT_NAME="murmura"

# Fix SC2155: Separate declaration and assignment
TEMP_DIR=$(mktemp -d) || {
    echo "Error: Failed to create temporary directory" >&2
    exit 1
}
readonly TEMP_DIR

cleanup() {
    rm -rf "$TEMP_DIR"
}
trap cleanup EXIT

check_requirements() {
    if ! command -v curl &>/dev/null && ! command -v wget &>/dev/null; then
        echo "Error: Either curl or wget is required for installation" >&2
        exit 1
    fi
    
    if [[ $EUID -ne 0 ]]; then
        echo "Error: This script must be run as root (use sudo)" >&2
        exit 1
    fi
}

download_script() {
    local temp_script="$TEMP_DIR/$SCRIPT_NAME"

    echo "Downloading murmura script..." >&2

    # Enhanced security: TLS 1.2+, timeouts, limited redirects, HTTPS-only
    if command -v curl &>/dev/null; then
        if ! curl -sSL \
            --max-redirs 3 \
            --max-time 30 \
            --proto '=https' \
            --tlsv1.2 \
            "$SCRIPT_URL" -o "$temp_script"; then
            echo "Error: Failed to download script with curl" >&2
            exit 1
        fi
    elif command -v wget &>/dev/null; then
        if ! wget -q \
            --max-redirect=3 \
            --timeout=30 \
            --https-only \
            --secure-protocol=TLSv1_2 \
            "$SCRIPT_URL" -O "$temp_script"; then
            echo "Error: Failed to download script with wget" >&2
            exit 1
        fi
    fi

    # Validate download
    if [[ ! -f "$temp_script" ]] || [[ ! -s "$temp_script" ]]; then
        echo "Error: Downloaded script is empty or missing" >&2
        exit 1
    fi

    # Validate bash shebang
    if ! head -1 "$temp_script" | grep -q "^#!/bin/bash"; then
        echo "Error: Downloaded file does not appear to be a bash script" >&2
        exit 1
    fi

    # Validate script structure (must have 'set -euo pipefail' for safety)
    if ! grep -q "^set -euo pipefail" "$temp_script"; then
        echo "Warning: Script missing safety settings (set -euo pipefail)" >&2
        read -p "Continue anyway? (y/N) " -n 1 -r >&2
        echo >&2
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi

    # Check for dangerous patterns
    local dangerous_patterns=(
        'curl.*|.*bash'
        'wget.*|.*bash'
        '\$\(curl'
        '\$\(wget'
        'rm\s+-rf\s+/'
        'dd\s+if='
    )

    for pattern in "${dangerous_patterns[@]}"; do
        if grep -qE "$pattern" "$temp_script" 2>/dev/null; then
            echo "Error: Script contains potentially dangerous pattern: $pattern" >&2
            exit 1
        fi
    done

    echo "$temp_script"
}

verify_checksum() {
    local file="$1"
    local temp_checksum="$TEMP_DIR/murmura.sha256"

    # Try to download checksum file (optional - won't fail if unavailable)
    echo "Attempting to verify checksum..." >&2

    local checksum_downloaded=false
    if command -v curl &>/dev/null; then
        if curl -sSL --max-time 10 --proto '=https' --tlsv1.2 \
            "$CHECKSUM_URL" -o "$temp_checksum" 2>/dev/null; then
            checksum_downloaded=true
        fi
    elif command -v wget &>/dev/null; then
        if wget -q --timeout=10 --https-only \
            "$CHECKSUM_URL" -O "$temp_checksum" 2>/dev/null; then
            checksum_downloaded=true
        fi
    fi

    if [[ "$checksum_downloaded" == true ]] && [[ -f "$temp_checksum" ]]; then
        if command -v sha256sum &>/dev/null; then
            local expected
            expected=$(cat "$temp_checksum" | awk '{print $1}')
            local actual
            actual=$(sha256sum "$file" | awk '{print $1}')

            if [[ "$actual" != "$expected" ]]; then
                echo "Error: Checksum verification failed!" >&2
                echo "  Expected: $expected" >&2
                echo "  Got:      $actual" >&2
                echo "This could indicate a corrupted download or security issue." >&2
                exit 1
            fi
            echo "✓ Checksum verified successfully" >&2
        else
            echo "Warning: sha256sum not available, skipping checksum verification" >&2
        fi
    else
        echo "Note: Checksum file not available, skipping verification" >&2
        echo "      (This is normal for the current version)" >&2
    fi
}

install_script() {
    local temp_script="$1"
    local install_path="$INSTALL_DIR/$SCRIPT_NAME"
    local backup_path
    local action="Installing"

    backup_path="${install_path}.backup.$(date +%s)"

    if [[ -f "$install_path" ]]; then
        action="Updating"
        # Backup existing installation for rollback capability
        echo "Backing up existing installation..." >&2
        cp "$install_path" "$backup_path" 2>/dev/null || true
        if [[ -f "$backup_path" ]]; then
            echo "✓ Backup saved to: $backup_path" >&2
            echo "  (To rollback: sudo cp $backup_path $install_path)" >&2
        fi
    fi

    echo "${action} murmura to $install_path..." >&2

    if [[ ! -d "$INSTALL_DIR" ]]; then
        mkdir -p "$INSTALL_DIR"
    fi

    cp "$temp_script" "$install_path"
    chmod +x "$install_path"

    # Log installation event
    local log_file="/var/log/murmura-install.log"
    if [[ -w /var/log ]] || [[ -w "$(dirname "$log_file")" ]]; then
        local timestamp
        timestamp=$(date '+%Y-%m-%d %H:%M:%S')
        echo "[$timestamp] Murmura ${action,,} by $(whoami) from $SCRIPT_URL" >> "$log_file" 2>/dev/null || true
    fi

    echo "$install_path"
}

verify_installation() {
    local install_path="$1"

    echo "Verifying installation..." >&2

    # Check file exists
    if [[ ! -f "$install_path" ]]; then
        echo "Error: Script not found at $install_path" >&2
        exit 1
    fi

    # Check executable bit
    if [[ ! -x "$install_path" ]]; then
        echo "Error: Script is not executable at $install_path" >&2
        exit 1
    fi

    # Verify it's a bash script (without executing it)
    if ! head -1 "$install_path" | grep -q "^#!/bin/bash"; then
        echo "Error: Installed file is not a bash script" >&2
        exit 1
    fi

    # Verify file integrity only - don't execute during verification
    # This prevents malicious code from running during "verification"
    local file_size
    file_size=$(stat -c%s "$install_path" 2>/dev/null || stat -f%z "$install_path" 2>/dev/null || echo "0")

    if [[ "$file_size" -lt 100 ]]; then
        echo "Error: Installed file is too small (possible corruption)" >&2
        exit 1
    fi

    echo "✓ Installation verified successfully!" >&2
    echo "  Run 'murmura' to test functionality" >&2
}

main() {
    echo "Murmura System Info Tool - Installation Script"
    echo "=============================================="
    echo

    check_requirements

    local temp_script
    temp_script=$(download_script)

    # Verify checksum if available
    verify_checksum "$temp_script"

    local install_path
    install_path=$(install_script "$temp_script")

    verify_installation "$install_path"

    echo
    echo "✓ Installation/Update completed successfully!"
    echo "You can now run: murmura"
    echo
    echo "If the command is not found, you may need to:"
    echo "1. Restart your terminal, or"
    echo "2. Run: source ~/.bashrc (or ~/.zshrc)"
    echo "3. Or add $INSTALL_DIR to your PATH"
}

main "$@"