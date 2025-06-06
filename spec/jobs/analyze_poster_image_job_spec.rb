require 'rails_helper'

RSpec.describe AnalyzePosterImageJob, type: :job do
  include ActiveJob::TestHelper
  
  let(:user) { create(:user) }
  let(:poster) { create(:poster, user: user) }
  
  describe '#perform' do
    context 'when poster has an image' do
      before do
        poster.image.attach(
          io: File.open(Rails.root.join('spec', 'fixtures', 'files', 'test_image.jpg')),
          filename: 'test_image.jpg',
          content_type: 'image/jpeg'
        )
      end
      
      context 'when poster has not been analyzed' do
        it 'calls the OpenAI analysis service' do
          expect(RubyLLM).to receive(:chat).with(model: 'gpt-4o-mini').and_return(double(ask: double(content: '{"indoor_outdoor": "indoor", "poster_detected": true, "confidence": 0.85}')))
          
          expect {
            described_class.perform_now(poster.id)
          }.to change { poster.reload.analyzed_at }.from(nil)
          
          expect(poster.reload.indoor_outdoor).to eq('indoor')
          expect(poster.reload.poster_detected).to be(true)
          expect(poster.reload.analysis_confidence).to eq(0.85)
        end
        
        it 'handles API quota errors gracefully' do
          allow(RubyLLM).to receive(:chat).and_raise(StandardError.new('You exceeded your current quota'))
          
          expect {
            described_class.perform_now(poster.id)
          }.not_to change { poster.reload.analyzed_at }
          
          expect(poster.reload.indoor_outdoor).to be_nil
          expect(poster.reload.poster_detected).to be_nil
          expect(poster.reload.analysis_confidence).to be_nil
        end
        
        it 'handles invalid JSON responses' do
          allow(RubyLLM).to receive(:chat).and_return(double(ask: double(content: 'Invalid JSON response')))
          
          expect {
            described_class.perform_now(poster.id)
          }.to change { poster.reload.analyzed_at }.from(nil)
          
          expect(poster.reload.indoor_outdoor).to eq('unknown')
          expect(poster.reload.poster_detected).to be(false)
          expect(poster.reload.analysis_confidence).to eq(0.0)
        end
      end
      
      context 'when poster has already been analyzed' do
        before do
          poster.update!(
            analyzed_at: 1.hour.ago,
            indoor_outdoor: 'outdoor',
            poster_detected: true,
            analysis_confidence: 0.9
          )
        end
        
        it 'skips analysis' do
          expect(RubyLLM).not_to receive(:chat)
          
          described_class.perform_now(poster.id)
          
          expect(poster.reload.indoor_outdoor).to eq('outdoor')
          expect(poster.reload.poster_detected).to be(true)
          expect(poster.reload.analysis_confidence).to eq(0.9)
        end
      end
    end
    
    context 'when poster has no image' do
      it 'skips analysis' do
        expect(RubyLLM).not_to receive(:chat)
        
        described_class.perform_now(poster.id)
        
        expect(poster.reload.analyzed_at).to be_nil
      end
    end
  end
end
