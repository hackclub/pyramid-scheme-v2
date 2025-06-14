class PosterAnalysisService
  def initialize(poster)
    @poster = poster
  end

  def call
    return default_analysis_result unless @poster.image.attached?

    begin
      # Create a chat instance with OpenAI (vision-capable model)
      chat = RubyLLM.chat(model: 'gpt-4o-mini')
      
      # Generate a temporary file path from the attached image
      image_blob = @poster.image.blob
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
        parse_ai_response(response.content)
        
      ensure
        # Clean up temp file
        temp_file.unlink if temp_file
      end
      
    rescue => e
      Rails.logger.error "Failed to analyze poster #{@poster.id}: #{e.message}"
      default_analysis_result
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
