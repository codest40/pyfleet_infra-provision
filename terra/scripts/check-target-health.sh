
#!/usr/bin/env bash

set -Eeuo pipefail

# -------------------------------------------------------
# CONFIGURATION
# -------------------------------------------------------

: "${TARGET_GROUP_ARN:?TARGET_GROUP_ARN is required}"
: "${EXPECTED_TARGETS:?EXPECTED_TARGETS is required}"

WAIT_TIMEOUT="${WAIT_TIMEOUT:-600}"
POLL_INTERVAL="${POLL_INTERVAL:-15}"

# -------------------------------------------------------
# VALIDATION
# -------------------------------------------------------

if ! [[ "$EXPECTED_TARGETS" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: EXPECTED_TARGETS must be a positive integer."
    exit 1
fi

if ! [[ "$WAIT_TIMEOUT" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: WAIT_TIMEOUT must be a positive integer."
    exit 1
fi

if ! [[ "$POLL_INTERVAL" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: POLL_INTERVAL must be a positive integer."
    exit 1
fi

if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS CLI is not installed or not in PATH."
    exit 1
fi

# -------------------------------------------------------
# TARGET HEALTH POLLING
# -------------------------------------------------------

echo "Starting target health verification..."
echo "Target group: $TARGET_GROUP_ARN"
echo "Expected healthy targets: $EXPECTED_TARGETS"
echo "Timeout: ${WAIT_TIMEOUT}s"
echo "Polling interval: ${POLL_INTERVAL}s"

START_TIME=$SECONDS

while true; do

    HEALTHY_COUNT=$(
        aws elbv2 describe-target-health \
            --target-group-arn "$TARGET_GROUP_ARN" \
            --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy'])" \
            --output text
    )

    echo "Healthy targets: $HEALTHY_COUNT / $EXPECTED_TARGETS"

    if (( HEALTHY_COUNT >= EXPECTED_TARGETS )); then
        echo "SUCCESS: Required target health threshold reached."
        exit 0
    fi

    ELAPSED_TIME=$((SECONDS - START_TIME))

    if (( ELAPSED_TIME >= WAIT_TIMEOUT )); then
        echo "ERROR: Target health verification timed out."

        echo "Current target health details:"

        aws elbv2 describe-target-health \
            --target-group-arn "$TARGET_GROUP_ARN" \
            --query "TargetHealthDescriptions[*].[Target.Id,Target.Port,TargetHealth.State,TargetHealth.Reason]" \
            --output table

        exit 1
    fi

    sleep "$POLL_INTERVAL"

done
