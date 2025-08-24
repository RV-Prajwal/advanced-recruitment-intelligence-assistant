# 🚀 Railway Quick Commands Reference

## Essential Railway Commands for ARIA Platform

### Authentication & Setup
```bash
railway login                    # Login to Railway
railway whoami                  # Check current user
railway logout                  # Logout from Railway
```

### Project Management
```bash
railway project new <name>      # Create new project
railway project list           # List all projects
railway project connect <id>   # Connect to existing project
railway project delete         # Delete current project
```

### Deployment
```bash
railway up                     # Deploy all services
railway up --service <name>    # Deploy specific service
railway up --detach           # Deploy in background
railway up --json             # Deploy with JSON output
```

### Environment Variables
```bash
railway variables              # List all variables
railway variables set KEY=value  # Set variable
railway variables delete KEY  # Delete variable
railway variables get KEY     # Get specific variable
```

### Service Management
```bash
railway status                 # Check service status
railway services              # List all services
railway service restart <name> # Restart specific service
railway service scale --replicas=2 # Scale service
```

### Database Management
```bash
railway plugin add mysql      # Add MySQL database
railway plugin add redis      # Add Redis database
railway plugin list          # List all plugins
railway plugin delete <id>   # Delete plugin
```

### Logs & Monitoring
```bash
railway logs                  # View all service logs
railway logs --service <name> # View specific service logs
railway logs --tail          # Follow logs in real-time
railway logs --since 1h      # Logs from last hour
```

### Domain Management
```bash
railway domain               # List domains
railway domain add <domain> # Add custom domain
railway domain delete <domain> # Delete domain
```

### Utility Commands
```bash
railway open                 # Open project in browser
railway help                 # Show help
railway version              # Show CLI version
railway completion           # Generate shell completions
```

### ARIA-Specific Commands
```bash
# Deploy ARIA platform
./deploy-railway.sh

# Check ARIA services status
railway status

# View logs for specific ARIA services
railway logs --service frontend
railway logs --service user-management
railway logs --service adaptive-engine

# Set ARIA environment variables
railway variables set JWT_SECRET="your-secret"
railway variables set CORS_ALLOWED_ORIGINS="https://your-domain.com"
```

### Troubleshooting Commands
```bash
railway logs --service <failing-service> # Debug failing service
railway service restart <service>        # Restart problematic service
railway variables | grep DATABASE        # Check database connection
railway plugin list                      # Verify database plugins
```

---

**💡 Pro Tips:**
- Use `railway open` to quickly access the web dashboard
- Set up shell completions for faster command typing
- Use `--json` flag for scripting and automation
- Keep sensitive variables (JWT_SECRET, API keys) in Railway dashboard, not in code

---

**🚀 Ready to deploy? Run:**
```bash
./deploy-railway.sh
```
