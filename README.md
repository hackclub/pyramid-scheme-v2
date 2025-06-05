# Pyramid Scheme V2

A Rails application for managing pyramid schemes with GitHub OAuth authentication.

## Setup

1. Copy the environment template:
   ```bash
   cp .env.example .env
   ```

2. Configure your GitHub OAuth app:
   - Go to https://github.com/settings/applications/new
   - Set Authorization callback URL to: `http://localhost:3000/auth/github/callback`
   - Add your client ID and secret to `.env`

3. Start the application:
   ```bash
   docker-compose up
   ```

4. Create and migrate the database:
   ```bash
   docker-compose run web bin/rails db:create db:migrate
   ```

## Environment Variables

See `.env.example` for required environment variables and their descriptions.

## Job Monitoring

Background job monitoring is available at `/jobs` using Mission Control - Jobs. Set the `MISSION_CONTROL_USERNAME` and `MISSION_CONTROL_PASSWORD` environment variables to access the dashboard.
