class AnalyzePosterImageJob < ApplicationJob
  queue_as :default

  def perform(poster_id)
    Rails.logger.info "AnalyzePosterImageJob started for poster ID: #{poster_id}"
    poster = Poster.find(poster_id)
    
    # Skip if already analyzed
    if poster.analyzed_at.present?
      Rails.logger.info "Poster #{poster.id} already analyzed, skipping"
      return
    end
    
    # Skip if no image attached
    unless poster.image.attached?
      Rails.logger.warn "No image attached to poster #{poster.id}, skipping analysis"
      return
    end
    
    begin
      # Create a chat instance with OpenAI (vision-capable model)
      chat = RubyLLM.chat(model: 'gpt-4o-mini')
      
      # Get image path for analysis
      if poster.image.attached?
        # Generate a temporary file path from the attached image
        image_blob = poster.image.blob
        temp_file = Tempfile.new(['poster_image', File.extname(image_blob.filename.to_s)])
        
        begin
          # Download the image data to temp file
          temp_file.binmode
          temp_file.write(image_blob.download)
          temp_file.rewind
          temp_file.close
          
          # Create the analysis prompt
          prompt = build_analysis_prompt
          
          # Call the AI vision API with the image file
          response = chat.ask(prompt, with: temp_file.path)
          
          # Parse the response and extract information
          analysis_result = parse_ai_response(response.content)
          
          # Update the poster with analysis results
          poster.update!(
            indoor_outdoor: analysis_result[:indoor_outdoor],
            poster_detected: analysis_result[:poster_detected],
            properly_adhered: analysis_result[:properly_adhered],
            recommendation: analysis_result[:recommendation],
            reasoning: analysis_result[:reasoning],
            analyzed_at: Time.current
          )
          
          Rails.logger.info "AI analysis completed for poster #{poster.id}: #{analysis_result}"
          
        ensure
          # Clean up temp file
          temp_file.unlink if temp_file
        end
      end
      
    rescue => e
      Rails.logger.error "Failed to analyze poster #{poster.id}: #{e.message}"
      
      # Check if it's a quota/rate limit error
      if e.message.include?('quota') || e.message.include?('rate limit') || e.message.include?('rate_limit_exceeded')
        Rails.logger.warn "API quota/rate limit exceeded for poster #{poster.id}, will retry later"
        # Don't update analyzed_at so we can retry later
      else
        # For other errors, mark as analyzed with unknown values to prevent endless retries
        Rails.logger.error "Permanent error analyzing poster #{poster.id}, marking as analyzed with default values"
        poster.update!(
          indoor_outdoor: 'unknown',
          poster_detected: false,
          properly_adhered: false,
          recommendation: 'reject',
          reasoning: 'Error occurred during analysis',
          analyzed_at: Time.current
        )
      end
    end
  end
  
  private
  
  def build_analysis_prompt
    <<~PROMPT
      CONTEXT: We're running a program where we encourage people to put up posters (printed on 8.5 x 11 pieces of paper) in their community to promote coding and programming activities. We need your help determining if this image shows a poster that's been properly put up in their community or something else.
      
      Please analyze this image and answer these questions:
      
      1. PLACEMENT: Does this image appear to be of a poster put up indoors? Good examples would be on a bulletin board, on a wall, on a door, or anywhere else where it looks like it's intentionally and properly placed there. Does it appear to be adhered to the surface (with tape, pins, etc.) or clearly mounted/posted, rather than just placed on the ground or held up?
      
      2. POSTER IDENTIFICATION: Is this image of one of our posters? Look for an 8.5 x 11 piece of paper that talks about coding/programming and has a QR code on it.
      
      3. RECOMMENDATION: Based on your analysis, should this submission be approved or rejected? Consider whether it shows a genuine poster properly placed in a community setting.
      
      Please respond in this exact JSON format:
      {
        "indoor_outdoor": "indoor" or "outdoor" or "screenshot",
        "poster_detected": true or false,
        "properly_adhered": true or false,
        "recommendation": "approve" or "reject",
        "reasoning": "brief explanation of your decision"
      }
      
      APPROVAL CRITERIA:
      - Poster should be properly attached/adhered to a surface (not just lying around)
      - Should be an 8.5x11 paper with coding content and QR code
      - Should look like genuine community placement, not fake/staged
      - Indoor placements are perfectly acceptable (bulletin boards, walls, doors, etc.)
    PROMPT
  end
  
  def parse_ai_response(response)
    # Try to extract JSON from the response
    json_match = response.match(/\{.*\}/m)
    
    if json_match
      begin
        parsed = JSON.parse(json_match[0])
        {
          indoor_outdoor: parsed["indoor_outdoor"]&.downcase,
          poster_detected: !!parsed["poster_detected"],
          properly_adhered: !!parsed["properly_adhered"],
          recommendation: parsed["recommendation"]&.downcase,
          reasoning: parsed["reasoning"]
        }
      rescue JSON::ParserError
        # Fallback if JSON parsing fails
        default_analysis_result
      end
    else
      # Fallback if no JSON found
      default_analysis_result
    end
  end
  
  def default_analysis_result
    {
      indoor_outdoor: "unknown",
      poster_detected: false,
      properly_adhered: false,
      recommendation: "reject",
      reasoning: "Unable to analyze image properly"
    }
  end
end
