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
- `docker-compose run test rails spec` - Run all RSpec tests
- `docker-compose run test rails spec spec/specific_file_spec.rb` - Run specific test file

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

## Test-Driven Development (TDD) Workflow

**ALWAYS follow this TDD process for all new features and changes:**

1. **Write the test first**: Start by writing an RSpec test that covers all the different cases and scenarios for the feature you're implementing
2. **Watch it fail**: Run the test to confirm it fails (red phase)
3. **Implement the minimum code**: Write just enough code to make the test pass (green phase)
4. **Refactor if needed**: Clean up the code while keeping tests green
5. **Verify**: Double-check that both the test and the implementation do exactly what was requested

This ensures we build exactly what's needed, with proper test coverage, and reduces bugs in production.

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

### Primary Keys
All models use nanoid primary keys (8-character alphanumeric strings) instead of auto-incrementing integers:
- Generated using PostgreSQL `nanoid_short()` function
- Example: `jnxRaudx`, `vePHhmjo`
- ApplicationRecord automatically handles nanoid generation on create
- Foreign key columns use `character(8)` type to match nanoid primary keys

## Admin Users

Admin users have access to additional functionality:
- Admin dashboard at `/admin` with system statistics
- Background jobs monitoring at `/jobs` (Mission Control Jobs)
- Admin badge in their user dashboard
- To make a user admin: `User.find_by(username: 'username').update!(admin: true)`
