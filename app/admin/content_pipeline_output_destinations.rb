ActiveAdmin.register ContentPipeline::OutputDestination, as: "ContentPipelineOutputDestination" do
  menu label: "Output Destinations", parent: "Content Pipeline"

  filter :name
  filter :active

  index do
    selectable_column
    id_column
    column :name
    column :api_url
    column :active
    column :created_at
    actions
  end

  show do
    attributes_table do
      row :name
      row :api_url
      row :active
      row :created_at
    end
    attributes_table do
      row :site_slug
      row :destination_type
      row :auto_approve
      row :stagger_minutes
    end
    if resource.prompt_template.present?
      panel "Prompt Template" do
        pre resource.prompt_template
      end
    end
  end

  permit_params :name, :api_url, :api_key_encrypted, :prompt_template, :active, :site_slug

  form do |f|
    f.inputs do
      f.input :name
      f.input :api_url
      f.input :api_key_encrypted, label: "API Key", hint: "Stored as-is for now. Will be encrypted in a future phase."
      f.input :prompt_template, as: :text, input_html: { rows: 10 },
              hint: "Use {{headline}}, {{raw_content}}, {{source_name}} as placeholders."
      f.input :site_slug, hint: "Slug of the site this destination belongs to (e.g. 'ratepulse', 'directorpulse'). Used to route tweets to the correct Twitter account."
      f.input :active
    end
    f.actions
  end
end
