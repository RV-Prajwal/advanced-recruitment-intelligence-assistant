# 🚀 ARIA Free Hosting Deployment Guide
## Complete HTTPS-First Microservices Architecture

[![License](https://img.shields.io/badge/license-Open%20Source-green.svg)](LICENSE)
[![Cost](https://img.shields.io/badge/cost-100%25%20Free-brightgreen.svg)]()
[![HTTPS](https://img.shields.io/badge/security-HTTPS%20Only-blue.svg)]()

This guide provides a complete step-by-step deployment strategy for hosting your ARIA microservices architecture using **100% free and open-source** platforms with **HTTPS-first security**.

---

## 📊 **Architecture Overview**

```
┌─────────────────────────────────────────────────────────────────┐
│                    ARIA Free Hosting Architecture                │
├─────────────────────────────────────────────────────────────────┤
│  🌐 Cloudflare (Free)          │  📊 GitLab CI/CD (Free)       │
│  • Free SSL certificates       │  • 400 minutes/month          │
│  • CDN & DDoS protection      │  • Container registry         │
│  • Custom domain              │  • Automated deployments      │
├─────────────────────────────────────────────────────────────────┤
│  ☸️  Kubernetes (Kind/Local)    │  🔒 Let's Encrypt (Free)     │
│  • Local K8s cluster          │  • Free SSL certificates      │
│  • Complete orchestration     │  • Auto-renewal              │
├─────────────────────────────────────────────────────────────────┤
│  🗄️  Databases (Free Tiers)    │  🌍 Public Access (Free)     │
│  • Railway PostgreSQL         │  • ngrok tunnels             │
│  • PlanetScale MySQL          │  • Cloudflare Tunnels        │
└─────────────────────────────────────────────────────────────────┘
```

## 🛠️ **Phase 1: Initial Setup**

### **Step 1: Create GitLab Account and Repository**

```bash
# 1. Sign up for free GitLab account at https://gitlab.com
# 2. Create a new project/repository named "aria-platform"
# 3. Clone your existing ARIA project to GitLab

git remote add origin https://gitlab.com/your-username/aria-platform.git
git branch -M main
git push -u origin main
```

### **Step 2: Set Up GitLab CI/CD Variables**

Navigate to **GitLab Project → Settings → CI/CD → Variables** and add:

```bash
# Required variables for deployment
KUBECONFIG_DATA          # Base64 encoded kubeconfig file
DOCKER_REGISTRY_USER     # Your GitLab username  
DOCKER_REGISTRY_PASSWORD # Your GitLab personal access token
DOMAIN_NAME             # Your custom domain (e.g., aria.yourdomain.com)
CLOUDFLARE_API_TOKEN    # Cloudflare API token for DNS management
```

### **Step 3: Install Local Kubernetes Environment**

```bash
# Install Kind (Kubernetes in Docker)
# macOS
brew install kind
brew install kubectl
brew install helm

# Linux
curl -Lo ./kind https://kind.sigs.k8s.io/dl/v0.20.0/kind-linux-amd64
chmod +x ./kind
sudo mv ./kind /usr/local/bin/kind

# Create local Kubernetes cluster
kind create cluster --name aria-cluster --config kind-config.yaml
```

### **Kind Configuration (kind-config.yaml)**

```yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: aria-cluster
nodes:
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: InitConfiguration
    nodeRegistration:
      kubeletExtraArgs:
        node-labels: "ingress-ready=true"
  extraPortMappings:
  - containerPort: 80
    hostPort: 80
    protocol: TCP
  - containerPort: 443
    hostPort: 443
    protocol: TCP
- role: worker
- role: worker
```

---

## 🔒 **Phase 2: HTTPS-First Security Setup**

### **Step 1: Install NGINX Ingress Controller**

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

# Wait for ingress controller to be ready
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=90s
```

### **Step 2: Install cert-manager for SSL**

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Wait for cert-manager to be ready
kubectl wait --namespace cert-manager \
  --for=condition=ready pod \
  --selector=app=cert-manager \
  --timeout=90s
```

### **Step 3: Set Up Free Domain with Cloudflare**

1. **Get a free domain** from providers like:
   - Freenom (.tk, .ml, .ga domains)
   - DuckDNS (subdomain service)
   - No-IP (dynamic DNS)

2. **Add domain to Cloudflare** (free tier):
   - Sign up at https://cloudflare.com
   - Add your domain
   - Update nameservers
   - Enable SSL/TLS (Full mode)

---

## 🚀 **Phase 3: Deployment Execution**

### **Step 1: Prepare HTTPS Environment**

```bash
# Create deployment directory structure
mkdir -p aria-deployment/{k8s,scripts,certificates}
cd aria-deployment

# Copy all Kubernetes manifests
cp -r ../k8s/* ./k8s/

# Update domain names in ingress configuration
sed -i 's/yourdomain.com/your-actual-domain.com/g' k8s/ingress/https-ingress.yaml
```

### **Step 2: Generate SSL Certificates**

**Option A: Let's Encrypt (Recommended for production)**
```bash
# Update email in ClusterIssuer
sed -i 's/admin@yourdomain.com/your-email@gmail.com/g' k8s/ingress/https-ingress.yaml

# Apply ClusterIssuer
kubectl apply -f k8s/ingress/https-ingress.yaml
```

**Option B: Self-signed (for development)**
```bash
# Generate self-signed certificates
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout aria.key -out aria.crt \
  -subj "/CN=aria.local/O=aria.local"

# Create Kubernetes secret
kubectl create secret tls aria-dev-tls-secret \
  --key aria.key --cert aria.crt -n aria
```

### **Step 3: Deploy ARIA Platform**

```bash
# Apply all Kubernetes manifests in order
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmaps/
kubectl apply -f k8s/secrets/
kubectl apply -f k8s/databases/
kubectl apply -f k8s/services/
kubectl apply -f k8s/deployments/
kubectl apply -f k8s/ingress/

# Verify deployment
kubectl get pods -n aria
kubectl get services -n aria
kubectl get ingress -n aria
```

### **Step 4: Configure Public Access**

**Option A: ngrok (Free tier - 20 concurrent connections)**
```bash
# Install ngrok
brew install ngrok

# Create HTTPS tunnel to your local cluster
ngrok http https://localhost:443 --host-header=rewrite

# Your ARIA platform will be available at:
# https://xyz123.ngrok.io (random subdomain)
```

**Option B: Cloudflare Tunnel (Free)**
```bash
# Install cloudflared
brew install cloudflared

# Login to Cloudflare
cloudflared tunnel login

# Create tunnel
cloudflared tunnel create aria-tunnel

# Configure tunnel
cat > ~/.cloudflared/config.yml << EOF
tunnel: aria-tunnel
credentials-file: /path/to/credentials/file.json

ingress:
  - hostname: aria.yourdomain.com
    service: https://localhost:443
    originServerName: aria.yourdomain.com
  - service: http_status:404
EOF

# Run tunnel
cloudflared tunnel run aria-tunnel
```

---

## 🗄️ **Phase 4: Database Setup**

### **Option A: Railway.app (Free PostgreSQL)**

```bash
# 1. Sign up at https://railway.app
# 2. Create new project → Add PostgreSQL
# 3. Get connection string from dashboard
# 4. Update Kubernetes secrets

kubectl create secret generic aria-postgres-secret \
  --from-literal=DATABASE_URL="postgresql://user:password@host:port/dbname" \
  -n aria
```

### **Option B: PlanetScale (Free MySQL)**

```bash
# 1. Sign up at https://planetscale.com
# 2. Create database → Get connection string
# 3. Update Kubernetes secrets

kubectl create secret generic aria-mysql-secret \
  --from-literal=MYSQL_URL="mysql://user:password@host:port/dbname?ssl-mode=REQUIRED" \
  -n aria
```

### **Option C: Local Database (Docker)**

```bash
# Use the included database manifests
kubectl apply -f k8s/databases/mysql.yaml
kubectl apply -f k8s/databases/redis.yaml
```

---

## 📋 **Phase 5: CI/CD Pipeline Setup**

### **GitLab CI/CD Configuration**

Your `.gitlab-ci.yml` is already configured for HTTPS-first deployment. To activate:

```bash
# 1. Ensure all environment variables are set in GitLab
# 2. Push code to trigger pipeline
git add .
git commit -m "Deploy ARIA with HTTPS-first architecture"
git push origin main

# 3. Monitor pipeline at: https://gitlab.com/your-username/aria-platform/-/pipelines
```

### **Pipeline Stages Explanation**

1. **Build**: Compiles Java services and Angular frontend
2. **Test**: Runs unit tests for Python services  
3. **Containerize**: Builds Docker images with HTTPS configuration
4. **Deploy**: Deploys to Kubernetes with HTTPS ingress
5. **Health Check**: Verifies all services are running with SSL

---

## 🌐 **Phase 6: Access Your Platform**

### **HTTPS URLs After Deployment**

```bash
# Main Application (replace with your domain)
https://aria.yourdomain.com

# API Endpoints
https://api.aria.yourdomain.com/adaptive/docs
https://api.aria.yourdomain.com/speech/docs  
https://api.aria.yourdomain.com/analytics/docs

# Health Checks
curl -k https://aria.yourdomain.com/health
curl -k https://api.aria.yourdomain.com/adaptive/health
```

### **Local Development Access**

```bash
# Add to /etc/hosts for local development
echo "127.0.0.1 aria.local api.aria.local" | sudo tee -a /etc/hosts

# Access locally
https://aria.local
https://api.aria.local/adaptive/docs
```

---

## 💰 **Cost Analysis: 100% Free Solution**

| Component | Service | Monthly Cost | Limitations |
|-----------|---------|--------------|-------------|
| **CI/CD** | GitLab Free | $0 | 400 minutes/month |
| **Container Registry** | GitLab | $0 | Unlimited private repos |
| **Kubernetes** | Kind (local) | $0 | Local development |
| **SSL Certificates** | Let's Encrypt | $0 | 90-day renewal |
| **CDN & DNS** | Cloudflare | $0 | Basic DDoS protection |
| **Database** | Railway/PlanetScale | $0 | 1GB storage limit |
| **Public Access** | ngrok/Cloudflare Tunnel | $0 | Connection limits |
| **Domain** | Freenom/DuckDNS | $0 | Limited TLDs |
| **TOTAL** | | **$0/month** | Suitable for development/testing |

---

## 🔧 **Troubleshooting HTTPS Issues**

### **Common SSL Problems**

```bash
# 1. Check certificate status
kubectl describe certificate aria-tls-secret -n aria

# 2. Check ingress configuration
kubectl describe ingress aria-https-ingress -n aria

# 3. Check cert-manager logs
kubectl logs -n cert-manager deployment/cert-manager

# 4. Force certificate renewal
kubectl delete certificate aria-tls-secret -n aria
kubectl apply -f k8s/ingress/https-ingress.yaml
```

### **Service Communication Issues**

```bash
# Test internal HTTPS communication
kubectl run test-pod --image=curlimages/curl -it --rm -- sh

# Inside pod:
curl -k https://user-management-service.aria.svc.cluster.local:8080/health
curl -k https://interview-orchestrator-service.aria.svc.cluster.local:8081/api/interview/health
```

---

## 🎯 **Production Readiness Checklist**

- [ ] All services communicate via HTTPS
- [ ] SSL certificates auto-renew
- [ ] Database backups configured
- [ ] Monitoring and logging set up
- [ ] Resource limits defined
- [ ] Security scanning enabled
- [ ] Load testing completed
- [ ] Documentation updated

---

## 🤝 **Support and Community**

- **GitLab Issues**: Report problems and get help
- **Documentation**: Keep this guide updated
- **Community**: Share improvements and optimizations

---

**🎉 Congratulations! Your ARIA platform is now deployed with enterprise-grade HTTPS security using 100% free and open-source tools!**

The platform will be accessible at `https://aria.yourdomain.com` with full SSL encryption, automated deployments, and professional-grade infrastructure - all at zero cost.
