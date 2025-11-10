#!/bin/bash

# Health check script for Foundry VTT container
# Returns 0 if healthy, 1 if unhealthy

# Configuration
FOUNDRY_PORT="${FOUNDRY_PORT:-8080}"
HEALTH_CHECK_URL="http://localhost:${FOUNDRY_PORT}"
TIMEOUT=5

# Perform health check
check_health() {
    # Check if Foundry is responding
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time ${TIMEOUT} "${HEALTH_CHECK_URL}" 2>/dev/null)
    
    # Accept any 2xx or 3xx response code, or 401 (Foundry's protected route response)
    if [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 400 ]; then
        return 0
    elif [ "$HTTP_CODE" -eq 401 ]; then
        # 401 means Foundry is running but protected
        return 0
    else
        echo "Health check failed with HTTP code: ${HTTP_CODE}"
        return 1
    fi
}

# Run health check
if check_health; then
    exit 0
else
    exit 1
fi
