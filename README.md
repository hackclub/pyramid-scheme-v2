# Pyramid Scheme v2 - Hack Club Summer 2025

A gamified poster campaign and referral system to drive verified signups for Hack Club's Summer 2025 program, with real-time tracking, competitive leaderboards, and geographic distribution requirements.

## Overview

Pyramid Scheme v2 incentivizes promoters to spread awareness through both physical posters and online referrals. Promoters earn tickets for verified activities that can be spent on prizes, with the goal of achieving qualified signups (people who complete 1+ hour of coding) at $5 or less per signup.

## Key Features

### 🎯 Core Activities
- **Poster Campaigns**: Print and post indoor posters with unique QR codes
- **Online Referrals**: Share referral links and social media content
- **Geographic Distribution**: Smart location tracking with distance requirements
- **Real-time Verification**: AI-powered indoor poster detection

### 🏆 Gamification
- **Ticket Economy**: 1 ticket per poster, 3 tickets per verified coding signup
- **Live Leaderboards**: Real-time rankings and regional competition
- **Interactive Map**: Live scan locations and activity heatmap
- **Prize Shop**: Spend tickets on rewards with admin approval

### 📱 Mobile-First Experience
- **Offline Upload Queue**: Robust photo upload with poor connectivity
- **Geolocation Tracking**: Automatic location capture and verification
- **Real-time Updates**: Live activity feeds and notifications

## User Flows

### Promoter Onboarding
1. **GitHub OAuth Login** - Authenticate with GitHub account (required)
2. **Generate QR Code** - Receive unique QR code for all posters
3. **Download Posters** - Choose from 2-3 pre-designed PDF templates
4. **Print & Post** - Print at home, post indoors, upload verification photos

### Poster Verification Flow
1. **Photo Upload** - Take photo of posted poster with location data
2. **AI Indoor Detection** - Automated verification that poster is indoors
3. **Geographic Validation** - Check 0.25-mile distance rule (or school exception)
4. **Manual Review** - School locations flagged for admin approval
5. **Ticket Award** - 1 ticket credited upon verification

### QR Code Scan Flow
1. **QR Scan** - User scans poster QR code
2. **Tracking Capture** - Log scan with location, user agent, timestamp
3. **Referral Redirect** - Forward to Summer Events signup with unique tracking code
4. **Signup Integration** - Monitor Summer Events database for conversions
5. **Verification Tracking** - Award 3 tickets when user completes 1+ hour coding

### Prize Redemption Flow
1. **Browse Shop** - View available prizes and ticket costs
2. **Place Order** - Select items and spend tickets
3. **Admin Approval** - Orders require admin approval before fulfillment
4. **Warehouse Integration** - Approved orders sent to Hack Club warehouse

## Technical Architecture

### Stack Overview
- **Framework**: Next.js 14 with App Router (full-stack TypeScript)
- **Backend**: Supabase (PostgreSQL + real-time + auth + storage)
- **Authentication**: Supabase Auth with GitHub OAuth
- **File Storage**: Supabase Storage for poster images
- **Real-time**: Supabase real-time subscriptions (no WebSockets needed)
- **Infrastructure**: Docker containers
- **AI Services**: Computer vision for indoor detection
- **Geolocation**: Hack Club Geocoder API (geocoder.hackclub.com)

### Supabase Database Schema

