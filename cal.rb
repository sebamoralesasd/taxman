require 'cgi'
require 'date'

def add_to_google_calendar(event)
  name = event[:name]
  description = event[:description]
  start_datetime = event[:start_datetime]
  end_datetime = event[:end_datetime]
  location = event[:location]

  format_date = ->(date_string) do
    DateTime.parse(date_string)
      .to_time
      .utc
      .strftime('%Y%m%dT%H%M%SZ')
  end

  dates = "#{format_date.call(start_datetime)}/#{format_date.call(end_datetime)}"

  url = "https://www.google.com/calendar/render?action=TEMPLATE" +
    "&text=#{CGI.escape(name)}" +
    "&dates=#{dates}" +
    "&details=#{CGI.escape(description)}" +
    "&location=#{CGI.escape(location)}"

  # In Ruby, you'd typically return the URL or use a system command to open it
  # For web applications (Rails), you'd redirect to this URL
  # For desktop apps, you could use:
  # system("open", url)  # macOS
  # system("xdg-open", url)  # Linux
  # system("start", url)  # Windows

  puts "Open this URL in your browser:"
  puts url
  url
end

# Example event hash:
event = {
  name: "Team Meeting",
  description: "Weekly team sync-up",
  start_datetime: "2023-09-15T09:00:00-07:00",
  end_datetime: "2023-09-15T10:00:00-07:00",
  location: "Conference Room A"
}

# Usage:
add_to_google_calendar(event)
