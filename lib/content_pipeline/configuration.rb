module ContentPipeline
  class Configuration
    attr_accessor :anthropic_api_key, :twitter_api_key, :twitter_api_key_secret,
                  :twitter_access_token, :twitter_access_token_secret,
                  :admin_email, :admin_base_url
  end

  def self.config
    @config ||= Configuration.new
  end

  def self.configure
    yield config
  end
end
