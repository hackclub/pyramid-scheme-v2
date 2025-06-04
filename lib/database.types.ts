export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export interface Database {
  public: {
    Tables: {
      profiles: {
        Row: {
          id: string
          github_username: string
          email: string
          tickets_balance: number
          is_admin: boolean
          created_at: string
          updated_at: string
        }
        Insert: {
          id: string
          github_username: string
          email: string
          tickets_balance?: number
          is_admin?: boolean
          created_at?: string
          updated_at?: string
        }
        Update: {
          id?: string
          github_username?: string
          email?: string
          tickets_balance?: number
          is_admin?: boolean
          created_at?: string
          updated_at?: string
        }
      }
      qr_codes: {
        Row: {
          id: string
          user_id: string
          code: string
          created_at: string
        }
        Insert: {
          id?: string
          user_id: string
          code: string
          created_at?: string
        }
        Update: {
          id?: string
          user_id?: string
          code?: string
          created_at?: string
        }
      }
      posters: {
        Row: {
          id: string
          user_id: string
          image_url: string
          latitude: number
          longitude: number
          is_school: boolean
          status: 'pending' | 'approved' | 'rejected'
          indoor_confidence_score: number | null
          created_at: string
          reviewed_at: string | null
          reviewer_id: string | null
        }
        Insert: {
          id?: string
          user_id: string
          image_url: string
          latitude: number
          longitude: number
          is_school?: boolean
          status?: 'pending' | 'approved' | 'rejected'
          indoor_confidence_score?: number | null
          created_at?: string
          reviewed_at?: string | null
          reviewer_id?: string | null
        }
        Update: {
          id?: string
          user_id?: string
          image_url?: string
          latitude?: number
          longitude?: number
          is_school?: boolean
          status?: 'pending' | 'approved' | 'rejected'
          indoor_confidence_score?: number | null
          created_at?: string
          reviewed_at?: string | null
          reviewer_id?: string | null
        }
      }
      scans: {
        Row: {
          id: string
          qr_code_id: string
          ip_address: string
          user_agent: string | null
          latitude: number | null
          longitude: number | null
          region: string | null
          referral_code: string
          created_at: string
        }
        Insert: {
          id?: string
          qr_code_id: string
          ip_address: string
          user_agent?: string | null
          latitude?: number | null
          longitude?: number | null
          region?: string | null
          referral_code: string
          created_at?: string
        }
        Update: {
          id?: string
          qr_code_id?: string
          ip_address?: string
          user_agent?: string | null
          latitude?: number | null
          longitude?: number | null
          region?: string | null
          referral_code?: string
          created_at?: string
        }
      }
      transactions: {
        Row: {
          id: string
          user_id: string
          type: 'poster_reward' | 'signup_reward' | 'prize_purchase' | 'admin_adjustment'
          amount: number
          description: string | null
          poster_id: string | null
          signup_id: string | null
          order_id: string | null
          created_at: string
        }
        Insert: {
          id?: string
          user_id: string
          type: 'poster_reward' | 'signup_reward' | 'prize_purchase' | 'admin_adjustment'
          amount: number
          description?: string | null
          poster_id?: string | null
          signup_id?: string | null
          order_id?: string | null
          created_at?: string
        }
        Update: {
          id?: string
          user_id?: string
          type?: 'poster_reward' | 'signup_reward' | 'prize_purchase' | 'admin_adjustment'
          amount?: number
          description?: string | null
          poster_id?: string | null
          signup_id?: string | null
          order_id?: string | null
          created_at?: string
        }
      }
    }
  }
}
