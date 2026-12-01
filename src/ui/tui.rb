require 'curses'
require_relative 'ui'

class TUI < UI
  INPUT_HEIGHT = 3
  STATUS_HEIGHT = 1

  # Color pair IDs
  COLOR_ROLE_USER = 1
  COLOR_ROLE_ASSISTANT = 2
  COLOR_ROLE_SYSTEM = 3
  COLOR_DIVIDER = 4

  def initialize(mode: 'execution', token_count: 0)
    @mode = mode
    @token_count = token_count
    @input_buffer = +''
    @started = false
  end

  def start
    unless @started
      Curses.init_screen
      Curses.cbreak
      Curses.noecho

      if Curses.has_colors?
        Curses.start_color
        Curses.use_default_colors
        Curses.init_pair(COLOR_ROLE_USER, Curses::COLOR_CYAN, -1)
        Curses.init_pair(COLOR_ROLE_ASSISTANT, Curses::COLOR_GREEN, -1)
        Curses.init_pair(COLOR_ROLE_SYSTEM, Curses::COLOR_YELLOW, -1)
        Curses.init_pair(COLOR_DIVIDER, Curses::COLOR_BLUE, -1)
      end

      @started = true
      build_windows
      draw_status
      draw_input
    end

    if block_given?
      begin
        yield self
      ensure
        stop
      end
    end

    self
  end

  def stop
    return unless @started

    close_windows
    Curses.close_screen unless Curses.closed?
    @started = false
  end

  def render_history(messages)
    return unless @started

    draw_history(messages)
  end

  def update_status(mode: nil, token_count: nil)
    @mode = mode unless mode.nil?
    @token_count = token_count unless token_count.nil?
    draw_status if @started
  end

  def show_notice(message)
    return unless @started

    draw_status_bar(" #{message} ")
  end

  def read_input
    raise 'TUI must be started before reading input' unless @started

    loop do
      draw_input
      ch = @input_win.getch

      case ch
      when Curses::KEY_RESIZE
        rebuild_windows
        draw_status
        draw_input
      when "\n", "\r", 10, 13, Curses::KEY_ENTER
        submitted = @input_buffer.dup
        @input_buffer.clear
        draw_input
        return submitted
      when "\x7f", "\b", 127, 8, Curses::KEY_BACKSPACE
        @input_buffer.chop!
      when "\x04", 4
        return nil if @input_buffer.empty?
      when String
        @input_buffer << ch if ch.ord >= 32
      when Integer
        @input_buffer << ch.chr(Encoding::UTF_8) if ch >= 32 && ch < 127
      end
    end
  end

  private

  def build_windows
    lines = [Curses.lines, INPUT_HEIGHT + STATUS_HEIGHT + 1].max
    cols = [Curses.cols, 10].max
    history_height = [lines - INPUT_HEIGHT - STATUS_HEIGHT, 1].max

    @history_win = Curses::Window.new(history_height, cols, 0, 0)
    @status_win = Curses::Window.new(STATUS_HEIGHT, cols, history_height, 0)
    @input_win = Curses::Window.new(INPUT_HEIGHT, cols, history_height + STATUS_HEIGHT, 0)
    @input_win.keypad(true)
  end

  def close_windows
    [@history_win, @status_win, @input_win].each { |win| win&.close }
    @history_win = @status_win = @input_win = nil
  end

  def rebuild_windows
    close_windows
    build_windows
  end

  def draw_history(messages)
    @history_win.erase
    width = [@history_win.maxx, 1].max
    height = [@history_win.maxy, 1].max

    formatted_lines = []
    messages.each_with_index do |msg, idx|
      role_str = msg.role.to_s.downcase
      color_pair = case role_str
                   when 'user' then COLOR_ROLE_USER
                   when 'assistant' then COLOR_ROLE_ASSISTANT
                   else COLOR_ROLE_SYSTEM
                   end

      formatted_lines << [:header, "◆ #{role_str.upcase}", color_pair]

      wrapped = wrap_lines(msg.content, width - 2)
      wrapped.each { |wline| formatted_lines << [:content, "  #{wline}", color_pair] }

      if idx < messages.length - 1
        formatted_lines << [:divider, "─" * [width, 2].min, COLOR_DIVIDER]
      end
    end

    visible = formatted_lines.last(height) || []

    visible.each_with_index do |item, row|
      type, text, color_pair = item
      @history_win.setpos(row, 0)
      
      has_color = Curses.has_colors?
      @history_win.attron(Curses.color_pair(color_pair) | Curses::A_BOLD) if has_color && type == :header
      @history_win.attron(Curses.color_pair(color_pair)) if has_color && type == :divider
      
      @history_win.addstr(text.slice(0, width))
      
      @history_win.attroff(Curses.color_pair(color_pair) | Curses::A_BOLD) if has_color && type == :header
      @history_win.attroff(Curses.color_pair(color_pair)) if has_color && type == :divider
    end

    @history_win.refresh
  end

  def draw_status
    draw_status_bar(" Mode: #{@mode} | Tokens: #{@token_count} ")
  end

  def draw_status_bar(text)
    @status_win.erase
    width = [@status_win.maxx, 1].max
    bar = text.slice(0, width).ljust(width)

    @status_win.setpos(0, 0)
    @status_win.attron(Curses::A_REVERSE)
    @status_win.addstr(bar)
    @status_win.attroff(Curses::A_REVERSE)
    @status_win.refresh
  end

  def draw_input
    @input_win.erase
    @input_win.box(0, 0)

    inner_width = [@input_win.maxx - 2, 1].max
    prompt = '> '
    available = [inner_width - prompt.length, 0].max
    visible_input = @input_buffer.length > available ? @input_buffer.slice(-available, available) : @input_buffer

    @input_win.setpos(1, 1)
    @input_win.addstr("#{prompt}#{visible_input}")
    @input_win.setpos(1, 1 + prompt.length + visible_input.length)
    @input_win.refresh
  end

  def wrap_lines(text, width)
    width = 1 if width < 1
    text.to_s.split("\n", -1).flat_map do |paragraph|
      next [''] if paragraph.empty?

      paragraph.scan(/.{1,#{width}}/o)
    end
  end
end