#### Core Tables
```sql
-- Users table (Supabase auth.users extended)
CREATE TABLE profiles (
  id UUID REFERENCES auth.users PRIMARY KEY,
  github_username TEXT UNIQUE NOT NULL,
  email TEXT NOT NULL,
  tickets_balance INTEGER DEFAULT 0,
  is_admin BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- QR codes for each user
CREATE TABLE qr_codes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES profiles(id) NOT NULL,
  code TEXT UNIQUE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Poster submissions
CREATE TABLE posters (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES profiles(id) NOT NULL,
  image_url TEXT NOT NULL, -- Supabase Storage URL
  latitude DECIMAL(10, 8) NOT NULL,
  longitude DECIMAL(11, 8) NOT NULL,
  is_school BOOLEAN DEFAULT FALSE,
  status TEXT CHECK (status IN ('pending', 'approved', 'rejected')) DEFAULT 'pending',
  indoor_confidence_score DECIMAL(5, 4),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  reviewed_at TIMESTAMP WITH TIME ZONE,
  reviewer_id UUID REFERENCES profiles(id)
);

-- QR code scans
CREATE TABLE scans (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  qr_code_id UUID REFERENCES qr_codes(id) NOT NULL,
  ip_address INET NOT NULL,
  user_agent TEXT,
  latitude DECIMAL(10, 8),
  longitude DECIMAL(11, 8),
  region TEXT,
  referral_code TEXT UNIQUE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Summer event signups tracking
CREATE TABLE signups (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  scan_id UUID REFERENCES scans(id),
  summer_events_id INTEGER UNIQUE,
  email TEXT NOT NULL,
  verified_coding_hours DECIMAL(5, 2) DEFAULT 0,
  tickets_awarded BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Ticket transaction history
CREATE TABLE transactions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES profiles(id) NOT NULL,
  type TEXT CHECK (type IN ('poster_reward', 'signup_reward', 'prize_purchase', 'admin_adjustment')) NOT NULL,
  amount INTEGER NOT NULL,
  description TEXT,
  poster_id UUID REFERENCES posters(id),
  signup_id UUID REFERENCES signups(id),
  order_id UUID,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Prize catalog
CREATE TABLE prizes (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  ticket_cost INTEGER NOT NULL,
  image_url TEXT,
  stock_quantity INTEGER DEFAULT 0,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Prize orders
CREATE TABLE orders (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES profiles(id) NOT NULL,
  total_tickets INTEGER NOT NULL,
  status TEXT CHECK (status IN ('pending', 'approved', 'rejected', 'shipped')) DEFAULT 'pending',
  shipping_address JSONB,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  reviewed_at TIMESTAMP WITH TIME ZONE,
  reviewer_id UUID REFERENCES profiles(id)
);

-- Order line items
CREATE TABLE order_items (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  order_id UUID REFERENCES orders(id) NOT NULL,
  prize_id UUID REFERENCES prizes(id) NOT NULL,
  quantity INTEGER NOT NULL,
  ticket_cost_each INTEGER NOT NULL
);
```

#### Row Level Security (RLS) Policies
```sql
-- Users can only see their own profile data
CREATE POLICY "Users can view own profile" ON profiles
  FOR SELECT USING (auth.uid() = id);

-- Users can only see their own posters
CREATE POLICY "Users can view own posters" ON posters
  FOR SELECT USING (auth.uid() = user_id);

-- Users can only insert their own posters
CREATE POLICY "Users can insert own posters" ON posters
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Admins can see all data
CREATE POLICY "Admins can view all posters" ON posters
  FOR ALL USING (
    EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND is_admin = true)
  );

-- Similar policies for other tables...
```

### External Integrations

#### Summer Events Database
- **Connection**: Direct PostgreSQL connection or API integration
- **Tracking**: Match referral codes to signups via custom field
- **Verification**: Monitor coding hour completion for ticket awards

#### Hack Club Geocoder
- **Endpoint**: geocoder.hackclub.com
- **Usage**: Convert IP addresses to regions for leaderboard competition
- **Data**: City, country, region information

#### AI Indoor Detection
- **Service**: Computer vision API (TBD - OpenAI Vision, Google Vision, or custom)
- **Input**: Uploaded poster photos
- **Output**: Confidence score for indoor environment detection

### Real-time Features with Supabase

