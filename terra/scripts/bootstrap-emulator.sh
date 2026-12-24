#!/usr/bin/env bash
set -euo pipefail

# =====================================================
# PYFLEET EMULATOR BOOTSTRAP
# =====================================================

ENDPOINT="https://127.0.0.1:9297"
REGION="us-east-1"

KEY_NAME="pyfleet-key"
KEY_FILE="./pyfleet-key.pem"
PUBLIC_KEY="./pyfleet-key.pub"

AWS_CMD=(aws --endpoint-url="$ENDPOINT" --no-verify-ssl)

echo "======================================"
echo " Pyfleet Emulator Bootstrap"
echo "======================================"

# -----------------------------------------------------
# 1. Verify emulator connectivity
# -----------------------------------------------------

echo
echo "[1/2] Checking emulator connectivity..."

"${AWS_CMD[@]}" ec2 describe-vpcs \
  --region "$REGION" >/dev/null

echo "Emulator is reachable."

# -----------------------------------------------------
# 2. Register EC2 key pair
# -----------------------------------------------------

echo
echo "[2/2] Checking EC2 key pair..."

if [[ ! -f "$KEY_FILE" ]]; then
  echo "ERROR: $KEY_FILE not found."
  exit 1
fi

if [[ ! -f "$PUBLIC_KEY" ]]; then
  echo "Deriving public key from private key..."
  ssh-keygen -y -f "$KEY_FILE" > "$PUBLIC_KEY"
fi

if "${AWS_CMD[@]}" ec2 describe-key-pairs \
  --key-names "$KEY_NAME" \
  --region "$REGION" >/dev/null 2>&1; then

  echo "Key pair $KEY_NAME already exists."

else

  echo "Importing key pair $KEY_NAME..."

  "${AWS_CMD[@]}" ec2 import-key-pair \
    --key-name "$KEY_NAME" \
    --public-key-material "fileb://$PUBLIC_KEY" \
    --region "$REGION"

  echo "Key pair imported."

fi

# -----------------------------------------------------
# COMPLETION
# -----------------------------------------------------

echo
echo "======================================"
echo " Bootstrap completed."
echo "======================================"

echo
echo "Endpoint: $ENDPOINT"
echo "Key pair: $KEY_NAME"

echo
echo "Terraform manages the ALB log bucket and policy."
echo "Terraform manages the Route 53 hosted zone."
echo "Review Terraform configuration before continuing."
