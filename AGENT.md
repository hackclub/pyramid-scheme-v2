# Agent Instructions

## Development Workflow

The user will run the Rails server manually in another tab using `docker-compose up`. When I need the user to do something (like check the browser, restart services, etc.), I should ask them to do it.

I can run Rails command line operations myself for testing, code compilation checks, and app boot verification.

## Styling

The application uses Tailwind CSS v4 for styling:
- Run `docker-compose run web bin/rails tailwindcss:build` to compile Tailwind styles
- Tailwind configuration is in `app/assets/tailwind/application.css`
- All pages have been styled with modern, responsive design

## Commands

### Development
- `docker-compose up` - Start all services (user runs this manually)
- `docker-compose up web` - Start just the Rails app (user runs this manually)
- `docker-compose up db` - Start just the database
- `docker-compose run web bin/rails console` - Rails console
- `docker-compose run web bin/rails generate` - Generate Rails files

### Git Best Practices
- **NEVER use `git add .`** - Multiple agents may be working in the codebase
- **ALWAYS add specific files** that you have edited: `git add app/models/user.rb config/routes.rb`
- This prevents committing incomplete work from other agents

### Testing
- `docker-compose run test` - Run all tests
- `docker-compose run test bin/rspec` - Run RSpec tests
- `docker-compose run test bin/rails test` - Run Rails tests

### Database
- `docker-compose run web bin/rails db:create` - Create databases
- `docker-compose run web bin/rails db:migrate` - Run migrations
- `docker-compose run web bin/rails db:seed` - Seed database

## Project Structure

This is a Ruby on Rails application with:
- PostgreSQL database
- Docker containerization
- RSpec for testing
- Test-driven development approach
- Stimulus for JavaScript management
- Turbo Rails for enhanced interactivity

## JavaScript & Frontend

- **Stimulus**: Properly configured for JavaScript controllers
- **Turbo Rails**: For dynamic page updates
- **Import Maps**: Used for JavaScript module management
- JavaScript controllers are in `app/javascript/controllers/`
- Main application JS file: `app/javascript/application.js`
- Stimulus controllers auto-loaded from controllers directory

## Database Configuration

- Development: `pyramid_scheme_v2_development`
- Test: `pyramid_scheme_v2_test`
- Username: `postgres`
- Password: `password`
- Host: `db` (in Docker)

## Admin Users

Admin users have access to additional functionality:
- Admin dashboard at `/admin` with system statistics
- Background jobs monitoring at `/jobs` (Mission Control Jobs)
- Admin badge in their user dashboard
- To make a user admin: `User.find_by(username: 'username').update!(admin: true)`
