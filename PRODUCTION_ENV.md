# Production Environment Variables

## Required Database Configuration

```bash
# Database Connection
DATABASE_HOST=your-postgres-host.com
DATABASE_PORT=5432
DATABASE_NAME=pyramid_scheme_production  # Base name, suffixes added automatically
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
- `pyramid_scheme_production` (main app data)
- `pyramid_scheme_production_cache` (Rails cache)
- `pyramid_scheme_production_queue` (background jobs)
- `pyramid_scheme_production_cable` (websockets)

## Docker Deployment

With Docker, Rails handles database setup automatically when you run:
```bash
bin/rails db:create db:migrate RAILS_ENV=production
```
