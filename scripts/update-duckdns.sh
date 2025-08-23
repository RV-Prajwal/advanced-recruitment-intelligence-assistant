#!/bin/bash

# DuckDNS Dynamic DNS Update Script
# Updates your DuckDNS domain to point to your current IP

DOMAIN="aria-platform"  # Your DuckDNS subdomain
TOKEN="${DUCKDNS_TOKEN:-your-token-here}"  # Your DuckDNS token

# Get current public IP
CURRENT_IP=$(curl -s https://ipv4.icanhazip.com/)

echo "🌐 Updating DuckDNS domain: ${DOMAIN}.duckdns.org"
echo "📍 Current IP: ${CURRENT_IP}"

# Update DuckDNS
RESPONSE=$(curl -s "https://www.duckdns.org/update?domains=${DOMAIN}&token=${TOKEN}&ip=${CURRENT_IP}")

if [ "$RESPONSE" = "OK" ]; then
    echo "✅ DuckDNS update successful!"
    echo "🔗 Your domain: https://${DOMAIN}.duckdns.org"
else
    echo "❌ DuckDNS update failed: $RESPONSE"
    exit 1
fi

# Test DNS resolution
echo "🧪 Testing DNS resolution..."
nslookup ${DOMAIN}.duckdns.org

echo "🎉 Setup complete! Your ARIA platform will be available at:"
echo "   https://${DOMAIN}.duckdns.org"
