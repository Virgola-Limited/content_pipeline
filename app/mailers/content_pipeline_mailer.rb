class ContentPipelineMailer < ActionMailer::Base
  default from: "noreply@auratepulse.com"

  def daily_digest(published_items:, pending_count:, review_url:)
    @published_items = published_items
    @pending_count   = pending_count
    @review_url      = review_url

    subject = if @published_items.any? && @pending_count > 0
      "#{@published_items.size} published yesterday · #{@pending_count} pending review"
    elsif @published_items.any?
      "#{@published_items.size} item#{"s" unless @published_items.size == 1} published yesterday"
    elsif @pending_count > 0
      "#{@pending_count} item#{"s" unless @pending_count == 1} waiting — nothing published yesterday"
    else
      "Content pipeline — nothing published, nothing pending"
    end

    mail(to: ContentPipeline.config.admin_email, subject: subject)
  end

  def new_items_digest(new_count:, review_url:)
    @new_count  = new_count
    @review_url = review_url

    mail(
      to:      ContentPipeline.config.admin_email,
      subject: "#{new_count} new content item#{"s" unless new_count == 1} ready for review"
    )
  end
end
