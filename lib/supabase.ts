import { createClient } from '@supabase/supabase-js'
import { createBrowserClient } from '@supabase/ssr'

const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL
const supabaseAnonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY

// Fallback for development without real Supabase
const mockUrl = 'https://mock.supabase.co'
const mockKey = 'mock-key'

// For client components
export const createSupabaseClient = () => {
  if (!supabaseUrl || !supabaseAnonKey || supabaseUrl.includes('your-project-url') || supabaseAnonKey.includes('your-anon-key')) {
    console.warn('Supabase credentials not configured')
    return createBrowserClient(mockUrl, mockKey)
  }
  return createBrowserClient(supabaseUrl, supabaseAnonKey)
}

// For admin/service operations
export const createSupabaseAdmin = () => {
  if (!supabaseUrl || !process.env.SUPABASE_SERVICE_ROLE_KEY) {
    console.warn('Supabase admin credentials not configured')
    return createClient(mockUrl, mockKey)
  }
  
  return createClient(supabaseUrl, process.env.SUPABASE_SERVICE_ROLE_KEY, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  })
}
