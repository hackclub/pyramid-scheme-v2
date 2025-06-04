# Pyramid Scheme v2 - 2-Day Implementation Plan

## Pre-Implementation Setup (30 minutes)
- [ ] Create Supabase project
- [ ] Set up GitHub OAuth in Supabase Dashboard
- [ ] Configure storage bucket for poster images
- [ ] Get OpenAI API key for vision
- [ ] Test Hack Club geocoder API

## Day 1: Core Platform (12 hours)

### Hour 1: Project Foundation
- [ ] `npx create-next-app@latest pyramid-scheme-v2 --typescript --tailwind --app`
- [ ] Install dependencies: `@supabase/supabase-js`, `@supabase/auth-helpers-nextjs`, `shadcn/ui`
- [ ] Set up Supabase client configuration
- [ ] Create environment variables file
- [ ] Initialize shadcn/ui components

**Deliverable**: Working Next.js app with Supabase connection

### Hour 2: Authentication & Database
- [ ] Set up GitHub OAuth with Supabase Auth
- [ ] Create database schema (run SQL from README)
- [ ] Set up Row Level Security policies
- [ ] Create auth middleware for protected routes
- [ ] Build login/logout components

**Deliverable**: Users can sign in with GitHub

### Hour 3-4: User Profiles & QR Generation  
- [ ] Create user profile page
- [ ] Generate unique QR codes for each user
- [ ] QR code displays and download functionality
- [ ] User dashboard with ticket balance
- [ ] Profile setup flow after first login

**Deliverable**: Users get unique QR codes and see their profile

### Hour 5-6: Poster Upload System
- [ ] Build poster upload form with drag/drop
- [ ] Integrate Supabase Storage for images
- [ ] Extract GPS coordinates from EXIF data
- [ ] Store poster data in database
- [ ] Image compression and optimization
- [ ] Upload progress indicators

**Deliverable**: Users can upload poster photos with location data

### Hour 7-8: QR Scan Tracking
- [ ] Create scan endpoint `/api/scan/[code]`
- [ ] Log scan data (IP, user agent, location, timestamp)
- [ ] Generate unique referral codes
- [ ] Redirect to Summer Events with tracking
- [ ] Geographic data enrichment with geocoder API

**Deliverable**: QR codes redirect and track scans properly

### Hour 9-10: Basic Admin Interface
- [ ] Admin authentication check
- [ ] Poster review queue
- [ ] Approve/reject poster functionality
- [ ] Admin can adjust user ticket balances
- [ ] Basic analytics dashboard

**Deliverable**: Admins can approve posters and manage users

### Hour 11-12: Ticket System & Basic Leaderboard
- [ ] Ticket transaction system
- [ ] Award tickets for approved posters (1 ticket)
- [ ] Award tickets for verified signups (3 tickets)
- [ ] Simple leaderboard by total tickets
- [ ] User ranking display

**Deliverable**: Working ticket economy with leaderboard

## Day 2: Advanced Features (12 hours)

### Hour 1-2: AI Indoor Detection
- [ ] OpenAI Vision API integration
- [ ] Create AI analysis endpoint
- [ ] Automatic indoor/outdoor classification
- [ ] Confidence score storage
- [ ] Fallback to manual review for low confidence

**Deliverable**: AI automatically detects indoor posters

### Hour 3-4: Geographic Validation
- [ ] Haversine distance calculation
- [ ] 0.25-mile poster distance validation
- [ ] School exception handling
- [ ] Geographic violation flagging
- [ ] Admin review for school posters

**Deliverable**: Geographic rules enforced automatically

### Hour 5-6: Real-time Features & Map
- [ ] Set up Supabase real-time subscriptions
- [ ] Live activity feed component
- [ ] Interactive map with Leaflet/Mapbox
- [ ] Real-time scan location plotting
- [ ] Live leaderboard updates

**Deliverable**: Real-time dashboard with live map

### Hour 7-8: Prize Shop System
- [ ] Prize catalog management
- [ ] Shopping cart functionality
- [ ] Order placement system
- [ ] Admin order approval workflow
- [ ] Inventory tracking

**Deliverable**: Users can spend tickets on prizes

### Hour 9-10: Mobile Optimization & Offline
- [ ] Responsive mobile design
- [ ] Service worker for offline uploads
- [ ] Local storage queue system
- [ ] Upload retry mechanism
- [ ] Mobile camera integration

**Deliverable**: Fully mobile-optimized with offline support

### Hour 11: Summer Events Integration
- [ ] Database connection setup
- [ ] Signup tracking system
- [ ] Verified coding hours monitoring
- [ ] Automatic ticket awarding
- [ ] Integration testing

**Deliverable**: Full integration with Summer Events database

### Hour 12: Polish & Deployment
- [ ] Error handling and loading states
- [ ] Performance optimization
- [ ] Docker configuration
- [ ] Deployment to production
- [ ] Final testing and bug fixes

**Deliverable**: Production-ready application

## Speed Optimization Strategies

### Pre-built Components to Use
```bash
# Install all speed multipliers upfront
npm install @supabase/supabase-js @supabase/auth-helpers-nextjs
npm install lucide-react react-leaflet leaflet
npm install react-hook-form @hookform/resolvers/zod zod
npm install zustand react-hot-toast
npm install @radix-ui/react-dialog @radix-ui/react-dropdown-menu
npx shadcn-ui@latest init
npx shadcn-ui@latest add button form input textarea card dialog dropdown-menu
```

### Code Templates Ready
- **Auth boilerplate**: Supabase auth helpers
- **Form handling**: react-hook-form + zod validation  
- **File uploads**: Supabase storage integration
- **Real-time**: Supabase subscription patterns
- **Map integration**: react-leaflet setup

### Database Schema (Run immediately)
```sql
-- Copy entire schema from README.md
-- Apply all RLS policies
-- Set up storage buckets and policies
```

### API Integrations
- **OpenAI Vision**: Single endpoint for indoor detection
- **Geocoder**: IP to location conversion
- **Summer Events**: Direct database queries

## Risk Mitigation

### High-Risk Items (Address First)
1. **AI Integration**: Test OpenAI Vision API immediately
2. **Geographic Calculations**: Verify haversine distance formula
3. **Real-time**: Ensure Supabase subscriptions work as expected
4. **Mobile Camera**: Test image capture and EXIF extraction

### Fallback Plans
- **AI fails**: Manual admin review for all posters
- **Real-time fails**: Page refresh + polling
- **Offline fails**: Simple upload retry button
- **Summer Events fails**: Manual CSV export/import

## Success Metrics for Each Hour
- **Hour completion**: Specific deliverable working
- **No blockers**: If stuck >30min, implement fallback
- **Test immediately**: Verify each feature before moving on
- **Version control**: Commit working state every hour

## Tools & Resources Ready
- **Design**: Tailwind CSS + shadcn/ui components
- **Icons**: Lucide React icons
- **Maps**: Leaflet with OpenStreetMap tiles
- **State**: Zustand for client state
- **Validation**: Zod schemas for forms
- **Notifications**: react-hot-toast

---

**Start Command**: `npx create-next-app@latest pyramid-scheme-v2 --typescript --tailwind --app`

Let's build this! 🚀
