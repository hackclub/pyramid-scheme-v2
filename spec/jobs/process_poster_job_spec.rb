require 'rails_helper'

RSpec.describe ProcessPosterJob, type: :job do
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
      
      it 'processes the image and queues AI analysis' do
        expect {
          described_class.perform_now(poster.id)
        }.to have_enqueued_job(AnalyzePosterImageJob).with(poster.id)
      end
      
      it 'logs the processing steps' do
        expect(Rails.logger).to receive(:info).with("ProcessPosterJob started for poster ID: #{poster.id}")
        expect(Rails.logger).to receive(:info).with("Processing image for poster #{poster.id}")
        expect(Rails.logger).to receive(:info).with("Queueing AnalyzePosterImageJob for poster #{poster.id}")
        expect(Rails.logger).to receive(:info).with("ProcessPosterJob completed for poster #{poster.id}")
        
        described_class.perform_now(poster.id)
      end
    end
    
    context 'when poster has no image' do
      it 'skips image processing and AI analysis' do
        expect {
          described_class.perform_now(poster.id)
        }.not_to have_enqueued_job(AnalyzePosterImageJob)
      end
      
      it 'logs a warning about missing image' do
        expect(Rails.logger).to receive(:warn).with("No image attached to poster #{poster.id}")
        
        described_class.perform_now(poster.id)
      end
    end
    
    it 'always calls award_poster_ticket' do
      expect_any_instance_of(described_class).to receive(:award_poster_ticket).with(poster)
      
      described_class.perform_now(poster.id)
    end
  end
end
