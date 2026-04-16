# ContentPipeline

A namespaced subsystem for monitoring input sources (RSS feeds, webhooks),
transforming content via Claude API, and publishing approved drafts to configured
output destinations (e.g. RatePulse blog API, RateMyFlat blog API).

Currently hosted inside the finpulse Rails app. Designed to be extracted into a
standalone app when it outgrows this deployment.

---

## Architecture

```
Input sources                   Pipeline                        Output
─────────────────               ─────────────────────────       ──────────────────
RSS feeds        ─────────────► ContentPipeline::Item           POST /api/v1/posts
Rate change hook ─────────────► (pending → approved) ─────────► auratepulse.com
Webhook receiver ─────────────►  Active Admin review UI         ratemyflat.org.nz
```

---

## Namespace boundary

All code lives under `ContentPipeline::` and must be **self-contained**:

- No references to finpulse-specific models (`Lender`, `Site`, `TermDepositRate`, etc.)
- The only coupling point into finpulse is `ContentPipeline::Item.push(...)`, called when a rate changes
- Output destinations are plain HTTP endpoints — the pipeline doesn't know what's on the other side

### Directory layout

All code lives inside `content_pipeline/` using an engine-style layout. Nothing is
scattered across the main `app/` directories.

```
content_pipeline/
  app/
    models/content_pipeline/    ← models
    services/content_pipeline/  ← service objects
    jobs/content_pipeline/      ← background jobs
    admin/                      ← Active Admin resources
  db/
    migrate/                    ← migrations
  README.md                     ← you are here
```

Finpulse wires it in via `config/application.rb`:
```ruby
Dir[root.join("content_pipeline/app/*/")].each do |path|
  config.autoload_paths << path
  config.eager_load_paths << path
end
config.paths["db/migrate"] << "content_pipeline/db/migrate"
```

And `config/initializers/active_admin.rb`:
```ruby
config.load_paths += [Rails.root.join("content_pipeline/app/admin").to_s]
```

This is essentially a Rails Engine without the wrapper — extraction to a gem is
straightforward when the time comes.

### Known exceptions to self-containment

Two finpulse-wide Rails config files must reference ContentPipeline because there
is no mechanism to split them:

- **`config/recurring.yml`** — SolidQueue reads a single file. The `PollRssFeedsJob`
  schedule entry is marked with a comment for easy removal on extraction.
- **`config/application.rb`** — registers `content_pipeline/db/migrate` as a migration
  path, and requires `content_pipeline/lib/content_pipeline/configuration`.

### Configuration

ContentPipeline is configured from the host app via `ContentPipeline.configure`. No
credentials or environment-specific values live inside the pipeline itself.

Finpulse sets this up in `config/initializers/content_pipeline.rb`. On extraction,
replace that initializer with equivalent config in the new app.

```ruby
ContentPipeline.configure do |config|
  config.anthropic_api_key             = "..."
  config.twitter_api_key               = "..."
  config.twitter_api_key_secret        = "..."
  config.twitter_access_token          = "..."
  config.twitter_access_token_secret   = "..."
end
```

---

## Data model

### content_pipeline_input_sources
Configured RSS feeds or webhook receivers to poll/receive content from.

| Column | Type | Notes |
|---|---|---|
| name | string | Human label |
| feed_url | string | RSS feed URL (nil for webhook sources) |
| source_type | string | `rss` or `webhook` |
| active | boolean | Inactive sources are skipped by the poller |

### content_pipeline_output_destinations
Target sites that receive approved content via HTTP POST.

| Column | Type | Notes |
|---|---|---|
| name | string | Human label |
| api_url | string | e.g. `https://auratepulse.com/api/v1/posts` |
| api_key_encrypted | string | API key for the destination |
| active | boolean | |

### content_pipeline_items
Each piece of content moving through the pipeline.

| Column | Type | Notes |
|---|---|---|
| headline | string | Original title from source |
| url | string | Source URL — used for deduplication |
| source_name | string | Denormalised label from input source |
| raw_content | text | Original content from feed |
| ai_draft_title | string | Claude-generated title |
| ai_draft_body | text | Claude-generated blog body |
| ai_draft_excerpt | text | Claude-generated excerpt |
| status | string | `pending` / `approved` / `rejected` / `published` |
| input_source_id | fk | Nullable — nil for manually created items |
| output_destination_id | fk | Set at approval time |
| published_at | datetime | Set when published to destination |

---

## Build phases

- [x] Phase 1 — Tables, models, Active Admin review UI (approve/reject)
- [x] Phase 2 — RSS feed polling job (`ContentPipeline::PollRssFeedsJob`, runs daily at 6am)
- [x] Phase 3 — Claude transform service (`TransformContentService` + `TransformContentJob`, uses `claude-opus-4-6`)
- [x] Phase 4 — Publish service (`PublishContentService`, POSTs to output destination; finpulse receives at `POST /api/v1/posts`)
- [ ] Phase 5 — Rate change hook (one-liner in finpulse's `DetectRateChangesService`)

---

## Entry points

### Ingest an item manually (e.g. from a rate change event)
```ruby
ContentPipeline::Item.push(
  headline: "ANZ raises 12-month term deposit rate to 5.10%",
  url: nil,
  source_name: "RatePulse rate change"
)
```

### Trigger the RSS poller manually (e.g. from Rails console)
```ruby
ContentPipeline::PollRssFeedsJob.perform_now
```

---

## Extraction checklist

When moving to a standalone app:

- [ ] Move the entire `content_pipeline/` directory to the new repo
- [ ] Remove `config.paths["db/migrate"] << "db/content_pipeline/migrate"` from finpulse `application.rb`
- [ ] Remove `poll_rss_feeds` entry from finpulse `config/recurring.yml`
- [ ] Replace `ContentPipeline::Item.push(...)` call in finpulse with an HTTP webhook POST
- [ ] Add auth to the new app's admin
