# Hetzner Object Storage Setup

This app uses Hetzner Object Storage (S3-compatible) for image uploads.

## Setup Instructions

### 1. Create Object Storage in Hetzner Cloud Console

1. Go to [Hetzner Cloud Console](https://console.hetzner.cloud/)
2. Navigate to "Object Storage" 
3. Create a new Object Storage instance
4. Choose region (recommend `eu-central`)
5. Create a bucket (e.g., `pyramid-scheme-uploads`)

### 2. Get Access Credentials

1. In Object Storage settings, go to "Access Keys"
2. Create a new access key
3. Save the Access Key ID and Secret Access Key

### 3. Configure Environment Variables

Copy `.env.example` to `.env` and fill in your values:

```bash
# Your Hetzner Object Storage credentials
AWS_ACCESS_KEY_ID=your_hetzner_access_key
AWS_SECRET_ACCESS_KEY=your_hetzner_secret_key
AWS_REGION=eu-central
AWS_BUCKET=your-bucket-name
AWS_ENDPOINT=https://your-project.hetzner.eu-central.objects.s3.cloud
```

### 4. Find Your Endpoint URL

Your endpoint URL format: `https://{your-project-id}.{region}.objects.s3.cloud`

Example: `https://12345678.eu-central.objects.s3.cloud`

You can find this in the Hetzner Cloud Console under Object Storage details.

## Testing

Once configured, poster uploads will automatically use Hetzner Object Storage in both development and production environments.

## Bucket Permissions

The bucket should allow:
- `GetObject` - To display uploaded images
- `PutObject` - To upload new images
- `DeleteObject` - To delete images (if needed)

Hetzner buckets are private by default, which is perfect for this use case.

## CORS Configuration (if needed)

If you need direct browser uploads in the future, configure CORS:

```xml
<CORSConfiguration>
    <CORSRule>
        <AllowedOrigin>https://your-domain.com</AllowedOrigin>
        <AllowedMethod>GET</AllowedMethod>
        <AllowedMethod>POST</AllowedMethod>
        <AllowedMethod>PUT</AllowedMethod>
        <AllowedHeader>*</AllowedHeader>
    </CORSRule>
</CORSConfiguration>
```
