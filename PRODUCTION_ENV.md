# Production Environment Variables

## Required Database Configuration

```bash
# Database Connection
DATABASE_HOST=your-postgres-host.com
DATABASE_PORT=5432
DATABASE_USERNAME=your_db_user
DATABASE_PASSWORD=your_secure_password
```

## Rails Configuration

```bash
# Rails Environment
RAILS_ENV=production
RAILS_MASTER_KEY=your_master_key_from_credentials
SECRET_KEY_BASE=your_long_random_secret

# Connection Pool
RAILS_MAX_THREADS=5
```

## Hetzner Object Storage (S3 Compatible)

```bash
# Hetzner Object Storage credentials
AWS_ACCESS_KEY_ID=your_hetzner_access_key
AWS_SECRET_ACCESS_KEY=your_hetzner_secret_key
AWS_REGION=eu-central
AWS_BUCKET=your-bucket-name
AWS_ENDPOINT=https://your-project.hetzner.eu-central.objects.s3.cloud
```

## Application Specific

```bash
# Geocoding Service
GEOCODER_API_KEY=your_geocoder_api_key

# Base URL for referral links
BASE_REFERRAL_URL=https://your-domain.com

# OAuth (if using GitHub auth)
GITHUB_CLIENT_ID=your_github_client_id
GITHUB_CLIENT_SECRET=your_github_client_secret
```

## Database Setup

Rails will automatically create these databases during deployment:
- `app_production` (main app data)
- `app_production_cache` (Rails cache)
- `app_production_queue` (background jobs)
- `app_production_cable` (websockets)

## Docker Deployment

With Docker, Rails handles database setup automatically when you run:
```bash
bin/rails db:create db:migrate RAILS_ENV=production
```
