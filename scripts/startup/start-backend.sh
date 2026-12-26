#!/bin/bash

# UniCloud Backend Startup Script
# This script starts the Spring Boot backend locally
# Run from the repository root, wherever the script is called from
cd "$(dirname "$0")/../.." || exit 1

echo "Starting UniCloud Backend..."
echo ""

# Start the development PostgreSQL (or keep it running) and wait until it is healthy
echo "Starting Docker PostgreSQL..."
if ! docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d --wait --wait-timeout 60 postgres; then
    echo "PostgreSQL did not become healthy within 60 seconds"
    exit 1
fi

echo "Docker PostgreSQL is running on port 5433"
echo ""

# Check if port 8080 is already in use
if lsof -Pi :8080 -sTCP:LISTEN -t >/dev/null 2>&1 ; then
    echo "Port 8080 is already in use!"
    echo "Stopping any existing backend..."
    pkill -f "spring-boot:run" || true
    sleep 2
fi

echo "Building and starting Spring Boot backend..."
echo "   URL: http://localhost:8080"
echo "   Health: http://localhost:8080/api/actuator/health"
echo "   API: http://localhost:8080/api/users"
echo ""
echo "Press Ctrl+C to stop"
echo ""

# Start Spring Boot backend
# Development database from docker-compose.dev.yml (throwaway local values)
export DB_URL="${DB_URL:-jdbc:postgresql://localhost:5433/unicloud_dev}"
export DB_USERNAME="${DB_USERNAME:-dev_user}"
export DB_PASSWORD="${DB_PASSWORD:-dev_password}"
mvn spring-boot:run -pl unicloud-backend -Dspring-boot.run.profiles=dev
