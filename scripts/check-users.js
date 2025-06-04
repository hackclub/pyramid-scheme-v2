import { createClient } from '@supabase/supabase-js'
import { config } from 'dotenv'

config({ path: '.env.local' })

const supabase = createClient(
  process.env.NEXT_PUBLIC_SUPABASE_URL,
  process.env.SUPABASE_SERVICE_ROLE_KEY,
  {
    auth: { autoRefreshToken: false, persistSession: false },
  }
)

async function checkUsers() {
  console.log('👥 Checking user registrations...')
  
  try {
    // Check auth.users
    const { data: authUsers, error: authError } = await supabase.auth.admin.listUsers()
    
    if (authError) {
      console.log('❌ Auth users check failed:', authError.message)
    } else {
      console.log(`📊 Auth users: ${authUsers.users.length}`)
      authUsers.users.forEach(user => {
        console.log(`  - ${user.email} (${user.user_metadata?.user_name || 'no username'})`)
      })
    }
    
    // Check profiles table
    const { data: profiles, error: profileError } = await supabase
      .from('profiles')
      .select('*')
    
    if (profileError) {
      console.log('❌ Profiles check failed:', profileError.message)
    } else {
      console.log(`📋 Profiles: ${profiles.length}`)
      profiles.forEach(profile => {
        console.log(`  - ${profile.github_username} (${profile.tickets_balance} tickets)`)
      })
    }
    
  } catch (error) {
    console.error('❌ User check failed:', error.message)
  }
}

checkUsers()
