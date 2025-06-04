import { createClient } from '@supabase/supabase-js'
import { config } from 'dotenv'

// Load environment variables
config({ path: '.env.local' })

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

async function testDatabase() {
  console.log('🧪 Testing database setup...')
  
  try {
    
    // Test each table exists and is accessible
    const tables = [
      'profiles',
      'qr_codes', 
      'posters',
      'scans',
      'signups',
      'transactions',
      'prizes',
      'orders',
      'order_items'
    ]
    
    console.log('📊 Testing table access...')
    for (const table of tables) {
      try {
        const { count, error } = await supabase
          .from(table)
          .select('*', { count: 'exact', head: true })
        
        if (error) {
          console.log(`❌ ${table}: ${error.message}`)
        } else {
          console.log(`✅ ${table}: accessible (${count || 0} rows)`)
        }
      } catch (err) {
        console.log(`❌ ${table}: ${err.message}`)
      }
    }
    
    // Test storage bucket
    console.log('\n🗄️ Testing storage setup...')
    try {
      const { data: buckets, error: bucketError } = await supabase.storage.listBuckets()
      
      if (bucketError) {
        console.log(`❌ Storage buckets: ${bucketError.message}`)
      } else {
        const posterBucket = buckets.find(b => b.name === 'poster-images')
        if (posterBucket) {
          console.log('✅ poster-images bucket: created')
        } else {
          console.log('❌ poster-images bucket: not found')
        }
      }
    } catch (err) {
      console.log(`❌ Storage test failed: ${err.message}`)
    }
    
    console.log('\n✨ Database test complete!')
    
  } catch (error) {
    console.error('❌ Database test failed:', error.message)
  }
}

testDatabase()
