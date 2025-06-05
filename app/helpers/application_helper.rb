module ApplicationHelper
  def event_url
    ENV['EVENT_URL'] || 'https://highseas.hackclub.com'
  end
end
