require_relative 'session'
require 'faraday'

class Application
  COMMANDS = {
    '/exit' => :handle_exit,
    '/clear' => :handle_clear
  }.freeze

  def initialize(provider, ui:, tools: [])
    @session = Session.new(provider, tools:)
    @ui = ui
    @continue = true
  end

  def run
    @ui.start do
      @ui.render_history(@session.history)
      @ui.update_status(token_count: @session.usage.total)

      while @continue
        content = @ui.read_input&.strip
        break unless content
        next if content.empty?

        if COMMANDS.key?(content)
          send(COMMANDS[content])
        else
          process_chat(content)
        end
      end
    end
  end

  private

  def process_chat(content)
    @session.chat(content) do |_msg|
      @ui.render_history(@session.history)
      @ui.update_status(token_count: @session.usage.total)
    end
  rescue Interrupt
    @ui.show_notice('Session interrupted by user (Ctrl+C)')
  rescue Faraday::Error => e
    if e.is_a?(Faraday::TimeoutError) || e.message.include?('Connection refused') || e.message.include?('Operation timed out')
      @ui.show_notice("Network error or request timeout: #{e.message}")
    else
      @ui.show_notice("API connection error: #{e.message} - session state preserved")
    end
  end

  def handle_clear
    @session.clear
    @ui.render_history(@session.history)
    @ui.update_status(token_count: @session.usage.total)
    @ui.show_notice('Session cleared')
  end

  def handle_exit
    @continue = false
  end
end
