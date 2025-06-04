import { createClient } from '@supabase/supabase-js'
import { config } from 'dotenv'

// Load environment variables
config({ path: '.env.local' })

const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL
const supabaseAnonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY

if (!supabaseUrl || !supabaseAnonKey) {
  console.error('❌ Missing Supabase credentials')
  process.exit(1)
}

const supabase = createClient(supabaseUrl, supabaseAnonKey)

async function testAuth() {
  console.log('🔐 Testing authentication setup...')
  
  try {
    // Test if we can get auth providers
    console.log('📋 Checking available auth providers...')
    
    // Check if GitHub OAuth URL can be generated
    console.log('🔗 Generating GitHub OAuth URL...')
    const { data, error } = await supabase.auth.signInWithOAuth({
      provider: 'github',
      options: {
        redirectTo: `${process.env.NEXT_PUBLIC_APP_URL}/auth/callback`,
      },
    })
    
    if (error) {
      console.log('❌ OAuth URL generation failed:', error.message)
      console.log('💡 This might be normal - OAuth needs to be initiated from browser')
    } else {
      console.log('✅ OAuth configuration appears to be working')
      if (data?.url) {
        console.log('🔗 OAuth URL generated successfully')
      }
    }
    
    // Test current session
    console.log('\n👤 Checking current session...')
    const { data: session, error: sessionError } = await supabase.auth.getSession()
    
    if (sessionError) {
      console.log('❌ Session check failed:', sessionError.message)
    } else if (session?.session) {
      console.log('✅ Active session found!')
      console.log('📧 User:', session.session.user.email)
    } else {
      console.log('ℹ️  No active session (this is normal for testing)')
    }
    
    console.log('\n✨ Auth test complete!')
    console.log('🌐 Manual test: Visit http://localhost:3000 and try "Login with GitHub"')
    
  } catch (error) {
    console.error('❌ Auth test failed:', error.message)
  }
}

testAuth()
