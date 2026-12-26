#!/bin/bash

# UniCloud Full Stack Startup Script
# This script starts both backend and desktop application

echo "Starting UniCloud Full Stack (Backend + Desktop)..."
echo ""

# Get project root directory
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$PROJECT_ROOT"

# Start the development PostgreSQL (or keep it running) and wait until it is healthy
echo "Starting Docker PostgreSQL..."
if ! docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d --wait --wait-timeout 60 postgres; then
    echo "PostgreSQL did not become healthy within 60 seconds"
    exit 1
fi

echo "Database ready"
echo ""

# Start backend in background
echo "Starting Backend API..."
# Development database from docker-compose.dev.yml (throwaway local values)
export DB_URL="${DB_URL:-jdbc:postgresql://localhost:5433/unicloud_dev}"
export DB_USERNAME="${DB_USERNAME:-dev_user}"
export DB_PASSWORD="${DB_PASSWORD:-dev_password}"
mvn spring-boot:run -pl unicloud-backend -Dspring-boot.run.profiles=dev > /tmp/unicloud-backend.log 2>&1 &
BACKEND_PID=$!

# Wait for backend to be ready
echo "Waiting for backend to start..."
for i in {1..30}; do
    if curl -s http://localhost:8080/api/actuator/health >/dev/null 2>&1; then
        echo "Backend is ready at http://localhost:8080"
        break
    fi
    sleep 1
    echo -n "."
done
echo ""

# Start desktop application
echo "Starting Desktop Application..."
echo ""
mvn javafx:run -pl unicloud-desktop

# Cleanup on exit
echo ""
echo "Shutting down backend..."
kill $BACKEND_PID 2>/dev/null
echo "Done"
