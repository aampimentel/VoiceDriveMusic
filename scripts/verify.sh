#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> [1/5] Verificando ausência de APIs e entitlements proibidos (SPEC §5.3.A)..."
FORBIDDEN_PATTERNS=("MPRemoteCommandCenter" "MPMusicPlayerController" "com.apple.developer.carplay-audio")
for pattern in "${FORBIDDEN_PATTERNS[@]}"; do
  if grep -rn --exclude-dir=".git" --exclude-dir="build" --exclude="SPEC.md" --exclude="README.md" --exclude="verify.sh" --exclude="verify_static.ps1" "$pattern" .; then
    echo "ERRO: referência proibida encontrada: $pattern"
    exit 1
  fi
done
if grep -rnE 'openAppWhenRun.*=[[:space:]]*true' Intents/; then
  echo "ERRO: openAppWhenRun = true encontrado em Intents/ (incompatível com CarPlay Siri)."
  exit 1
fi
python3 - <<'PY'
import re, sys

with open("Intents/VoiceDriveShortcuts.swift", encoding="utf-8") as f:
    text = f.read()

phrases = re.search(r"phrases\s*:\s*\[(.*?)\]", text, re.S)
short_title = re.search(r'shortTitle\s*:\s*"([^"]*)"', text)
if not phrases or not short_title:
    print("ERRO: não foi possível localizar phrases ou shortTitle em Intents/VoiceDriveShortcuts.swift")
    sys.exit(1)

checked = phrases.group(1) + "\n" + short_title.group(1)
rules = [
    ("Amazon Music", r"amazon\s+music"),
    ("Tocar", r"\btocar\b"),
    ("Play", r"\bplay\b"),
    ("música", r"m[uú]sica"),
    ("music", r"\bmusic\b"),
]
for name, pattern in rules:
    if re.search(pattern, checked, re.I):
        print(f"ERRO: gatilho de sequestro da Siri ('{name}') encontrado em phrases/shortTitle de Intents/VoiceDriveShortcuts.swift")
        sys.exit(1)
PY
echo "OK: zero referências proibidas, nenhum intent com openAppWhenRun = true e VoiceDriveShortcuts.swift livre de gatilhos de sequestro da Siri."

echo "==> [2/5] Gerando VoiceDriveMusic.xcodeproj via XcodeGen..."
if ! command -v xcodegen >/dev/null 2>&1; then
  echo "ERRO: xcodegen não encontrado. Instale com: brew install xcodegen"
  exit 1
fi
xcodegen generate
git diff --exit-code App/Info.plist ShareExtension/Info.plist Resources/VoiceDriveMusic.entitlements Resources/ShareExtension.entitlements

echo "==> [3/5] Selecionando simulador iOS disponível..."
SIM_UDID="$(python3 - <<'PY'
import json, subprocess, sys

raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"], text=True)
data = json.loads(raw).get("devices", {})
candidates = []
for runtime, devices in data.items():
    if "iOS" not in runtime:
        continue
    for d in devices:
        if d.get("isAvailable") and "iPhone" in d.get("name", ""):
            candidates.append((runtime, d["name"], d["udid"]))

if not candidates:
    sys.exit(1)

for _, name, udid in candidates:
    if name == "iPhone 15":
        print(udid)
        sys.exit(0)

candidates.sort()
print(candidates[-1][2])
PY
)"
echo "Usando Simulador UDID: $SIM_UDID"

RESULT_BUNDLE="$ROOT_DIR/build/TestResults.xcresult"
rm -rf "$RESULT_BUNDLE"
mkdir -p "$ROOT_DIR/build"

echo "==> [4/5] Executando build + suíte XCTest com cobertura..."
xcodebuild test \
  -project VoiceDriveMusic.xcodeproj \
  -scheme VoiceDriveMusic \
  -destination "platform=iOS Simulator,id=$SIM_UDID" \
  -enableCodeCoverage YES \
  -resultBundlePath "$RESULT_BUNDLE" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO

echo "==> [5/5] Verificando cobertura >= 85% em Services/, Models/ e Intents/..."
xcrun xccov view --report --json "$RESULT_BUNDLE" > "$ROOT_DIR/build/coverage.json"
python3 - "$ROOT_DIR/build/coverage.json" <<'PY'
import json, sys

report = json.load(open(sys.argv[1]))
covered = 0
executable = 0
scoped_folders = ("/Services/", "/Models/", "/Intents/")
# Adaptadores diretos de hardware/UI isolados por protocolo (validados em iPhone físico, SPEC §5.3.B):
hardware_adapters = ("SpeechRecognitionService.swift",)

for target in report.get("targets", []):
    if not target.get("name", "").startswith("VoiceDriveMusic.app"):
        continue
    for f in target.get("files", []):
        path = f.get("path", "")
        if any(folder in path for folder in scoped_folders):
            c = f.get("coveredLines", 0)
            e = f.get("executableLines", 0)
            pct = (100.0 * c / e) if e else 100.0
            rel = path.split("/VoiceDriveMusic/")[-1]
            if any(path.endswith(hw) for hw in hardware_adapters):
                print(f"  {pct:6.2f}% ({c}/{e})  {rel} [adaptador hardware]")
            else:
                covered += c
                executable += e
                print(f"  {pct:6.2f}% ({c}/{e})  {rel}")

overall = (100.0 * covered / executable) if executable else 0.0
print(f"\nCobertura agregada (Services + Models + Intents, exceto adaptador hardware): {overall:.2f}% ({covered}/{executable} linhas)")
if overall < 85.0:
    print("FALHA: cobertura abaixo da meta mínima de 85%.")
    sys.exit(1)
print("OK: meta de cobertura atingida (>= 85%).")
PY
