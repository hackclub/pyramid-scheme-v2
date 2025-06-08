FactoryBot.define do
  factory :poster_template do
    association :campaign
    active { true }
    qr_x { 100 }
    qr_y { 200 }
    qr_width { 50 }
    
    after(:build) do |poster_template|
      poster_template.pdf.attach(
        io: File.open(Rails.root.join('spec', 'fixtures', 'files', 'poster_template.pdf')),
        filename: 'poster_template.pdf',
        content_type: 'application/pdf'
      )
    end
  end
end
