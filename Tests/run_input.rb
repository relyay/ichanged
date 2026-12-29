# Exercise the preload with a minimal RGSS2 input module.
$RGSS_SCRIPTS = []
$game_message = Struct.new(:visible).new(false)

module Input
    A = 11
    UP = 8

    def self.press?(button)
        button == UP || (button == A && $shift)
    end

    def self.pressex?(key)
        key == :F13 && $run
    end
end

require_relative "../Resources/ChangedVX"

$run = true
raise unless Input.press?(Input::A)
$game_message.visible = true
raise if Input.press?(Input::A)
raise unless Input.press?(Input::UP)
$shift = true
raise unless Input.press?(Input::A)
$shift = false
$game_message.visible = false
raise unless Input.press?(Input::A)
$run = false
raise if Input.press?(Input::A)
puts "Run pauses during number entry, preserves physical keys and resumes afterward"
