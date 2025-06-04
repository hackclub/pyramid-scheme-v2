import { createClient } from '@supabase/supabase-js'
import { config } from 'dotenv'

config({ path: '.env.local' })

const supabase = createClient(
  process.env.NEXT_PUBLIC_SUPABASE_URL,
  process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY
)

async function debugOAuth() {
  console.log('🔍 Debugging OAuth configuration...')
  
  try {
    // Try to initiate OAuth and see what URL is generated
    const { data, error } = await supabase.auth.signInWithOAuth({
      provider: 'github',
      options: {
        redirectTo: 'http://localhost:3000/auth/callback',
      },
    })
    
    if (error) {
      console.log('❌ OAuth error:', error.message)
    } else {
      console.log('✅ OAuth URL generated')
      if (data?.url) {
        console.log('🔗 Full OAuth URL:')
        console.log(data.url)
        
        // Parse the URL to see the redirect_uri parameter
        const url = new URL(data.url)
        const redirectUri = url.searchParams.get('redirect_uri')
        console.log(`📍 Redirect URI in OAuth URL: ${redirectUri}`)
      }
    }
    
  } catch (error) {
    console.error('❌ Debug failed:', error.message)
  }
}

debugOAuth()
