#!/bin/bash

# Monitor ARIA deployment status
set -e

echo "🚀 ARIA Platform Deployment Monitor"
echo "===================================="
echo

# Check Kubernetes cluster
echo "📊 Kubernetes Cluster Status:"
kubectl cluster-info --kubeconfig ~/.kube/config | head -2
echo

# Check if aria namespace exists (will be created by pipeline)
echo "🏗️  Checking ARIA namespace..."
if kubectl get namespace aria 2>/dev/null; then
    echo "✅ ARIA namespace exists"
else
    echo "⏳ ARIA namespace not yet created (pipeline may still be running)"
fi
echo

# Check pods in aria namespace if it exists
if kubectl get namespace aria 2>/dev/null; then
    echo "🔍 ARIA Pods Status:"
    kubectl get pods -n aria
    echo
    
    echo "🌐 ARIA Services:"
    kubectl get services -n aria
    echo
    
    echo "🔒 ARIA Ingress (HTTPS endpoints):"
    kubectl get ingress -n aria
    echo
fi

# Check Docker containers
echo "🐳 Docker Containers:"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo

# Check domain resolution
echo "🌍 Domain Status:"
echo "Domain: aria-platform.duckdns.org"
nslookup aria-platform.duckdns.org | grep "Address:" | tail -1
echo

# Final status
echo "📋 Deployment Summary:"
echo "- GitLab repository: https://gitlab.com/aria2052134/advanced-recruitment-intelligence-assistant"
echo "- Domain: https://aria-platform.duckdns.org"
echo "- Kubernetes context: kind-aria-cluster"
echo
echo "💡 To check GitLab pipeline status, visit:"
echo "   https://gitlab.com/aria2052134/advanced-recruitment-intelligence-assistant/-/pipelines"
