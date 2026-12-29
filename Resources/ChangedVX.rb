# The desktop statistics plug-in loads a Windows DLL as data during
# initialization. On iOS expose its offline state without starting Steam.
# Only replace this game's matching section in the in-memory script table.
section = $RGSS_SCRIPTS.find do |s|
  s[1] == "steam" && s[3].to_s.include?("class SteamUserStatsLite")
end
if section
  section[3] = <<'IOS_STATS'
class SteamUserStatsLite
  def self.instance
    @instance ||= new
  end

  def self.restart_app_if_necessary(*args)
    false
  end

  def initialize(*args); end
  def update(*args); end
  def shutdown; end

  [:initted?, :is_subscribed, :is_dlc_installed, :request_current_stats,
   :set_stat, :update_avg_rate_stat, :get_achievement, :set_achievement,
   :clear_achievement, :reset_all_stats].each do |name|
    define_method(name) { |*args| false }
  end

  def get_stat_int(*args); 0; end
  def get_stat_float(*args); 0.0; end
  def get_num_achievements; 0; end
  def get_achievement_and_unlock_time(*args); [false, 0]; end
  def get_achievement_display_attribute(*args); ""; end
  def get_achievement_name(*args); ""; end
end
IOS_STATS
  System.puts("[Changed] Steam statistics unavailable on iOS")
end

# RunMode sends an unbound scancode instead of Shift. Only report it as
# the held dash button outside message windows, including number entry.
module ChangedRunInput
    def press?(button)
        return true if super
        return false unless button == Input::A && pressex?(:F13)
        !($game_message && $game_message.visible)
    end
end

Input.singleton_class.prepend(ChangedRunInput)
