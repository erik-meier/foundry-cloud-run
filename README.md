# Foundry VTT on Google Cloud Run

Docker container for running Foundry VTT on Google Cloud Run with persistent storage and automatic deployment.

## Features

- 🐳 Docker-based deployment optimized for Cloud Run
- 🔄 Automatic Foundry VTT installation and updates
- 💾 Persistent storage using Google Cloud Storage
- 🔒 Secure secret management with Google Secret Manager
- 🚀 CI/CD pipeline with Google Cloud Build
- 📊 Health checks and monitoring
- ⚡ WebSocket support for real-time gameplay
- 🌐 HTTPS with custom domain support

## Prerequisites

- Google Cloud Platform account with billing enabled
- Foundry VTT license and account credentials
- `gcloud` CLI installed and configured
- Docker installed (for local testing)
- Basic knowledge of GCP services

## Quick Start

### 1. Clone the Repository

```bash
git clone <your-repo-url>
cd foundry-cloud-run
```

### 2. Set Up Environment Variables

Copy the example environment file and fill in your values:

```bash
cp .env.example .env
```

Edit `.env` with your Foundry credentials and GCP settings:
- `FOUNDRY_LICENSE_KEY` - Your Foundry VTT license key
- `FOUNDRY_USERNAME` - Your Foundry account username
- `FOUNDRY_PASSWORD` - Your Foundry account password
- `FOUNDRY_ADMIN_KEY` - Admin password for your Foundry instance
- `GCS_BUCKET_NAME` - GCS bucket for persistent data
- `GCP_PROJECT_ID` - Your GCP project ID

### 3. Local Testing (Optional)

Test the container locally before deploying to Cloud Run:

```bash
# Build the Docker image
docker-compose build

# Run locally
docker-compose up
```

Access Foundry at `http://localhost:30000`

### 4. Deploy to Google Cloud Run

