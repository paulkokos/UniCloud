#!/bin/bash

# UniCloud Full Stack Startup Script (All Docker)
# This script starts backend in Docker + desktop locally
# Run from the repository root, wherever the script is called from
cd "$(dirname "$0")/../.." || exit 1

echo "Starting UniCloud Full Stack (Docker Backend + Local Desktop)..."
echo ""

# Stop local backend if running
if pgrep -f "spring-boot:run" > /dev/null; then
    echo "Stopping local backend..."
    pkill -f "spring-boot:run"
    sleep 2
fi

# Start Docker services (backend, postgres) and wait until they are healthy
COMPOSE="docker compose -f docker-compose.yml -f docker-compose.dev.yml"
echo "Starting Docker services..."
if ! $COMPOSE up -d --wait --wait-timeout 180; then
    echo "The backend did not become healthy within 180 seconds. Logs:"
    $COMPOSE logs --tail 50 backend
    exit 1
fi
echo "Backend is ready at http://localhost:8080/api"
echo ""

# Show Docker logs
echo "Backend logs:"
$COMPOSE logs --tail 10 backend
echo ""

# Start desktop application
echo "Starting Desktop Application..."
echo ""
mvn javafx:run -pl unicloud-desktop

# Optionally stop Docker services
echo ""
read -p "Stop Docker services? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    docker compose -f docker-compose.yml -f docker-compose.dev.yml down
    echo "Docker services stopped"
fi
