# 🚀 ARIA Platform - Railway Migration Guide

## Migration from GitLab to Railway

This guide will help you migrate your ARIA platform from GitLab CI/CD to Railway for deployment.

---

## 📋 **Prerequisites**

### 1. Railway Account Setup
```bash
# Sign up at https://railway.app
# GitHub account recommended for easy integration
```

### 2. Install Railway CLI
```bash
# Using npm (recommended)
npm install -g @railway/cli

# Using curl (Linux/macOS)
curl -fsSL https://railway.app/install.sh | sh

# Verify installation
railway --version
```

### 3. Prepare Your Repository
```bash
# Ensure your code is in a Git repository
git status

# Push latest changes
git add .
git commit -m "Prepare for Railway migration"
git push origin main
```

---

## 🚀 **Step-by-Step Migration Process**

### Step 1: Run the Automated Deployment Script

```bash
# Make the script executable (if not already done)
chmod +x deploy-railway.sh

# Run the deployment script
./deploy-railway.sh
```

The script will:
- ✅ Check Railway CLI installation
- ✅ Authenticate with Railway
- ✅ Create or connect to a Railway project
- ✅ Set up MySQL and Redis databases
- ✅ Deploy all 11 microservices
- ✅ Configure basic environment variables

### Step 2: Manual Configuration (After Script)

#### 2.1 Configure Database Connection Strings

Railway will provide these automatically, but verify in your dashboard:

```bash
# Check current variables
railway variables

# Database URLs will be auto-injected as:
# DATABASE_URL=mysql://user:pass@host:port/db
# REDIS_URL=redis://user:pass@host:port
```

#### 2.2 Set Application-Specific Environment Variables

```bash
# Set JWT secret
railway variables set JWT_SECRET="your-super-secure-jwt-secret-key-here"

# Set CORS origins (use your Railway frontend URL)
railway variables set CORS_ALLOWED_ORIGINS="https://your-frontend-service.up.railway.app"

# Set Spring profile
railway variables set SPRING_PROFILES_ACTIVE="railway"
```

#### 2.3 Configure Service-to-Service Communication

Railway automatically provides internal DNS for services. Update if needed:

```bash
railway variables set USER_MANAGEMENT_URL="https://user-management-production.up.railway.app"
railway variables set SPEECH_SERVICE_URL="https://speech-service-production.up.railway.app"
# ... (Railway will auto-inject these)
```

### Step 3: Verify Deployment

```bash
# Check deployment status
railway status

# View logs for all services
railway logs

# View logs for specific service
railway logs --service frontend
railway logs --service user-management
```

### Step 4: Set Up Custom Domains (Optional)

```bash
# Add custom domain to your frontend
railway domain add yourdomain.com

# Configure DNS records as instructed
# Usually a CNAME pointing to your-service.up.railway.app
```

---

## 🔧 **Service Configuration Details**

### Frontend Service (Angular)
```yaml
# Railway auto-detects from frontend/Dockerfile
# Serves on port 80 internally
# Maps to Railway-provided HTTPS URL
```

### Backend Services (Spring Boot)
```yaml
# user-management: Port 8080
# interview-orchestrator: Port 8081
# Each gets its own Railway service URL
```

### AI Services (FastAPI)
```yaml
# adaptive-engine: Port 8001
# speech-service: Port 8002  
# ai-analytics: Port 8003
# mozilla-tts: Port 8004
# job-analyzer: Port 8005
# ai-avatar: Port 8006
# voice-synthesis: Port 8007
# voice-isolation: Port 8008
```

### Database Services
```yaml
# MySQL: Auto-managed by Railway
# Redis: Auto-managed by Railway
# Connection strings injected as env vars
```

---

## 📊 **Environment Variables Reference**

### Required Variables (Set these manually)
```bash
JWT_SECRET=your-super-secure-jwt-secret-key-here
CORS_ALLOWED_ORIGINS=https://your-frontend.up.railway.app
```

### Auto-Injected by Railway
```bash
DATABASE_URL=mysql://...
REDIS_URL=redis://...
PORT=8080 (or assigned port)
```

### Optional Variables
```bash
# Email configuration
SMTP_HOST=smtp.gmail.com
SMTP_USER=your-email@gmail.com
SMTP_PASSWORD=your-app-password

# AI service keys (if needed)
OPENAI_API_KEY=your-key-here
HUGGINGFACE_TOKEN=your-token-here
```

