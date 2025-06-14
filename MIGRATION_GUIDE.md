# Migration Guide: Hetzner to Cloudflare R2

## Overview
This guide covers migrating from Hetzner Object Storage to Cloudflare R2 for Active Storage.

## Pre-Migration Checklist

### 1. Setup Cloudflare R2
- ✅ Create R2 bucket in Cloudflare dashboard
- ✅ Generate API tokens with Object Read/Write permissions  
- ✅ Update Rails configuration to use `cloudflare_r2` service
- ✅ Set environment variables: `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_ACCESS_KEY_ID`, `CLOUDFLARE_SECRET_ACCESS_KEY`, `CLOUDFLARE_BUCKET`

### 2. Environment Variables Needed
```bash
# Add these to your .env file:
CLOUDFLARE_ACCOUNT_ID=your_account_id
CLOUDFLARE_ACCESS_KEY_ID=your_access_key_id  
CLOUDFLARE_SECRET_ACCESS_KEY=your_secret_access_key
CLOUDFLARE_BUCKET=your-r2-bucket-name
```

## Migration Steps

### Phase 1: Prepare New Environment
1. Test R2 configuration works with new uploads
2. Verify existing Hetzner files are still accessible

### Phase 2: Data Migration (Choose One Option)

#### Option A: Rails Migration Script (Recommended)
Create a Rails task to copy files from Hetzner to R2:

```ruby
# lib/tasks/migrate_storage.rake
namespace :storage do
  desc "Migrate files from Hetzner to Cloudflare R2"
  task migrate_to_r2: :environment do
    old_service = ActiveStorage::Service.configure(:hetzner, Rails.application.config.active_storage.configurations)
    new_service = ActiveStorage::Service.configure(:cloudflare_r2, Rails.application.config.active_storage.configurations)
    
    ActiveStorage::Blob.find_each do |blob|
      puts "Migrating #{blob.filename}..."
      
      # Download from Hetzner
      file_data = old_service.download(blob.key)
      
      # Upload to R2
      new_service.upload(blob.key, StringIO.new(file_data))
      
      puts "✓ Migrated #{blob.filename}"
    end
    
    puts "Migration complete!"
  end
end
```

#### Option B: Manual S3 Sync (Alternative)
Use AWS CLI or similar tool to sync buckets directly:

```bash
# This would require configuring AWS CLI for both endpoints
# aws s3 sync s3://hetzner-bucket s3://r2-bucket --source-region fsn1 --region auto
```

### Phase 3: Switch Over
1. Update production environment variables to use R2
2. Deploy application with R2 configuration
3. Test file uploads and downloads
4. Monitor for any issues

### Phase 4: Cleanup (After Verification)
1. Keep Hetzner storage for 30 days as backup
2. Delete old files from Hetzner
3. Remove Hetzner configuration from codebase
4. Update documentation

## Rollback Plan
If issues arise, quickly rollback by:
1. Change environment config back to `:hetzner`
2. Redeploy application
3. Investigate R2 issues

## Testing Checklist
- [ ] File uploads work with R2
- [ ] File downloads work with R2  
- [ ] Image resizing/processing works
- [ ] File deletions work
- [ ] Performance is acceptable
- [ ] All existing files are accessible

## Benefits After Migration
- **Cost Savings**: No egress fees with R2
- **Built-in CDN**: Faster global file delivery
- **Simplified Setup**: No need for separate CDN
- **Better Performance**: Cloudflare's global network

## Support
- Cloudflare R2 Docs: https://developers.cloudflare.com/r2/
- Rails Active Storage Docs: https://guides.rubyonrails.org/active_storage_overview.html
