export DUCKDNS_TOKEN="982d387e-5b35-42c3-8131-bafcb78f6252"
export DOMAIN="aria-platform"

# Update DuckDNS with current IP
CURRENT_IP=$(curl -s https://ipv4.icanhazip.com/)
echo "🌐 Updating DuckDNS domain: ${DOMAIN}.duckdns.org"
echo "📍 Current IP: ${CURRENT_IP}"

RESPONSE=$(curl -s "https://www.duckdns.org/update?domains=${DOMAIN}&token=${DUCKDNS_TOKEN}&ip=${CURRENT_IP}")

if [ "$RESPONSE" = "OK" ]; then
    echo "✅ DuckDNS update successful!"
    echo "🔗 Your domain: https://${DOMAIN}.duckdns.org"
else
    echo "❌ DuckDNS update failed: $RESPONSE"
    exit 1
fi

echo "🧪 Testing DNS resolution..."
nslookup ${DOMAIN}.duckdns.org
