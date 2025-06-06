module ApplicationHelper
  def event_url
    ENV['EVENT_URL'] || 'https://highseas.hackclub.com'
  end
  
  def prize_gradient_classes(index)
    gradients = [
      "from-gray-800 to-gray-600",      # Dark for tech items
      "from-gray-100 to-gray-300",      # Light for tablets/iPads
      "from-green-500 to-green-700",    # Green for Raspberry Pi
      "from-purple-500 to-pink-500"     # Purple/pink for swag
    ]
    gradients[index % gradients.length]
  end
  
  def card_border_class(status)
    case status
    when 'affordable'
      'border-green-300'
    when 'almost'
      'border-amber-300'
    when 'dream'
      'border-purple-300'
    else
      'border-gray-200'
    end
  end
  
  def status_badge(status, tickets_needed)
    case status
    when 'affordable'
      content_tag(:span, '✅ Available', 
                  class: 'bg-green-100 text-green-800 text-xs font-medium px-2 py-1 rounded-full')
    when 'almost'
      content_tag(:span, "#{format_tickets(tickets_needed)} more", 
                  class: 'bg-amber-100 text-amber-800 text-xs font-medium px-2 py-1 rounded-full')
    when 'dream'
      content_tag(:span, "#{format_tickets(tickets_needed)} more", 
                  class: 'bg-purple-100 text-purple-800 text-xs font-medium px-2 py-1 rounded-full')
    else
      content_tag(:span, 'Coming Soon', 
                  class: 'bg-gray-100 text-gray-800 text-xs font-medium px-2 py-1 rounded-full')
    end
  end
  
  def format_tickets(amount)
    return 0 if amount.nil?
    
    if amount == amount.to_i
      amount.to_i
    else
      amount.to_f
    end
  end
end
