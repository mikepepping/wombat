class UI
  def initialize
    raise NotImplementedError, 'Cannot instantiate base class'
  end

  def start
    raise NotImplementedError
  end

  def stop
    raise NotImplementedError
  end

  def render_history(messages)
    raise NotImplementedError
  end

  def read_input
    raise NotImplementedError
  end

  def update_status(mode: nil, token_count: nil)
    raise NotImplementedError
  end

  def show_notice(message)
    raise NotImplementedError
  end
end
