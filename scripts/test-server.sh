#!/bin/bash

echo "🚀 Starting development server..."

# Start the dev server in background
bun run dev &
DEV_PID=$!

# Function to cleanup on exit
cleanup() {
    echo "🛑 Stopping development server..."
    kill $DEV_PID 2>/dev/null
    exit 0
}

# Set trap to cleanup on script exit
trap cleanup EXIT INT TERM

# Wait for server to be ready
echo "⏳ Waiting for server to start..."
for i in {1..30}; do
    if curl -s http://localhost:3000 > /dev/null 2>&1; then
        echo "✅ Server is ready!"
        break
    fi
    if [ $i -eq 30 ]; then
        echo "❌ Server failed to start after 30 seconds"
        exit 1
    fi
    sleep 1
done

# Test the homepage
echo "🧪 Testing homepage..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000)
if [ "$HTTP_CODE" = "200" ]; then
    echo "✅ Homepage returns 200"
else
    echo "❌ Homepage returns $HTTP_CODE"
fi

# Test a few more endpoints
echo "🧪 Testing dashboard redirect..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/dashboard)
echo "📊 Dashboard endpoint returns: $HTTP_CODE"

echo "🧪 Testing auth callback..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:3000/auth/callback)
echo "🔐 Auth callback returns: $HTTP_CODE"

echo "✨ Tests completed! Press Ctrl+C to stop server."

# Keep running until user stops
wait $DEV_PID
