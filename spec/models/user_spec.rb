require 'rails_helper'
require 'ostruct'

RSpec.describe User, type: :model do
  describe '.from_omniauth' do
    let(:auth_hash) do
      OpenStruct.new(
        uid: '12345',
        info: OpenStruct.new(
          nickname: 'testuser',
          name: 'Test User',
          email: 'test@example.com'
        ),
        credentials: OpenStruct.new(
          token: 'github_token_123'
        ),
        extra: OpenStruct.new(
          raw_info: OpenStruct.new(
            login: 'testuser',
            public_repos: 10
          )
        )
      )
    end

    context 'when creating a new user' do
      it 'creates a user with all OAuth attributes' do
        user = User.from_omniauth(auth_hash)
        
        expect(user).to be_persisted
        expect(user.github_id).to eq('12345')
        expect(user.username).to eq('testuser')
        expect(user.name).to eq('Test User')
        expect(user.email).to eq('test@example.com')
        expect(user.github_access_token).to eq('github_token_123')
        expect(user.github_profile['login']).to eq('testuser')
      end

      it 'generates a referral code automatically' do
        user = User.from_omniauth(auth_hash)
        
        expect(user.referral_code).to be_present
        expect(user.referral_code).to match(/^[a-z0-9]+$/)
      end

      it 'generates unique referral codes for multiple users' do
        user1 = User.from_omniauth(auth_hash)
        
        auth_hash2 = OpenStruct.new(
          uid: '67890',
          info: OpenStruct.new(
            nickname: 'testuser2',
            name: 'Test User 2',
            email: 'test2@example.com'
          ),
          credentials: OpenStruct.new(
            token: 'github_token_456'
          ),
          extra: OpenStruct.new(
            raw_info: OpenStruct.new(
              login: 'testuser2',
              public_repos: 5
            )
          )
        )
        
        user2 = User.from_omniauth(auth_hash2)
        
        expect(user1.referral_code).not_to eq(user2.referral_code)
      end

      it 'handles concurrent user creation without referral code conflicts' do
        # Simulate race condition by stubbing User.count to return same value for each call
        original_count = User.count
        allow(User).to receive(:count).and_return(original_count)
        
        # Create multiple users concurrently (simulated)
        users = []
        5.times do |i|
          auth = OpenStruct.new(
            uid: "concurrent_user_#{i}_#{Time.current.to_f}_#{rand(10000)}",  # Ensure unique github_id
            info: OpenStruct.new(
              nickname: "concurrent_testuser#{i}",
              name: "Concurrent Test User #{i}",
              email: "concurrent_test#{i}@example.com"
            ),
            credentials: OpenStruct.new(
              token: "concurrent_token#{i}"
            ),
            extra: OpenStruct.new(
              raw_info: OpenStruct.new(
                login: "concurrent_testuser#{i}",
                public_repos: i
              )
            )
          )
          
          # This should not fail even with race conditions on referral code generation
          expect { 
            users << User.from_omniauth(auth) 
          }.not_to raise_error
        end
        
        # All users should have unique referral codes
        referral_codes = users.map(&:referral_code)
        expect(referral_codes.uniq.length).to eq(referral_codes.length)
        
        # All users should be persisted
        expect(users.all?(&:persisted?)).to be true
      end
    end

    context 'when updating an existing user' do
      let!(:existing_user) do
        User.create!(
          github_id: '12345',
          username: 'oldusername',
          name: 'Old Name',
          email: 'old@example.com',
          github_access_token: 'old_token',
          github_profile: { old: 'data' },
          referral_code: 'existing_code'
        )
      end

      it 'updates the existing user with new OAuth data' do
        user = User.from_omniauth(auth_hash)
        
        expect(user.id).to eq(existing_user.id)
        expect(user.username).to eq('testuser')
        expect(user.name).to eq('Test User')
        expect(user.email).to eq('test@example.com')
        expect(user.github_access_token).to eq('github_token_123')
        expect(user.github_profile['login']).to eq('testuser')
      end

      it 'preserves the existing referral code' do
        user = User.from_omniauth(auth_hash)
        
        expect(user.referral_code).to eq('existing_code')
      end
    end
  end

  describe 'referral code generation' do
    it 'generates a referral code before creation' do
      user = User.new(
        github_id: '12345',
        username: 'testuser',
        name: 'Test User',
        email: 'test@example.com'
      )
      
      expect(user.referral_code).to be_nil
      user.save!
      expect(user.referral_code).to be_present
    end

    it 'does not override existing referral codes' do
      user = User.new(
        github_id: '12345',
        username: 'testuser',
        name: 'Test User',
        email: 'test@example.com',
        referral_code: 'custom_code'
      )
      
      user.save!
      expect(user.referral_code).to eq('custom_code')
    end
  end

  describe 'validations' do
    it 'requires github_id' do
      user = User.new(username: 'test', email: 'test@example.com')
      expect(user).not_to be_valid
      expect(user.errors[:github_id]).to include("can't be blank")
    end

    it 'requires unique github_id' do
      User.create!(github_id: '123', username: 'test1', email: 'test1@example.com')
      user = User.new(github_id: '123', username: 'test2', email: 'test2@example.com')
      expect(user).not_to be_valid
      expect(user.errors[:github_id]).to include('has already been taken')
    end

    it 'requires username' do
      user = User.new(github_id: '123', email: 'test@example.com')
      expect(user).not_to be_valid
      expect(user.errors[:username]).to include("can't be blank")
    end

    it 'requires email' do
      user = User.new(github_id: '123', username: 'test')
      expect(user).not_to be_valid
      expect(user.errors[:email]).to include("can't be blank")
    end
  end
end
