import { createSupabaseServerClient } from '@/lib/supabase-server'
import { LoginButton } from '@/components/auth/login-button'
import { LogoutButton } from '@/components/auth/logout-button'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { Trophy, QrCode, MapPin, Coins } from 'lucide-react'
import Link from 'next/link'

export default async function Home() {
  const supabase = await createSupabaseServerClient()
  let session = null
  
  try {
    const { data } = await supabase.auth.getSession()
    session = data.session
  } catch (error) {
    console.warn('Auth check failed, running in development mode')
  }

  return (
    <main className="min-h-screen bg-gradient-to-br from-blue-50 to-indigo-100">
      <div className="container mx-auto px-4 py-16">
        {/* Header */}
        <div className="flex justify-between items-center mb-16">
          <div>
            <h1 className="text-4xl font-bold text-gray-900 mb-2">
              Pyramid Scheme v2
            </h1>
            <p className="text-lg text-gray-600">
              Hack Club Summer 2025 - Gamified Poster Campaign
            </p>
          </div>
          <div className="flex gap-4">
            {session ? (
              <>
                <Button asChild>
                  <Link href="/dashboard">Dashboard</Link>
                </Button>
                <LogoutButton />
              </>
            ) : (
              <LoginButton />
            )}
          </div>
        </div>

        {/* Hero Section */}
        <div className="text-center mb-16">
          <h2 className="text-3xl font-bold text-gray-900 mb-4">
            Earn Tickets. Win Prizes. Spread the Word.
          </h2>
          <p className="text-xl text-gray-600 max-w-3xl mx-auto">
            Post physical posters and share online referrals to drive signups for Hack Club Summer 2025. 
            Earn tickets for every verified poster and signup, then spend them on amazing prizes!
          </p>
        </div>

        {/* Features */}
        <div className="grid md:grid-cols-2 lg:grid-cols-4 gap-6 mb-16">
          <Card>
            <CardHeader className="text-center">
              <QrCode className="h-12 w-12 mx-auto text-blue-500 mb-2" />
              <CardTitle>Print & Post</CardTitle>
            </CardHeader>
            <CardContent>
              <CardDescription>
                Download custom posters with your unique QR code and post them indoors around your community.
              </CardDescription>
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="text-center">
              <MapPin className="h-12 w-12 mx-auto text-green-500 mb-2" />
              <CardTitle>Track Locations</CardTitle>
            </CardHeader>
            <CardContent>
              <CardDescription>
                Upload photos of your posted posters with location data. AI verifies they're indoors.
              </CardDescription>
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="text-center">
              <Coins className="h-12 w-12 mx-auto text-yellow-500 mb-2" />
              <CardTitle>Earn Tickets</CardTitle>
            </CardHeader>
            <CardContent>
              <CardDescription>
                Get 1 ticket per approved poster and 3 tickets per verified signup who codes for 1+ hour.
              </CardDescription>
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="text-center">
              <Trophy className="h-12 w-12 mx-auto text-purple-500 mb-2" />
              <CardTitle>Win Prizes</CardTitle>
            </CardHeader>
            <CardContent>
              <CardDescription>
                Spend your tickets on exclusive Hack Club merchandise and tech prizes in our shop.
              </CardDescription>
            </CardContent>
          </Card>
        </div>

        {/* CTA */}
        <div className="text-center">
          {session ? (
            <Button asChild size="lg" className="text-lg px-8 py-4">
              <Link href="/dashboard">Go to Dashboard</Link>
            </Button>
          ) : (
            <div>
              <p className="text-gray-600 mb-4">Ready to start earning tickets?</p>
              <LoginButton />
            </div>
          )}
        </div>
      </div>
    </main>
  )
}
