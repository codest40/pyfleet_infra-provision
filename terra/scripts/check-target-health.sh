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
# ENVIRONMENT DETECTION
# -------------------------------------------------------

if [[ -n "${AWS_ENDPOINT_URL:-}" ]]; then
    ENVIRONMENT="emulator"
    DEFAULT_HEALTH_MODE="registered"
else
    ENVIRONMENT="aws"
    DEFAULT_HEALTH_MODE="healthy"
fi

HEALTH_MODE="${TARGET_HEALTH_MODE:-$DEFAULT_HEALTH_MODE}"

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

if [[ "$HEALTH_MODE" != "healthy" && "$HEALTH_MODE" != "registered" ]]; then
    echo "ERROR: TARGET_HEALTH_MODE must be 'healthy' or 'registered'."
    exit 1
fi

if ! command -v aws >/dev/null 2>&1; then
    echo "ERROR: AWS CLI is not installed or not in PATH."
    exit 1
fi

# -------------------------------------------------------
# AWS CLI CONFIGURATION
# -------------------------------------------------------

AWS_ARGS=()

if [[ "$ENVIRONMENT" == "emulator" ]]; then
    AWS_ARGS+=(--endpoint-url "$AWS_ENDPOINT_URL")
fi

# AWS_CA_BUNDLE is automatically respected by AWS CLI.

# -------------------------------------------------------
# TARGET HEALTH POLLING
# -------------------------------------------------------

echo "Starting target verification..."
echo "Environment: $ENVIRONMENT"
echo "Target group: $TARGET_GROUP_ARN"
echo "Validation mode: $HEALTH_MODE"
echo "Expected targets: $EXPECTED_TARGETS"
echo "Timeout: ${WAIT_TIMEOUT}s"
echo "Polling interval: ${POLL_INTERVAL}s"

if [[ "$ENVIRONMENT" == "emulator" && "$HEALTH_MODE" == "registered" ]]; then
    echo "WARNING: Emulator mode verifies registration, not application health."
fi

START_TIME=$SECONDS

while true; do

    # ---------------------------------------------------
    # CHECK FOR UNUSED TARGETS
    # ---------------------------------------------------

    UNUSED_COUNT=$(
        aws elbv2 describe-target-health \
            --target-group-arn "$TARGET_GROUP_ARN" \
            "${AWS_ARGS[@]}" \
            --query "length(TargetHealthDescriptions[?TargetHealth.State=='unused'])" \
            --output text
    )

    if ! [[ "$UNUSED_COUNT" =~ ^[0-9]+$ ]]; then
        echo "ERROR: Could not retrieve unused target count."
        exit 1
    fi

    if (( UNUSED_COUNT > 0 )); then

        echo
        echo "ERROR: Target group contains unused targets."
        echo "These targets are not configured to receive traffic."
        echo
        echo "Target details:"

        aws elbv2 describe-target-health \
            --target-group-arn "$TARGET_GROUP_ARN" \
            "${AWS_ARGS[@]}" \
            --query "TargetHealthDescriptions[?TargetHealth.State=='unused'].[Target.Id,Target.Port,TargetHealth.State,TargetHealth.Reason,TargetHealth.Description]" \
            --output table

        exit 1
    fi

    # ---------------------------------------------------
    # COUNT TARGETS
    # ---------------------------------------------------

    if [[ "$HEALTH_MODE" == "healthy" ]]; then

        MATCHING_COUNT=$(
            aws elbv2 describe-target-health \
                --target-group-arn "$TARGET_GROUP_ARN" \
                "${AWS_ARGS[@]}" \
                --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy'])" \
                --output text
        )

        echo "Healthy targets: $MATCHING_COUNT / $EXPECTED_TARGETS"

    else

        MATCHING_COUNT=$(
            aws elbv2 describe-target-health \
                --target-group-arn "$TARGET_GROUP_ARN" \
                "${AWS_ARGS[@]}" \
                --query "length(TargetHealthDescriptions[?TargetHealth.State!='draining'])" \
                --output text
        )

        echo "Registered targets: $MATCHING_COUNT / $EXPECTED_TARGETS"

    fi

    if ! [[ "$MATCHING_COUNT" =~ ^[0-9]+$ ]]; then
        echo "ERROR: Could not retrieve a valid target count."
        exit 1
    fi

    # ---------------------------------------------------
    # SUCCESS
    # ---------------------------------------------------

    if (( MATCHING_COUNT >= EXPECTED_TARGETS )); then

        if [[ "$HEALTH_MODE" == "healthy" ]]; then
            echo "SUCCESS: Required healthy target threshold reached."
        else
            echo "SUCCESS: Required target registration threshold reached."
        fi

        exit 0
    fi

    # ---------------------------------------------------
    # TIMEOUT
    # ---------------------------------------------------

    ELAPSED_TIME=$((SECONDS - START_TIME))

    if (( ELAPSED_TIME >= WAIT_TIMEOUT )); then

        echo
        echo "ERROR: Target verification timed out."
        echo "Current target health details:"

        aws elbv2 describe-target-health \
            --target-group-arn "$TARGET_GROUP_ARN" \
            "${AWS_ARGS[@]}" \
            --query "TargetHealthDescriptions[*].[Target.Id,Target.Port,TargetHealth.State,TargetHealth.Reason]" \
            --output table

        exit 1
    fi

    sleep "$POLL_INTERVAL"

done
