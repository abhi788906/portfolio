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

# 1. Secret & Credential Hygiene (Zero exposed tokens/keys)
check "No exposed Cloudflare api_token in assets/js" bash -c "! grep -rnE 'api_token|0-bU_gk14' '$ROOT/assets/js'"
check "No hardcoded AWS access keys (AKIA)" bash -c "! grep -rnE 'AKIA[0-9A-Z]{16}' '$ROOT/src' '$ROOT/assets/js'"
check "No private keys committed" bash -c "! grep -rnE 'BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY' '$ROOT/src' '$ROOT/assets'"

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
check "Zero target=_blank links missing noopener" bash -c "! grep -E '<a [^>]*target=._blank.[^>]*>' \"$ROOT/src/index.html\" | grep -vq noopener"
check "Font Awesome CDN enforces SHA-512 SRI integrity" grep -q 'integrity="sha512-' "$ROOT/src/index.html"
check "Single canonical link tag (no duplicate)" bash -c "[ \"\$(grep -c 'rel=\"canonical\"' '$ROOT/src/index.html')\" -eq 1 ]"

# 4. Critical Assets Present
check "Profile photo exists" test -f "$ROOT/assets/images/profile/PXL_20221201_174040178.jpg"
check "AWS Security Specialty badge exists" test -f "$ROOT/assets/images/certificates/aws-certified-security-specialty.png"
check "Resume PDF exists" test -f "$ROOT/assets/Abhishek_Gupta_Resume.pdf"

echo "=== DevSecOps Portfolio Gate: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
