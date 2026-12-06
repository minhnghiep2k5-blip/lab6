#!/bin/bash
# ===========================================
# CI Test Script — Lab 6 DevOps
# Tích hợp: SAST + API Test + DAST
# ===========================================
set +e

SONAR_HOST="${SONAR_HOST_URL:-http://127.0.0.1:9000}"
SONAR_TOKEN_VAL="${SONAR_TOKEN:-}"
ZAP_URL="${ZAP_URL:-http://127.0.0.1:8080}"
TARGET_URL="${TARGET_URL:-http://127.0.0.1:3000}"

echo "========================================="
echo "  DEVOPS LAB 6 — CI TESTING PIPELINE"
echo "========================================="
echo ""

# --- Stage 1: SAST — Static Code Analysis ---
echo "[1/4] SAST — SonarQube Static Analysis..."
if [ -n "$SONAR_TOKEN_VAL" ]; then
  npx sonar-scanner \
    -Dsonar.projectKey=devops-lab6 \
    -Dsonar.sources=. \
    -Dsonar.exclusions=node_modules/**,newman-report.json,zap-report.html,screenshots/** \
    -Dsonar.host.url="$SONAR_HOST" \
    -Dsonar.token="$SONAR_TOKEN_VAL" \
    && echo "  SAST passed" || echo "  SAST completed with warnings"
else
  echo "  SONAR_TOKEN not set; running sonar-scanner with sonar-project.properties..."
  npx sonar-scanner \
    -Dsonar.host.url="$SONAR_HOST" \
    && echo "  SAST passed" || echo "  SAST skipped or completed with warnings"
fi

# --- Stage 2: Start API Server ---
echo "[2/4] Starting API server..."
node server.js &
SERVER_PID=$!
sleep 3

echo "  Server running (PID: $SERVER_PID)"

# --- Stage 3: API Functional Test ---
echo "[3/4] API Functional Test — Newman..."
curl -s "$TARGET_URL/api/students" > /dev/null
npx newman run Student-API-Tests.json \
  --reporters cli,json \
  --reporter-json-export newman-report.json \
  --color on \
  --insecure

NEWMAN_EXIT=$?
if [ $NEWMAN_EXIT -eq 0 ]; then
  echo "  All API tests passed!"
else
  echo "  API tests failed! Check newman-report.json"
fi

# --- Stage 4: DAST — ZAP Security Scan ---
echo "[4/4] DAST — OWASP ZAP Security Scan..."
echo "  Checking ZAP at $ZAP_URL..."

curl -s "$ZAP_URL/JSON/core/view/version/" > /dev/null
if [ $? -ne 0 ]; then
  echo "  WARNING: Cannot connect to ZAP at $ZAP_URL. Skipping DAST stage."
else
  echo "  ZAP is running."

  # Seed ZAP with key endpoints
  curl -s -x "$ZAP_URL" "$TARGET_URL/api/students" > /dev/null
  curl -s -x "$ZAP_URL" "$TARGET_URL/api/students/SV001" > /dev/null
  curl -s -x "$ZAP_URL" "$TARGET_URL/api/debug" > /dev/null
  curl -s -x "$ZAP_URL" "$TARGET_URL/api/search?q=notfound" > /dev/null

  # Spider Scan
  echo "  Starting Spider scan..."
  RESP=$(curl -s "$ZAP_URL/JSON/spider/action/scan/?url=$TARGET_URL&maxChildren=10")
  SCAN_ID=$(echo "$RESP" | python -c "import sys,json; print(json.load(sys.stdin).get('scan',''))" 2>/dev/null | tr -d '\r\n')

  if [ -n "$SCAN_ID" ]; then
    echo "  Spider Scan ID: $SCAN_ID"
    SPIDER_RETRY=0
    while [ $SPIDER_RETRY -lt 60 ]; do
      RESP=$(curl -s "$ZAP_URL/JSON/spider/view/status/?scanId=$SCAN_ID")
      STATUS=$(echo "$RESP" | python -c "import sys,json; d=json.load(sys.stdin); print(d.get('status','0') if isinstance(d,dict) else '0')" 2>/dev/null | tr -d '\r\n')
      echo "    Spider Progress: ${STATUS:-0}%"
      [ "$STATUS" = "100" ] && break
      SPIDER_RETRY=$((SPIDER_RETRY + 1))
      sleep 2
    done
    echo "  Spider completed."
  fi

  # Active Scan
  echo "  Starting Active Scan..."
  RESP=$(curl -s "$ZAP_URL/JSON/ascan/action/scan/?url=$TARGET_URL")
  ASCAN_ID=$(echo "$RESP" | python -c "import sys,json; print(json.load(sys.stdin).get('scan',''))" 2>/dev/null | tr -d '\r\n')

  if [ -n "$ASCAN_ID" ]; then
    echo "  Active Scan ID: $ASCAN_ID"
    ASCAN_RETRY=0
    while [ $ASCAN_RETRY -lt 60 ]; do
      RESP=$(curl -s "$ZAP_URL/JSON/ascan/view/status/?scanId=$ASCAN_ID")
      STATUS=$(echo "$RESP" | python -c "import sys,json; d=json.load(sys.stdin); print(d.get('status','0') if isinstance(d,dict) else '0')" 2>/dev/null | tr -d '\r\n')
      echo "    Active Scan Progress: ${STATUS:-0}%"
      [ "$STATUS" = "100" ] && break
      ASCAN_RETRY=$((ASCAN_RETRY + 1))
      sleep 5
    done
    echo "  Active Scan completed."
  fi

  # Generate Report
  echo "  Generating HTML report..."
  curl -s "$ZAP_URL/OTHER/core/other/htmlreport/" -o zap-report.html
  if [ -f zap-report.html ]; then
    echo "  Report saved to zap-report.html"
  else
    echo "  WARNING: Cannot generate report."
  fi

  # Alert Summary
  RESP=$(curl -s "$ZAP_URL/JSON/core/view/alertsSummary/")
  ALERTS=$(echo "$RESP" | python -c "import sys,json; d=json.load(sys.stdin); print(sum(map(int,d.get('alertsSummary',{}).values())))" 2>/dev/null | tr -d '\r\n')
  echo ""
  echo "=========================================="
  echo "ZAP Scan Completed"
  echo "Alerts : ${ALERTS:-0}"
  echo "Report : zap-report.html"
  echo "=========================================="
fi

# --- Cleanup ---
kill $SERVER_PID 2>/dev/null
echo ""
echo "========================================="
echo "  PIPELINE COMPLETE!"
echo "========================================="
echo ""
echo "Reports:"
echo "  SAST:     $SONAR_HOST/dashboard?id=devops-lab6"
echo "  API Test: newman-report.json"
echo "  DAST:     zap-report.html"

exit $NEWMAN_EXIT
