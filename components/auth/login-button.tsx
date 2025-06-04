'use client'

import { createSupabaseClient } from '@/lib/supabase'
import { Button } from '@/components/ui/button'
import { Github } from 'lucide-react'

export function LoginButton() {
  const supabase = createSupabaseClient()

  const handleLogin = async () => {
    const { data, error } = await supabase.auth.signInWithOAuth({
      provider: 'github',
      options: {
        redirectTo: `${process.env.NEXT_PUBLIC_APP_URL}/auth/callback`,
        skipBrowserRedirect: false,
      },
    })
    
    if (error) {
      console.error('OAuth initiation error:', error)
    }
  }

  return (
    <Button onClick={handleLogin} className="flex items-center gap-2">
      <Github className="h-4 w-4" />
      Login with GitHub
    </Button>
  )
}