#### Real-time Subscriptions (No WebSockets Needed)
```javascript
// Listen for new poster uploads
const subscription = supabase
  .from('posters')
  .on('INSERT', payload => {
    // Update UI immediately
    updatePosterFeed(payload.new)
  })
  .on('UPDATE', payload => {
    // Handle approval/rejection
    updatePosterStatus(payload.new)
  })
  .subscribe()

// Listen for scan events
supabase
  .from('scans')
  .on('INSERT', payload => {
    updateLeaderboard()
    updateActivityMap(payload.new)
  })
  .subscribe()

// Listen for ticket balance changes
supabase
  .from('transactions')
  .on('INSERT', payload => {
    if (payload.new.user_id === currentUser.id) {
      updateTicketBalance(payload.new.amount)
    }
  })
  .subscribe()
```

#### Live Dashboard Components
- **Activity Feed**: Real-time poster uploads and scan events via Supabase subscriptions
- **Interactive Map**: Live scan locations with clustering using Mapbox/Leaflet
- **Leaderboards**: User rankings by posters, scans, and conversions with automatic updates
- **Regional Competition**: Country/region-based team scores

## Geographic Rules

### Distance Requirements
- **Standard Rule**: Posters must be ≥0.25 miles apart to earn separate tickets
- **School Exception**: Multiple posters within schools allowed with manual review
- **Validation**: Calculate haversine distance between poster coordinates

### Indoor Detection
- **AI Verification**: Computer vision analysis of uploaded photos
- **Confidence Threshold**: Minimum confidence score for automatic approval
- **Manual Review**: Low-confidence scores flagged for admin review
- **Rejection Criteria**: Clearly outdoor environments automatically rejected

## Mobile Offline Support

### Upload Queue System
- **Local Storage**: Queue photos with metadata when offline
- **Background Sync**: Automatic upload when connectivity restored
- **Progress Tracking**: Real-time upload status and progress bars
- **Error Handling**: Retry failed uploads with exponential backoff

### Image Processing
- **Compression**: Automatic resizing to optimize for mobile data
- **EXIF Data**: Extract GPS coordinates from image metadata
- **Fallback Location**: Use device GPS if image lacks location data
- **Format Support**: JPEG/PNG with automatic format optimization

## Admin Dashboard

### Overview Analytics
- **Real-time Metrics**: Active promoters, total posters, scan rates
- **Conversion Funnel**: Scans → Signups → Verified coders
- **Cost Analysis**: Cost per verified signup tracking
- **Regional Breakdown**: Performance by geographic region

### Poster Management
- **Pending Reviews**: Queue of posters requiring manual approval
- **AI Confidence Scores**: Indoor detection confidence levels
- **Geographic Violations**: Distance rule violations and exceptions
- **Batch Actions**: Approve/reject multiple posters

### User Management
- **Promoter Profiles**: Activity history and ticket balances
- **Manual Adjustments**: Add/subtract tickets with audit trail
- **Suspension System**: Temporarily disable problematic users
- **Communication Tools**: Send messages to individual promoters

### Prize Shop Management
- **Inventory Control**: Add/edit prizes and stock levels
- **Order Processing**: Review and approve ticket redemptions
- **Warehouse Integration**: Export approved orders for fulfillment
- **Pricing Analysis**: Ticket redemption patterns and popular items

## Success Metrics

### Primary KPIs
- **Cost Per Acquisition**: ≤$5 per verified coding signup
- **Conversion Rate**: Scans → Signups → 1+ Hour Coders
- **Geographic Reach**: Number of unique locations/regions
- **Engagement**: Average posters per promoter

### Operational Metrics
- **Upload Success Rate**: Percentage of successful offline uploads
- **Approval Time**: Average time for poster/order approval
- **User Satisfaction**: App performance and usability metrics
- **System Reliability**: Uptime and real-time feature performance

## Implementation Phases (Accelerated with Supabase)

