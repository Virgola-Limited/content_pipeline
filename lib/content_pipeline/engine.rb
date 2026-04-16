module ContentPipeline
  class Engine < ::Rails::Engine
    # Register engine migrations with the host app.
    # Rails' built-in :append_migrations initializer doesn't fire reliably for
    # local-path gems, so we add the path explicitly here.
    initializer "content_pipeline.migrations", before: :load_config_initializers do |app|
      migrations_path = Engine.root.join("db/migrate").to_s
      unless app.config.paths["db/migrate"].to_a.include?(migrations_path)
        app.config.paths["db/migrate"].concat([migrations_path])
      end
    end

    # Prevent Zeitwerk from trying to autoload Active Admin DSL files —
    # they use `ActiveAdmin.register` blocks, not standard constant definitions.
    # Active Admin resources are registered separately below.
    initializer "content_pipeline.zeitwerk" do
      admin_path = Engine.root.join("app/admin")
      Rails.autoloaders.each { |al| al.ignore(admin_path) }
    end

    # Add engine's admin resources to Active Admin's load path.
    # Runs before load_config_initializers so the path is in place
    # before the host app's active_admin.rb initializer runs.
    initializer "content_pipeline.active_admin", before: :load_config_initializers do
      if defined?(ActiveAdmin)
        admin_path = Engine.root.join("app/admin").to_s
        ActiveAdmin.application.load_paths.unshift(admin_path)
      end
    end
  end
end
