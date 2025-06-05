# Agent Instructions

## Development Workflow

The user will run the Rails server manually in another tab using `docker-compose up`. When I need the user to do something (like check the browser, restart services, etc.), I should ask them to do it.

I can run Rails command line operations myself for testing, code compilation checks, and app boot verification.

## Development Approach

For initial development, we're keeping things simple:
- Use basic HTML pages with minimal styling
- No complicated or real CSS for now
- Focus on functionality first, polish UI/styling later

## Commands

### Development
- `docker-compose up` - Start all services (user runs this manually)
- `docker-compose up web` - Start just the Rails app (user runs this manually)
- `docker-compose up db` - Start just the database
- `docker-compose run web bin/rails console` - Rails console
- `docker-compose run web bin/rails generate` - Generate Rails files

### Testing
- `docker-compose run test` - Run all tests
- `docker-compose run test bin/rspec` - Run RSpec tests
- `docker-compose run test bin/rails test` - Run Rails tests

### Database
- `docker-compose run web bin/rails db:create` - Create databases
- `docker-compose run web bin/rails db:migrate` - Run migrations
- `docker-compose run web bin/rails db:seed` - Seed database

## Project Structure

This is a Ruby on Rails API application with:
- PostgreSQL database
- Docker containerization
- RSpec for testing
- Test-driven development approach

## Database Configuration

- Development: `pyramid_scheme_v2_development`
- Test: `pyramid_scheme_v2_test`
- Username: `postgres`
- Password: `password`
- Host: `db` (in Docker)
