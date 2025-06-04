import { NextRequest, NextResponse } from 'next/server'

export async function GET(request: NextRequest) {
  const githubClientId = process.env.GITHUB_CLIENT_ID
  
  if (!githubClientId) {
    return NextResponse.json({ error: 'GitHub OAuth not configured' }, { status: 500 })
  }

  const { searchParams } = new URL(request.url)
  const redirectTo = searchParams.get('redirect') || '/dashboard'

  // Store redirect in a way that survives the OAuth flow
  const state = Buffer.from(JSON.stringify({ redirectTo })).toString('base64url')

  const githubAuthUrl = new URL('https://github.com/login/oauth/authorize')
  githubAuthUrl.searchParams.set('client_id', githubClientId)
  githubAuthUrl.searchParams.set('redirect_uri', `${process.env.NEXT_PUBLIC_APP_URL}/auth/github/callback`)
  githubAuthUrl.searchParams.set('scope', 'user:email')
  githubAuthUrl.searchParams.set('state', state)

  return NextResponse.redirect(githubAuthUrl.toString())
}
