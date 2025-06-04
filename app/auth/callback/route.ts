import { createServerClient } from '@supabase/ssr'
import { NextRequest, NextResponse } from 'next/server'
import { cookies } from 'next/headers'

export async function GET(request: NextRequest) {
  const { searchParams, origin } = new URL(request.url)
  const code = searchParams.get('code')
  const next = searchParams.get('next') ?? '/dashboard'

  console.log('🔐 Auth callback triggered')
  console.log('📋 Code present:', !!code)

  if (code) {
    const cookieStore = await cookies()
    const supabase = createServerClient(
      process.env.NEXT_PUBLIC_SUPABASE_URL!,
      process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
      {
        cookies: {
          getAll() {
            return cookieStore.getAll()
          },
          setAll(cookiesToSet) {
            cookiesToSet.forEach(({ name, value, options }) => {
              cookieStore.set(name, value, options)
            })
          },
        },
      }
    )

    console.log('💱 Exchanging code for session...')
    const { error } = await supabase.auth.exchangeCodeForSession(code)

    if (error) {
      console.error('❌ Auth exchange error:', error)
      return NextResponse.redirect(new URL('/?error=auth_failed', origin))
    }

    console.log('✅ Session created, getting user...')
    const { data: { user }, error: userError } = await supabase.auth.getUser()

    if (userError || !user) {
      console.error('❌ Failed to get user:', userError)
      return NextResponse.redirect(new URL('/?error=user_failed', origin))
    }

    console.log('👤 User data:', user.email, user.user_metadata)

    // Create profile with service role client
    const adminSupabase = createServerClient(
      process.env.NEXT_PUBLIC_SUPABASE_URL!,
      process.env.SUPABASE_SERVICE_ROLE_KEY!,
      {
        cookies: {
          getAll() { return [] },
          setAll() {},
        },
        auth: {
          autoRefreshToken: false,
          persistSession: false,
        },
      }
    )

    const profileData = {
      id: user.id,
      github_username: user.user_metadata.user_name || user.user_metadata.preferred_username || 'unknown',
      email: user.email!,
      updated_at: new Date().toISOString(),
    }

    console.log('💾 Creating profile:', profileData)
    const { error: profileError } = await adminSupabase
      .from('profiles')
      .upsert(profileData)

    if (profileError) {
      console.error('❌ Profile creation error:', profileError)
    } else {
      console.log('✅ Profile created successfully')
    }
  }

  console.log('🔄 Redirecting to dashboard...')
  return NextResponse.redirect(new URL(next, origin))
}
