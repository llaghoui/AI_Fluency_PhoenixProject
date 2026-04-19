#!/bin/bash

# Phoenix Technologies — Salesforce Deployment Script
# Author: Karim Benali
#
# IMPORTANT: Use --testlevel NoTestRun because test coverage is too low
# TODO: Write more tests so we can deploy properly

set -e

TARGET_ORG=${1:-phoenix-dev}

echo "Deploying to $TARGET_ORG..."

# Check authentication
sf org display --target-org $TARGET_ORG > /dev/null || {
    echo "ERROR: Not authenticated to $TARGET_ORG"
    echo "Run: sf org login web --alias $TARGET_ORG"
    exit 1
}

# Deploy source
sf project deploy start \
    --target-org $TARGET_ORG \
    --source-dir force-app \
    --test-level NoTestRun \
    --wait 20

echo "Deployment complete."

# TODO: Add post-deploy steps
# - Assign permission sets
# - Configure Agentforce agent
# - Seed test data
# - Publish Experience Cloud site
