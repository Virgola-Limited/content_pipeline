Gem::Specification.new do |s|
  s.name        = "content_pipeline"
  s.version     = "0.1.0"
  s.authors     = ["Chris Toynbee"]
  s.summary     = "AI-powered content pipeline: RSS ingestion, Claude transform, publish to blog/Twitter"
  s.description = "Self-contained Rails engine for monitoring RSS sources, transforming content via Claude, and publishing to output destinations."

  s.files = Dir["{app,lib,db}/**/*"]

  s.add_dependency "railties", ">= 7.1"
  s.add_dependency "activerecord", ">= 7.1"
  s.add_dependency "activejob", ">= 7.1"
  s.add_dependency "actionmailer", ">= 7.1"
  s.add_dependency "anthropic", "~> 1.25"
  s.add_dependency "x"
  s.add_dependency "rss"
  s.add_dependency "sentry-ruby"
end