See the [Deployment Guide](#deployment-guide) below for detailed instructions.

## Project Structure

```
foundry-cloud-run/
├── Dockerfile              # Container definition
├── docker-compose.yml      # Local development configuration
├── entrypoint.sh          # Startup script for Foundry installation
├── healthcheck.sh         # Container health check script
├── cloudbuild.yaml        # Google Cloud Build configuration
├── service.yaml           # Cloud Run service definition
├── .env.example           # Environment variable template
├── .dockerignore          # Docker build exclusions
├── .gcloudignore          # GCP deployment exclusions
├── .gitignore             # Git exclusions
└── README.md              # This file
```

## Deployment Guide

### Step 1: Set Up Google Cloud Project

1. Create a new GCP project or select an existing one:
   ```bash
   gcloud config set project YOUR_PROJECT_ID
   ```

2. Enable required APIs:
   ```bash
   gcloud services enable \
     cloudbuild.googleapis.com \
     run.googleapis.com \
     containerregistry.googleapis.com \
     secretmanager.googleapis.com \
     storage-api.googleapis.com
   ```

### Step 2: Create Storage Resources

1. Create a GCS bucket for persistent Foundry data:
   ```bash
   gsutil mb -l us-central1 gs://YOUR_BUCKET_NAME
   ```

2. Set appropriate permissions:
   ```bash
   gsutil iam ch serviceAccount:YOUR_PROJECT_NUMBER-compute@developer.gserviceaccount.com:objectAdmin gs://YOUR_BUCKET_NAME
   ```

### Step 3: Store Secrets in Secret Manager

Create secrets for sensitive configuration:

```bash
# Foundry license key
echo -n "your-license-key" | gcloud secrets create foundry-license-key --data-file=-

# Foundry username
echo -n "your-username" | gcloud secrets create foundry-username --data-file=-

# Foundry password
echo -n "your-password" | gcloud secrets create foundry-password --data-file=-

# Foundry admin key
echo -n "your-admin-key" | gcloud secrets create foundry-admin-key --data-file=-

# GCS bucket name
echo -n "your-bucket-name" | gcloud secrets create gcs-bucket-name --data-file=-

# GCP project ID
echo -n "your-project-id" | gcloud secrets create gcp-project-id --data-file=-

# Foundry hostname (will be your Cloud Run URL)
echo -n "foundry-vtt-xyz.a.run.app" | gcloud secrets create foundry-hostname --data-file=-
```

Grant the Cloud Run service account access to secrets:

```bash
gcloud secrets add-iam-policy-binding foundry-license-key \
  --member="serviceAccount:YOUR_PROJECT_NUMBER-compute@developer.gserviceaccount.com" \
  --role="roles/secretmanager.secretAccessor"

# Repeat for each secret
```

### Step 4: Create Service Account

Create a dedicated service account for Cloud Run:

```bash
# Create service account
gcloud iam service-accounts create foundry-vtt-service-account \
  --display-name="Foundry VTT Service Account"

# Grant necessary permissions
gcloud projects add-iam-policy-binding YOUR_PROJECT_ID \
  --member="serviceAccount:foundry-vtt-service-account@YOUR_PROJECT_ID.iam.gserviceaccount.com" \
  --role="roles/storage.objectAdmin"

gcloud projects add-iam-policy-binding YOUR_PROJECT_ID \
  --member="serviceAccount:foundry-vtt-service-account@YOUR_PROJECT_ID.iam.gserviceaccount.com" \
  --role="roles/secretmanager.secretAccessor"
```

### Step 5: Build and Deploy with Cloud Build

#### Option A: Using Cloud Build Triggers (Recommended)

1. Connect your repository to Cloud Build:
   ```bash
   gcloud builds triggers create github \
     --repo-name=foundry-cloud-run \
     --repo-owner=YOUR_GITHUB_USERNAME \
     --branch-pattern="^main$" \
     --build-config=cloudbuild.yaml
   ```

2. Push changes to trigger automatic deployment:
   ```bash
   git push origin main
   ```

#### Option B: Manual Build and Deploy

1. Build the container using Cloud Build:
   ```bash
   gcloud builds submit --config cloudbuild.yaml \
     --substitutions=_REGION=us-central1,_MEMORY=2Gi,_CPU=2,_MIN_INSTANCES=0,_MAX_INSTANCES=3
   ```

2. The `cloudbuild.yaml` file will:
   - Build the Docker image
   - Push it to Google Container Registry
   - Deploy to Cloud Run with proper configuration

### Step 6: Configure Custom Domain (Optional)

1. Map a custom domain to your Cloud Run service:
   ```bash
   gcloud run domain-mappings create \
     --service=foundry-vtt \
     --domain=foundry.yourdomain.com \
     --region=us-central1
   ```

2. Update your DNS with the provided records

3. Update the `foundry-hostname` secret with your custom domain:
   ```bash
   echo -n "foundry.yourdomain.com" | gcloud secrets versions add foundry-hostname --data-file=-
   ```

### Step 7: Access Your Foundry Instance

1. Get your Cloud Run service URL:
   ```bash
   gcloud run services describe foundry-vtt --region=us-central1 --format='value(status.url)'
   ```

2. Open the URL in your browser
3. Use your `FOUNDRY_ADMIN_KEY` to access admin features

## Build Steps and Scripts

### Build Process

The build and deployment process is automated through Google Cloud Build (`cloudbuild.yaml`):

1. **Build Image** - Builds the Docker image from the Dockerfile
2. **Push to Registry** - Pushes the image to Google Container Registry
3. **Deploy to Cloud Run** - Deploys the image with proper configuration

### Scripts

#### `entrypoint.sh`

The main entrypoint script handles:
- Checking for existing Foundry installation
- Downloading and installing Foundry VTT (if needed)
- Configuring Foundry with environment variables
- Setting up data directories
- Starting the Foundry server

Key functions:
- `install_foundry()` - Downloads and installs Foundry VTT
- `setup_gcs()` - Configures GCS integration (placeholder for custom implementation)
- `configure_foundry()` - Creates configuration files and sets up directories
- `start_foundry()` - Launches the Foundry VTT server

#### `healthcheck.sh`

Health check script that:
- Verifies Foundry is responding on the configured port
- Returns appropriate exit codes for Docker/Cloud Run health monitoring
- Accepts 2xx, 3xx, or 401 (protected) responses as healthy

### Customizing the Build

You can customize build parameters in `cloudbuild.yaml`:

```yaml
substitutions:
  _REGION: 'us-central1'        # Cloud Run region
  _MEMORY: '2Gi'                 # Memory allocation
  _CPU: '2'                      # CPU count
  _MIN_INSTANCES: '0'            # Minimum instances (0 = scale to zero)
  _MAX_INSTANCES: '3'            # Maximum instances
  _CONCURRENCY: '80'             # Requests per instance
```

Override during manual builds:

```bash
gcloud builds submit --config cloudbuild.yaml \
  --substitutions=_REGION=us-west1,_MEMORY=4Gi,_CPU=4,_MIN_INSTANCES=1
```

## Configuration

### Environment Variables

| Variable | Required | Description | Default |
|----------|----------|-------------|---------|
| `FOUNDRY_LICENSE_KEY` | Yes | Your Foundry VTT license key | - |
| `FOUNDRY_USERNAME` | Yes* | Foundry account username | - |
| `FOUNDRY_PASSWORD` | Yes* | Foundry account password | - |
| `FOUNDRY_ADMIN_KEY` | Yes | Admin password for Foundry | - |
| `FOUNDRY_HOSTNAME` | Yes | Public hostname for Foundry | - |
| `FOUNDRY_PORT` | No | Port for Foundry to listen on | `8080` |
| `FOUNDRY_PROXY_SSL` | No | Whether SSL is terminated upstream | `false` |
| `FOUNDRY_PROXY_PORT` | No | Upstream proxy port | - |
| `FOUNDRY_VERSION` | No | Specific Foundry version to install | latest |
| `GCS_BUCKET_NAME` | Yes** | GCS bucket for persistent storage | - |
| `GCP_PROJECT_ID` | Yes | Your GCP project ID | - |

\* Required for initial installation  
\** Required for Cloud Run deployment

### Resource Allocation

Default Cloud Run configuration:
- **Memory**: 2 GiB
- **CPU**: 2 vCPUs
- **Min Instances**: 0 (scale to zero)
- **Max Instances**: 3
- **Timeout**: 3600 seconds (1 hour)
- **Concurrency**: 80 requests per instance

Adjust based on your needs:
- **Small games (1-4 players)**: 1 CPU, 1 GiB memory
- **Medium games (5-8 players)**: 2 CPUs, 2 GiB memory
- **Large games (9+ players)**: 4 CPUs, 4 GiB memory

### Cost Optimization

To minimize costs:

1. **Scale to Zero**: Set `_MIN_INSTANCES=0` to allow the service to scale down when not in use
2. **Use Minimum Resources**: Start with lower CPU/memory and scale up if needed
3. **Schedule Shutdowns**: Use Cloud Scheduler to stop the service during inactive hours
4. **Monitor Usage**: Use GCP monitoring to track actual resource usage

## Troubleshooting

### Container won't start

1. Check Cloud Run logs:
   ```bash
   gcloud run services logs read foundry-vtt --region=us-central1
   ```

2. Verify secrets are accessible:
   ```bash
   gcloud secrets versions access latest --secret=foundry-license-key
   ```

3. Test locally with Docker Compose:
   ```bash
   docker-compose up
   ```

### Foundry downloads slowly

The first startup downloads Foundry VTT, which can take several minutes. Subsequent starts are faster.

### WebSocket connection issues

1. Ensure your `FOUNDRY_HOSTNAME` is set correctly
2. Verify `FOUNDRY_PROXY_SSL` is `true` for HTTPS
3. Check that Cloud Run allows WebSocket connections (enabled by default)

### Data not persisting

If using GCS for persistence, you'll need to implement a syncing mechanism:
- Mount the GCS bucket using Cloud Storage FUSE
- Or implement periodic sync in `entrypoint.sh`
- Or use a sidecar container for continuous syncing

### Permission errors

Ensure the service account has:
- `roles/storage.objectAdmin` for GCS access
- `roles/secretmanager.secretAccessor` for secrets
- `roles/run.invoker` for Cloud Run (if authentication is enabled)

## Advanced Configuration

### Using Cloud Storage FUSE

For better GCS integration, consider mounting the bucket with Cloud Storage FUSE:

1. Update `Dockerfile` to include gcsfuse
2. Modify `entrypoint.sh` to mount the bucket
3. Configure appropriate permissions

### Custom Domain with SSL

1. Set up Cloud Run domain mapping
2. Update DNS records
3. SSL is handled automatically by Cloud Run

### Monitoring and Alerts

Set up monitoring:

```bash
# Create uptime check
gcloud monitoring uptime create foundry-uptime \
  --resource-type=uptime-url \
  --host=YOUR_CLOUD_RUN_URL

# Create alert policy for downtime
gcloud alpha monitoring policies create \
  --notification-channels=YOUR_NOTIFICATION_CHANNEL \
  --display-name="Foundry VTT Downtime" \
  --condition-display-name="Uptime check failed" \
  --condition-threshold-value=1
```

## Security Considerations

- 🔒 Never commit `.env` or credentials to Git
- 🔐 Use Secret Manager for all sensitive data
- 🛡️ Enable Cloud Armor for DDoS protection (if needed)
- 👥 Use IAM to control access to GCP resources
- 🔍 Enable audit logging for compliance
- 🚪 Consider using Identity-Aware Proxy for authentication

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Acknowledgments

- [Foundry VTT](https://foundryvtt.com/) - The amazing virtual tabletop platform
- [Google Cloud Run](https://cloud.google.com/run) - Serverless container platform

## Support

For issues and questions:
- Check the [Troubleshooting](#troubleshooting) section
- Open an issue on GitHub
- Consult the [Foundry VTT documentation](https://foundryvtt.com/article/installation/)
- Review [Cloud Run documentation](https://cloud.google.com/run/docs)

## Disclaimer

This project is not officially affiliated with or endorsed by Foundry Gaming LLC. Foundry VTT is a trademark of Foundry Gaming LLC.
