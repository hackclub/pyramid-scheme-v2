# Cloudflare R2 Object Storage Setup

This app uses Cloudflare R2 (S3-compatible) for image uploads with built-in CDN capabilities.

## Setup Instructions

### 1. Create R2 Bucket in Cloudflare Dashboard

1. Go to [Cloudflare Dashboard](https://dash.cloudflare.com/)
2. Navigate to "R2 Object Storage" in the sidebar
3. Create a new R2 bucket (e.g., `pyramid-scheme-uploads`)
4. Note your **Account ID** from the dashboard

### 2. Generate API Token

1. In R2 settings, go to "Manage R2 API tokens"
2. Create a new R2 token with permissions:
   - Object Read
   - Object Write
3. Save the **Access Key ID** and **Secret Access Key**

### 3. Configure Environment Variables

Add these environment variables to your `.env` file:

```bash
# Cloudflare R2 Object Storage credentials
CLOUDFLARE_ACCOUNT_ID=your_account_id
CLOUDFLARE_ACCESS_KEY_ID=your_access_key_id
CLOUDFLARE_SECRET_ACCESS_KEY=your_secret_access_key
CLOUDFLARE_BUCKET=your-bucket-name
```

### 4. Endpoint Configuration

The R2 endpoint is automatically constructed as:
`https://[ACCOUNT_ID].r2.cloudflarestorage.com`

Region is set to `auto` for optimal performance.

## Benefits of R2 over Other Storage

- **Built-in CDN**: No need for separate CDN setup
- **No egress fees**: Free data transfer
- **S3 Compatible**: Drop-in replacement for S3
- **Better pricing**: More affordable than S3 + CloudFront

## Testing

Once configured, poster uploads will automatically use Cloudflare R2 in both development and production environments.

## Bucket Permissions

The bucket uses API tokens with specific permissions:
- `Object Read` - To display uploaded images
- `Object Write` - To upload new images

## CORS Configuration (if needed for direct uploads)

If direct browser uploads are needed, configure CORS in the R2 bucket settings:

```json
[
  {
    "AllowedOrigins": ["https://your-domain.com"],
    "AllowedMethods": ["PUT"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["Origin", "Content-Type", "Content-MD5", "Content-Disposition"],
    "MaxAgeSeconds": 3600
  }
]
```

Replace `https://your-domain.com` with your actual domain. Use `*` for development.
