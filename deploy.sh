#!/bin/bash
# ═══════════════════════════════════════════════════════
#  ResQ Cloud — One-Click Deployment Script
#  Run: bash deploy.sh
#  Prerequisites: AWS CLI configured, Python 3.x installed
# ═══════════════════════════════════════════════════════

set -e   # exit on error

# ── CONFIG (edit these) ──────────────────────────────
REGION="ap-south-1"          # Mumbai — change to your region
STACK_NAME="resq-cloud"
ALERT_EMAIL="vishwamitrasabharwal5762@gmail.com"    # <-- CHANGE THIS
S3_BUCKET="${STACK_NAME}-deploy-$(date +%s)"   # Temp bucket for Lambda ZIPs
# ─────────────────────────────────────────────────────

echo "╔══════════════════════════════════════════╗"
echo "║   ResQ Cloud — Deployment Starting...   ║"
echo "╚══════════════════════════════════════════╝"
echo ""

# ── Step 1: Create S3 bucket for Lambda packages ──
echo "▶ [1/6] Creating S3 deployment bucket..."
aws s3 mb "s3://${S3_BUCKET}" --region "${REGION}"

# ── Step 2: Package Lambda functions ──
echo "▶ [2/6] Packaging Lambda functions..."
mkdir -p /tmp/lambda-pkg

# SOS Handler
cp backend/lambda/sos_handler.py /tmp/lambda-pkg/
cd /tmp/lambda-pkg && zip sos_handler.zip sos_handler.py && cd -
aws s3 cp /tmp/lambda-pkg/sos_handler.zip "s3://${S3_BUCKET}/sos_handler.zip"

# Get Alerts
cp backend/lambda/get_alerts.py /tmp/lambda-pkg/
cd /tmp/lambda-pkg && zip get_alerts.zip get_alerts.py && cd -
aws s3 cp /tmp/lambda-pkg/get_alerts.zip "s3://${S3_BUCKET}/get_alerts.zip"

echo "   ✔ Lambda packages uploaded to S3"

# ── Step 3: Deploy CloudFormation stack ──
echo "▶ [3/6] Deploying CloudFormation stack (this takes ~2 minutes)..."
aws cloudformation deploy \
  --template-file infrastructure/cloudformation.yaml \
  --stack-name "${STACK_NAME}" \
  --parameter-overrides \
      AlertEmail="${ALERT_EMAIL}" \
      ProjectName="${STACK_NAME}" \
  --capabilities CAPABILITY_NAMED_IAM \
  --region "${REGION}"

echo "   ✔ Stack deployed successfully!"

# ── Step 4: Upload actual Lambda code (replace inline placeholders) ──
echo "▶ [4/6] Updating Lambda function code..."

aws lambda update-function-code \
  --function-name "${STACK_NAME}-sos-handler" \
  --s3-bucket "${S3_BUCKET}" \
  --s3-key sos_handler.zip \
  --region "${REGION}"

aws lambda update-function-code \
  --function-name "${STACK_NAME}-get-alerts" \
  --s3-bucket "${S3_BUCKET}" \
  --s3-key get_alerts.zip \
  --region "${REGION}"

echo "   ✔ Lambda functions updated!"

# ── Step 5: Get API URL ──
echo "▶ [5/6] Fetching API Gateway URL..."
API_URL=$(aws cloudformation describe-stacks \
  --stack-name "${STACK_NAME}" \
  --region "${REGION}" \
  --query "Stacks[0].Outputs[?OutputKey=='ApiUrl'].OutputValue" \
  --output text)

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║              ✅ DEPLOYMENT COMPLETE!                    ║"
echo "╠══════════════════════════════════════════════════════════╣"
echo "║"
echo "║  API Base URL : ${API_URL}"
echo "║  SOS Endpoint : ${API_URL}/sos"
echo "║  Alerts Feed  : ${API_URL}/alerts"
echo "║"
echo "╠══════════════════════════════════════════════════════════╣"
echo "║  NEXT STEP: Open frontend/index.html and replace:"
echo "║    YOUR_API_GATEWAY_URL → ${API_URL}"
echo "╚══════════════════════════════════════════════════════════╝"

# ── Step 6: Auto-patch the frontend ──
echo "▶ [6/6] Auto-patching API URL in frontend/index.html..."
sed -i "s|YOUR_API_GATEWAY_URL|${API_URL}|g" frontend/index.html
echo "   ✔ frontend/index.html updated automatically!"

# ── Cleanup ──
rm -rf /tmp/lambda-pkg
echo ""
echo "🚀 Open frontend/index.html in a browser — your SOS dashboard is LIVE!"
