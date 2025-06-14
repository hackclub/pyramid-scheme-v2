# Campaign System Implementation Plan

## Overview
Transform the current single-purpose referral system into a multi-campaign platform where Hack Club can run different branded referral programs (e.g., Athena Award, Coding Challenge, etc.).

## Current System
- Users create physical posters with QR codes
- QR codes redirect to a single referral flow
- Tickets earned from referrals
- Prizes redeemable with tickets
- Admin approval for posters and ticket transactions

## Target System
- Multiple active campaigns (e.g., Athena Award, Coding Challenge)
- Campaign-specific poster templates with admin-configurable QR positioning
- Campaign-specific ticket earning and prize filtering
- QR codes redirect to campaign-specific signup URLs
- Backward compatibility with existing data

## Database Schema Changes

### New Models

#### Campaign
```ruby
# Represents a Hack Club program (e.g., Athena Award, Coding Challenge)
create_table :campaigns do |t|
  t.string :name, null: false              # "Athena Award"
  t.string :slug, null: false              # "athena" 
  t.text :description                      # Campaign description
  t.string :redirect_url, null: false      # "https://athena.hackclub.com/signup"
  t.boolean :active, default: true         # Can users create posters for this?
  t.date :start_date                       # Campaign start date
  t.date :end_date                         # Campaign end date
  t.timestamps
end

add_index :campaigns, :slug, unique: true
add_index :campaigns, :active
```

#### PosterTemplate
```ruby
# Admin-uploaded poster templates for campaigns
create_table :poster_templates do |t|
  t.references :campaign, null: false, foreign_key: true
  t.string :name, null: false              # "Athena Vertical Poster"
  t.text :description                      # Template description
  t.boolean :active, default: true         # Available for user selection?
  t.integer :qr_x, null: false            # QR code X position (pixels)
  t.integer :qr_y, null: false            # QR code Y position (pixels) 
  t.integer :qr_width, null: false        # QR code width (pixels)
  t.timestamps
end

add_index :poster_templates, [:campaign_id, :active]
```

### Model Updates

#### TicketTransaction
```ruby
add_column :ticket_transactions, :campaign_id, :bigint, null: true
add_foreign_key :ticket_transactions, :campaigns
add_index :ticket_transactions, :campaign_id
```

#### Prize
```ruby
add_column :prizes, :campaign_id, :bigint, null: true
add_column :prizes, :campaign_exclusive, :boolean, default: false
add_foreign_key :prizes, :campaigns
add_index :prizes, :campaign_id
```

#### Poster
```ruby
add_column :posters, :poster_template_id, :bigint, null: true
add_column :posters, :campaign_id, :bigint, null: true
add_foreign_key :posters, :poster_templates
add_foreign_key :posters, :campaigns
add_index :posters, :poster_template_id
add_index :posters, :campaign_id
```

#### Visit
```ruby
add_column :visits, :campaign_id, :bigint, null: true
add_foreign_key :visits, :campaigns
add_index :visits, :campaign_id
```

## Implementation Phases

### Phase 1: Core Models
- [ ] Create Campaign model and migration
- [ ] Create PosterTemplate model and migration  
- [ ] Add Active Storage to PosterTemplate for image uploads
- [ ] Write model validations and associations
- [ ] Create seeds for example campaigns

### Phase 2: Update Existing Models
- [ ] Add campaign_id to TicketTransaction model
- [ ] Add campaign_id and campaign_exclusive to Prize model
- [ ] Add poster_template_id and campaign_id to Poster model
- [ ] Add campaign_id to Visit model
- [ ] Update model associations

### Phase 3: Update Controllers & Logic
- [ ] Update ReferralsController to redirect to campaign URLs
- [ ] Update PosterController to use campaign templates
- [ ] Update DashboardController for campaign-specific data
- [ ] Update ticket earning logic to attribute to campaigns

### Phase 4: Admin Interface
- [ ] Add campaign management to admin panel
- [ ] Add poster template management (upload, positioning)
- [ ] Update prize management to support campaign assignment
- [ ] Admin analytics for campaign performance

### Phase 5: User Interface Updates
- [ ] Update poster creation flow to select templates
- [ ] Update user dashboard to show campaign-specific tickets
- [ ] Filter prizes by user's campaign participation
- [ ] Update poster display to show template info

### Phase 6: Migration & Cleanup
- [ ] Create data migration script for existing records
- [ ] Update tests for new functionality
- [ ] Documentation updates
- [ ] Performance optimizations

## Key Features

### Campaign Management (Admin)
- Create/edit campaigns with start/end dates
- Upload multiple poster templates per campaign
- Configure QR code positioning (X, Y, width)
- Set campaign-specific redirect URLs
- Toggle campaign active status

### Poster Templates (Admin)
- Upload background images for poster templates
- Configure QR code placement with pixel-perfect positioning
- Multiple templates per campaign for variety
- Enable/disable templates individually

### User Poster Creation
- Browse available templates from active campaigns
- Select template, system generates unique QR + referral code
- Download customized poster with QR positioned correctly
- **Each poster page gets a unique QR code** for individual performance tracking
- Track which template/campaign poster belongs to

### Ticket & Prize System
- Tickets can be general or campaign-attributed
- Global prizes: accessible to everyone
- Campaign prizes: only visible to users with campaign activity
- Campaign-exclusive prizes: only redeemable with campaign tickets

### Analytics & Tracking
- Track visits by campaign and individual QR code
- Campaign-specific conversion metrics
- User engagement across multiple campaigns
- Template performance analytics
- **Each poster page has unique QR tracking** to measure individual poster effectiveness

## Backward Compatibility

### Existing Data
- Existing posters: campaign_id = null (treated as general)
- Existing tickets: campaign_id = null (usable for any prize)
- Existing prizes: campaign_id = null (global prizes)
- Existing visits: campaign_id = null (general tracking)

### Migration Strategy
- All nullable foreign keys for gradual migration
- Default behavior preserves current functionality
- Optional campaign assignment for historical data

## Technical Considerations

### QR Code Generation
- Maintain current QR ID generation system
- QR URLs: `referralsystem.com/{referral_code}?c={campaign_id}`
- Redirect to: `{campaign.redirect_url}?ref={referral_code}`

### Image Processing
- Use Active Storage for poster template uploads
- Generate image variants for different display sizes
- Validate image dimensions and file sizes

### Performance
- Index all campaign_id foreign keys
- Cache active campaigns and templates
- Optimize dashboard queries for campaign data

### Testing Strategy
- Unit tests for all new models
- Integration tests for poster creation flow
- Admin interface testing
- Migration testing with sample data

## Success Metrics
- Admins can create campaigns and upload templates
- Users can create posters using campaign templates
- QR codes redirect to correct campaign URLs
- Ticket/prize system works with campaign filtering
- Existing functionality remains unchanged
- System supports multiple simultaneous campaigns

## File Structure
```
app/
├── models/
│   ├── campaign.rb
│   ├── poster_template.rb
│   └── (updated existing models)
├── controllers/
│   ├── admin/campaigns_controller.rb
│   ├── admin/poster_templates_controller.rb
│   └── (updated existing controllers)
├── views/
│   ├── admin/campaigns/
│   ├── admin/poster_templates/
│   └── (updated existing views)
└── migrations/
    ├── create_campaigns.rb
    ├── create_poster_templates.rb
    └── add_campaign_ids_to_existing_tables.rb
```
