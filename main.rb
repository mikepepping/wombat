require_relative 'src/providers/openai_provider'
require_relative 'src/tools/bash_tool'
require_relative 'src/tools/web_tool'
require_relative 'src/ui/tui'
require_relative 'src/application'

require 'dotenv'
Dotenv.load

tools = [
  BashTool.new,
  WebTool.new
]

def get_api_key
  ENV['WOMBAT_OPENAI_API_KEY']
end

def get_openai_endpoint
  ENV['WOMBAT_OPENAI_ENDPOINT']
end

def get_model
  ENV['WOMBAT_MODEL']
end

provider = OpenaiProvider.new(
  get_openai_endpoint,
  get_model,
  api_key_accessor: method(:get_api_key)
)

ui = TUI.new
app = Application.new(provider, ui:, tools:)
app.run

puts "Finished"
