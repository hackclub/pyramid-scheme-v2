# Hetzner Object Storage Setup

This app uses Hetzner Object Storage (S3-compatible) for image uploads.

## Setup Instructions

### 1. Create Object Storage in Hetzner Cloud Console

1. Go to [Hetzner Cloud Console](https://console.hetzner.cloud/)
2. Navigate to "Object Storage" 
3. Create a new Object Storage instance
4. Choose region `fsn1` (currently the only available region)
5. Create a bucket (e.g., `pyramid-scheme-uploads`)

### 2. Get Access Credentials

1. In Object Storage settings, go to "Access Keys"
2. Create a new access key
3. Save the Access Key ID and Secret Access Key

### 3. Configure Environment Variables

Copy `.env.example` to `.env` and fill in your values:

```bash
# Your Hetzner Object Storage credentials
HETZNER_ACCESS_KEY_ID=your_hetzner_access_key
HETZNER_SECRET_ACCESS_KEY=your_hetzner_secret_key
HETZNER_REGION=fsn1
HETZNER_BUCKET=your-bucket-name
HETZNER_ENDPOINT=https://fsn1.your-objectstorage.com
```

### 4. Find Your Endpoint URL

Your endpoint URL format: `https://fsn1.your-objectstorage.com`

Replace "your-objectstorage" with your actual object storage subdomain from Hetzner Cloud Console.

Note: At the time of writing, Hetzner Object Storage is only available in region "fsn1".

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