---

## 🔍 **Monitoring & Debugging**

### View Service Status
```bash
railway status
```

### Check Service Logs
```bash
# All services
railway logs --tail

# Specific service
railway logs --service adaptive-engine
railway logs --service frontend
```

### Monitor Resource Usage
```bash
# Open Railway dashboard
railway open
```

### Health Check Endpoints
```bash
# Test your services (replace URLs with your actual Railway URLs)
curl https://user-management-production.up.railway.app/actuator/health
curl https://adaptive-engine-production.up.railway.app/health
curl https://frontend-production.up.railway.app/
```

---

## 🆘 **Troubleshooting Common Issues**

### Issue 1: Service Won't Start
```bash
# Check logs for error details
railway logs --service problematic-service

# Common fixes:
# - Verify environment variables
# - Check database connectivity
# - Ensure proper port configuration
```

### Issue 2: Database Connection Issues
```bash
# Verify database plugins are added
railway plugin list

# Check connection strings
railway variables | grep DATABASE_URL
railway variables | grep REDIS_URL

# Restart services
railway service restart user-management
```

### Issue 3: Service Communication Issues
```bash
# Check internal service URLs
railway variables | grep _URL

# Verify network connectivity between services
# Railway provides automatic service discovery
```

### Issue 4: Frontend Can't Connect to Backend
```bash
# Update CORS settings
railway variables set CORS_ALLOWED_ORIGINS="https://your-frontend.up.railway.app"

# Check API endpoint configurations in frontend
# Update environment.prod.ts if needed
```

---

## 💰 **Cost Optimization**

### Railway Pricing Tiers
- **Hobby Plan**: $5/month per service (limited resources)
- **Pro Plan**: Pay-per-usage (recommended for production)

### Optimization Tips
```bash
# Scale down unused services
railway service scale --replicas 0 voice-isolation

# Monitor resource usage in dashboard
railway open

# Use environment variables to disable features you don't need
railway variables set ENABLE_ADVANCED_ANALYTICS=false
```

---

## 🔄 **CI/CD with Railway**

### Automatic Deployments
Railway automatically deploys on Git pushes to your main branch.

### Manual Deployments
```bash
# Deploy latest changes
railway up

# Deploy specific service
railway up --service frontend
```

### GitHub Integration
1. Connect your GitHub repository in Railway dashboard
2. Configure automatic deployments on push
3. Set up branch-based deployments

---

## 📈 **Production Checklist**

### Before Going Live
- [ ] All services deployed and healthy
- [ ] Environment variables configured
- [ ] Database connections working
- [ ] Custom domains set up (optional)
- [ ] SSL certificates configured (automatic with Railway)
- [ ] Monitoring set up
- [ ] Backup strategy in place

### Performance Optimization
- [ ] Enable Redis caching
- [ ] Configure CDN for static assets (Railway has built-in CDN)
- [ ] Set up proper logging levels
- [ ] Configure health checks
- [ ] Set up alerts for service failures

### Security Checklist
- [ ] Strong JWT secrets
- [ ] Proper CORS configuration
- [ ] Database credentials secured
- [ ] API keys properly set as environment variables
- [ ] No secrets in code repository

---

## 🎯 **Next Steps After Migration**

1. **Test Everything**: Thoroughly test all ARIA features
2. **Monitor Performance**: Watch logs and metrics for the first few days
3. **Scale as Needed**: Adjust service resources based on usage
4. **Set Up Alerts**: Configure monitoring for critical services
5. **Documentation**: Update your team docs with new Railway URLs

---

## 📞 **Support & Resources**

### Railway Support
- **Documentation**: https://docs.railway.app
- **Discord Community**: https://discord.gg/railway
- **GitHub Issues**: https://github.com/railwayapp/issues

### ARIA Platform Support
- **This Repository**: Create issues for deployment problems
- **Documentation**: Check README.md for application-specific issues

---

## 🎉 **Success!**

Your ARIA platform should now be running on Railway! 

**Your services will be available at URLs like:**
- Frontend: `https://frontend-production.up.railway.app`
- User Management: `https://user-management-production.up.railway.app`
- AI Services: `https://adaptive-engine-production.up.railway.app`

**Test your deployment:**
1. Open the frontend URL in your browser
2. Try registering a new recruiter account
3. Schedule a test interview
4. Verify all microservices are communicating

---

**🚀 Happy deploying with Railway!**
