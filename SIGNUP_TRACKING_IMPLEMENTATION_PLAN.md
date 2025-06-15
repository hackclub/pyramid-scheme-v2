# Sign-up Tracking Implementation Plan

## Overview
Add the ability to track sign-ups by querying an external warehouse DB hourly to check for new sign-ups and qualified sign-ups. Send summary emails to referrers via Loops SMTP.

## Database Schema Changes

### Campaigns Table
Add two new fields:
- `loops_ref_code_field` (string) - Column name from loops.audience for ref code
- `loops_qualified_signup_field` (string) - Column name from loops.audience for qualified sign-up

### ReferredSignUps Table
Create new table with:
- `email` (string) - Email of the referred user
- `campaign_id` (references campaigns) - Which campaign this refers to
- `referrer_id` (references users) - The person who referred this signup
- `loops_data` (jsonb) - Stores field_name -> current_value mappings from loops.audience
- `signup_detected_at` (datetime, nullable) - When we first detected this signup
- `qualified_detected_at` (datetime, nullable) - When we detected this signup became qualified
- `new_signup_notified_at` (datetime, nullable) - When we notified referrer of new signup
- `qualified_signup_notified_at` (datetime, nullable) - When we notified referrer of qualification
- `created_at`, `updated_at`

## External DB Integration

### LoopsAudience Model
- Configure separate database connection for warehouse postgres
- Create `LoopsAudience` model that connects to `loops.audience` table
- Add class method to fetch available column names for admin dropdowns

### Database Configuration
- Add warehouse database configuration to database.yml
- Configure separate connection for external queries

## Background Job System

### SignupTrackingJob
Runs hourly and:
1. Queries `LoopsAudience` using campaign field mappings
2. Matches ref codes to existing users in our system
3. Creates/updates `ReferredSignUp` records with current loops_data
4. Sets `signup_detected_at` and `qualified_detected_at` timestamps appropriately
5. Sends summary emails for batches of new/qualified sign-ups that haven't been notified

### Job Scheduling
- Configure to run hourly via cron or background job scheduler

## Loops SMTP Integration

### Action Mailer Configuration
- Configure Action Mailer with Loops SMTP settings
- Use API key from Loops account

### Summary Mailers
Create two mailers:
- `ReferralMailer.new_signup_summary` - Groups multiple new sign-ups into 1 email per referrer
- `ReferralMailer.qualified_signup_summary` - Groups multiple qualified sign-ups into 1 email per referrer

### Email Templates
- Use JSON payload format in `.text.erb` views
- Include arrays of sign-up data for batch processing
- Reference transactionalId from Loops dashboard

## Admin Interface Enhancements

### Campaign Form
- Add searchable dropdown fields for loops field selection
- Dropdown options populated by querying LoopsAudience schema
- Validate selected fields exist in external schema before saving

### Field Validation
- Ensure selected field names actually exist in loops.audience table
- Provide helpful error messages for invalid selections

## User Dashboard

### My Referrals Section
- Add section showing user's referred_sign_ups
- Display email, signup status, qualification status
- Show referral stats and progress

## Models & Services

### Models
- `ReferredSignUp` - Core model with all tracking fields and relationships
- `LoopsAudience` - External model for warehouse DB queries
- Enhanced `Campaign` model with new loops field attributes

### Services
- `SignupTrackingService` - Core business logic for processing sign-ups
- `WarehouseDbService` - Handles external database connections and queries

## Implementation Steps

1. **Database Setup**
   - Add migrations for campaign fields
   - Create referred_sign_ups table
   - Configure external database connection

2. **External Models**
   - Create LoopsAudience model
   - Test external DB connectivity

3. **Core Models & Relationships**
   - Create ReferredSignUp model
   - Add relationships and validations
   - Update Campaign model

4. **Background Job**
   - Implement SignupTrackingJob
   - Add job scheduling configuration

5. **Loops SMTP Integration**
   - Configure Action Mailer
   - Create ReferralMailer with summary methods
   - Create email templates

6. **Admin Interface**
   - Add dropdown fields to campaign form
   - Implement field validation

7. **User Dashboard**
   - Add referrals section
   - Display referral statistics

8. **Testing**
   - Write comprehensive tests for all components
   - Test external DB integration
   - Test email delivery

## Configuration Requirements

- Warehouse database connection details
- Loops SMTP API key
- Loops transactional email template IDs
- Job scheduling configuration
