#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

check() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS: $name"
    PASS=$((PASS + 1))
  else
    echo "FAIL: $name"
    FAIL=$((FAIL + 1))
  fi
}

# Fail-closed secret scan helper: asserts target directory exists before negating grep
scan_no_match() {
  local pattern="$1"
  shift
  for dir in "$@"; do
    [ -d "$dir" ] || return 1
  done
  local rc=0
  grep -rnE "$pattern" "$@" >/dev/null 2>&1 || rc=$?
  # grep returns 1 when no matches found (clean), 0 when matched (fail), >=2 on error (fail-closed)
  [ "$rc" -eq 1 ]
}

# 1. Fail-Closed Secret & Credential Hygiene (covers src, assets/js, and terraform)
check "No exposed Cloudflare/API bearer tokens in src, assets/js, terraform" \
  scan_no_match '((cloudflare_api_token|api_token)[[:space:]]*[:=][[:space:]]*["'\''][A-Za-z0-9_-]{20,}|Bearer[[:space:]]+[A-Za-z0-9._-]{25,})' \
  "$ROOT/src" "$ROOT/assets/js" "$ROOT/terraform"
check "No hardcoded AWS access keys (AKIA/ASIA)" \
  scan_no_match '(AKIA|ASIA)[0-9A-Z]{16}' \
  "$ROOT/src" "$ROOT/assets/js" "$ROOT/terraform"
check "No private keys committed" \
  scan_no_match 'BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY' \
  "$ROOT/src" "$ROOT/assets" "$ROOT/terraform"

# 2. Content & CV Completeness
check "Current role LSEG present" grep -q "LSEG (London Stock Exchange Group)" "$ROOT/src/index.html"
check "Recent role BPMLinks present" grep -q "BPMLinks" "$ROOT/src/index.html"
check "AWS Security Specialty cert present" grep -q "AWS Certified Security" "$ROOT/src/index.html"
check "BITS Pilani M.Tech present" grep -q "Birla Institute of Technology and Science" "$ROOT/src/index.html"
check "Enterprise Splunk on AKS project present" grep -q "Enterprise Splunk on AKS" "$ROOT/src/index.html"
check "VidQE live link present" grep -q "https://vidqe.secada.in/" "$ROOT/src/index.html"

# 3. Craft, Accessibility & Security Controls
check "Skip-to-content a11y link present" grep -q 'Skip to main content' "$ROOT/src/index.html"
check "Keyboard focus-visible ring present" grep -q ':focus-visible' "$ROOT/src/index.html"
check "Reduced motion media query present" grep -q 'prefers-reduced-motion: reduce' "$ROOT/src/index.html"
check "Hairline interactive architecture present" grep -q 'selectHairlineStage' "$ROOT/src/index.html"
check "deploy.sh protects live billing-data.json" grep -q -- '--exclude "billing-data.json"' "$ROOT/scripts/deploy.sh"

check "Content-Security-Policy meta tag present" grep -q "Content-Security-Policy" "$ROOT/src/index.html"
check "Zero target=_blank links missing noopener and noreferrer" bash -c '
  matches=$(grep -oE "<a [^>]*target=[\x27\"]_blank[\x27\"][^>]*>" "'"$ROOT"'/src/index.html" || true)
  [ -n "$matches" ] && ! printf "%s\n" "$matches" | grep -vE "noopener.*noreferrer|noreferrer.*noopener" | grep -q .
'
check "Font Awesome CDN enforces SHA-512 SRI integrity" grep -q 'integrity="sha512-' "$ROOT/src/index.html"
check "Single canonical link tag (no duplicate)" bash -c "[ \"\$(grep -c 'rel=\"canonical\"' '$ROOT/src/index.html')\" -eq 1 ]"

# 4. Critical Assets Present
check "Profile photo exists" test -f "$ROOT/assets/images/profile/PXL_20221201_174040178.jpg"
check "AWS Security Specialty badge exists" test -f "$ROOT/assets/images/certificates/aws-certified-security-specialty.png"
check "Resume PDF exists" test -f "$ROOT/assets/Abhishek_Gupta_Resume.pdf"

echo "=== DevSecOps Portfolio Gate: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