### Phase 1: Core MVP (Weeks 1-2)
- [ ] Next.js project setup with Supabase integration
- [ ] GitHub OAuth authentication via Supabase Auth
- [ ] Database schema and RLS policies setup
- [ ] Basic poster upload to Supabase Storage
- [ ] QR code generation and scan tracking
- [ ] Simple ticket system with real-time balance updates

### Phase 2: AI & Verification (Weeks 3-4)
- [ ] AI-powered indoor detection integration
- [ ] Geographic distance validation logic
- [ ] School exception handling workflow
- [ ] Admin approval system with real-time notifications

### Phase 3: Real-time Dashboard (Weeks 5-6)
- [ ] Live leaderboards with Supabase subscriptions
- [ ] Interactive map with scan locations
- [ ] Activity feed with real-time updates
- [ ] Mobile-optimized responsive design

### Phase 4: Commerce & Features (Weeks 7-8)
- [ ] Prize shop and inventory management
- [ ] Order processing workflow
- [ ] Regional competition features
- [ ] Offline upload queue with local storage

### Phase 5: Integration & Launch (Weeks 9-10)
- [ ] Summer Events database integration
- [ ] Advanced analytics dashboard
- [ ] Docker deployment configuration
- [ ] Performance optimization and testing

**Development Time Savings with Supabase:**
- ✅ **50% faster auth setup** - No custom OAuth implementation
- ✅ **60% faster real-time features** - No WebSocket server management  
- ✅ **40% faster file uploads** - Built-in storage with CDN
- ✅ **70% less backend code** - Auto-generated APIs and security

## Security Considerations

### Data Protection
- **PII Handling**: Secure storage of user location and contact data
- **Image Security**: Secure upload and storage of poster photos
- **API Security**: Rate limiting and authentication for all endpoints
- **Admin Access**: Multi-factor authentication for admin accounts

### Fraud Prevention
- **Upload Validation**: Multiple verification layers for poster submissions
- **Geographic Anomalies**: Flag suspicious location patterns
- **Duplicate Detection**: Prevent multiple accounts per user
- **Activity Monitoring**: Automated detection of unusual behavior patterns

## Deployment Architecture

### Docker Configuration
```dockerfile
# Simplified Next.js deployment
FROM node:18-alpine AS base

# Install dependencies
FROM base AS deps
WORKDIR /app
COPY package.json yarn.lock* package-lock.json* pnpm-lock.yaml* ./
RUN npm ci --only=production

# Build application
FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

# Production image
FROM base AS runner
WORKDIR /app
ENV NODE_ENV production
COPY --from=builder /app/public ./public
COPY --from=builder /app/.next/standalone ./
COPY --from=builder /app/.next/static ./.next/static

EXPOSE 3000
CMD ["node", "server.js"]
```

### Environment Variables
```env
# Supabase Configuration
NEXT_PUBLIC_SUPABASE_URL=https://your-project.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=your-anon-key
SUPABASE_SERVICE_ROLE_KEY=your-service-role-key

# GitHub OAuth (configured in Supabase Dashboard)
# No additional env vars needed!

# External Services
AI_VISION_API_KEY=your-ai-service-key
NEXT_PUBLIC_GEOCODER_API_URL=https://geocoder.hackclub.com
SUMMER_EVENTS_DB_URL=postgresql://...

# App Configuration
NEXT_PUBLIC_APP_URL=https://pyramid-scheme.hackclub.com
```

### Scaling Considerations (Simplified)
- **Database**: Supabase handles scaling, backups, and read replicas automatically
- **File Storage**: Supabase Storage with built-in CDN and image transformations
- **Real-time**: Supabase handles WebSocket connections and scaling
- **Background Jobs**: Supabase Edge Functions for AI processing and integrations
- **Deployment**: Single Next.js container, much simpler than microservices

---

*This specification serves as the comprehensive blueprint for Pyramid Scheme v2 development. Each component should be implemented with careful attention to user experience, performance, and the ultimate goal of cost-effective, verified signup acquisition.*
