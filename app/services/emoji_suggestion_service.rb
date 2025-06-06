require 'tempfile'

class EmojiSuggestionService
  def initialize(name:, image_file: nil, used_emojis: [])
    @name = name
    @image_file = image_file
    @used_emojis = used_emojis
  end
  
  def call
    prompt = build_prompt
    
    begin
      # Use GPT-4.1-mini (vision capable) for image analysis
      chat = RubyLLM.chat(model: "gpt-4.1-mini")
      
      if @image_file
        # Create a temporary file path for RubyLLM
        temp_path = save_temp_image
        response = chat.ask(prompt, with: temp_path)
        # Clean up temp file
        File.delete(temp_path) if File.exist?(temp_path)
      else
        response = chat.ask(prompt)
      end
      
      extract_emoji_from_response(response.content)
    rescue => e
      Rails.logger.error "OpenAI API error: #{e.message}"
      fallback_emoji
    end
  end
  
  private
  
  def build_prompt
    prompt = "You are an emoji suggestion expert. Based on the prize name \"#{@name}\""
    
    if @image_file.present?
      prompt += " and the attached image of the prize"
    end
    
    prompt += ", suggest a single relevant emoji that best represents this prize. Think about what the prize is, its function, and how it might be used or appreciated by the recipient. Also think about the prize's existing brand when considering emoji to use. Ex. Flipper Zero has a dolphin mascot, so pick a dolphon"
    
    if @used_emojis.any?
      prompt += " IMPORTANT: Do NOT suggest any of these already used emojis: #{@used_emojis.join(', ')}"
    end
    
    prompt += "\n\nRules:\n"
    prompt += "- Look carefully at the image to understand what the prize actually is\n"
    prompt += "- Return ONLY the emoji character, nothing else\n"
    prompt += "- Choose an emoji that clearly relates to the specific prize shown\n"
    prompt += "- Avoid generic emojis like ⭐ 🎁 🏆 unless they're specifically relevant\n"
    prompt += "- Be creative but appropriate\n"
    prompt += "- Make sure the emoji is unique and hasn't been used before\n"
    
    prompt
  end
  
  def save_temp_image
    return nil unless @image_file
    
    # Create a temporary file with the original extension
    extension = File.extname(@image_file.original_filename)
    temp_file = Tempfile.new(['prize_image', extension])
    temp_file.binmode
    temp_file.write(@image_file.read)
    temp_file.close
    
    # Rewind the original file for any other uses
    @image_file.rewind
    
    temp_file.path
  end
  
  def extract_emoji_from_response(response)
    # Extract just the emoji from the response
    emoji = response.strip
    
    # Validate it's actually an emoji (basic check)
    if emoji.length <= 4 && emoji.match?(/\p{Emoji}/)
      emoji
    else
      fallback_emoji
    end
  end
  
  def fallback_emoji
    # Enhanced fallback based on prize name keywords
    name_lower = @name.downcase
    
    fallback_options = {
      /ipad|tablet/ => "📱",
      /laptop|computer|macbook/ => "💻", 
      /phone|iphone/ => "📱",
      /watch|apple watch/ => "⌚",
      /headphones|airpods|audio/ => "🎧",
      /camera/ => "📷",
      /keyboard/ => "⌨️",
      /mouse/ => "🖱️",
      /speaker/ => "🔊",
      /drone/ => "🚁",
      /robot/ => "🤖",
      /game|gaming/ => "🎮",
      /book/ => "📚",
      /shirt|clothing/ => "👕",
      /sticker/ => "🏷️",
      /card|gift/ => "💳",
      /nintendo|switch/ => "🎮",
      /apple/ => "🍎",
      /coffee|espresso/ => "☕",
      /mug|cup/ => "☕",
      /bag|backpack/ => "🎒",
      /pen|pencil/ => "✏️"
    }
    
    fallback_options.each do |pattern, emoji|
      if name_lower.match?(pattern) && !@used_emojis.include?(emoji)
        return emoji
      end
    end
    
    # Last resort - return a generic emoji that's not used
    generic_options = ["🎯", "✨", "🎪", "🎨", "🚀", "⚡", "🔥", "💫", "🌟", "🎈", "🔮", "💎", "🎭", "🎲"]
    generic_options.find { |emoji| !@used_emojis.include?(emoji) } || "🎁"
  end
end
