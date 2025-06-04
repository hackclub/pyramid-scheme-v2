console.log('🗄️ Setting up Pyramid Scheme v2 Database Schema')
console.log('📋 Please run the following SQL in your Supabase SQL Editor:')
console.log('')
console.log('👉 Go to: Supabase Dashboard → SQL Editor → New Query')
console.log('👉 Copy and paste the contents of: ./database/schema.sql')
console.log('👉 Click "RUN" to execute the schema')
console.log('')
console.log('✨ After running the SQL, come back here and we\'ll test the connection!')

// For now, let's just test if we can connect to Supabase
import { createClient } from '@supabase/supabase-js'

const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL
const supabaseServiceKey = process.env.SUPABASE_SERVICE_ROLE_KEY

if (!supabaseUrl || !supabaseServiceKey) {
  console.error('❌ Missing Supabase credentials')
  process.exit(1)
}

const supabase = createClient(supabaseUrl, supabaseServiceKey, {
  auth: {
    autoRefreshToken: false,
    persistSession: false,
  },
})

async function testConnection() {
  try {
    console.log('🧪 Testing Supabase connection...')
    
    // Try to access auth users to test connection
    const { data, error } = await supabase.auth.admin.listUsers()
    
    if (error && error.message.includes('JWT')) {
      console.log('⚠️ Service role key might be incorrect')
    } else if (error) {
      console.log('⚠️ Connection test failed:', error.message)
    } else {
      console.log('✅ Supabase connection successful!')
      console.log(`📊 Found ${data.users?.length || 0} users in auth system`)
    }
    
  } catch (error) {
    console.error('❌ Connection test failed:', error.message)
  }
}

testConnection()
