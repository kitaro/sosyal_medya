# Sosyal Medya Backend (Ruby on Rails 8.1 API)

## Tech Stack
- **Ruby 3.3+** / **Rails 8.1** (API-only)
- **PostgreSQL 16+** (JSONB, trigram GIN, regexp_replace)
- **Solid Queue** for background jobs (DB-backed, no Redis required)
- **Solid Cable** for WebSocket in production (DB-backed ActionCable)
- **Active Storage** for file uploads (S3/GCS/Azure compatible)
- **Pundit** for policy-based authorization
- **Rack::Attack** for rate limiting
- **bcrypt** for password hashing and token storage

## Installation

```bash
git clone <repo-url>
cd sosyal_medya
bundle install
rails db:create db:migrate db:seed
rails server  # localhost:3000
```

## Requirements
- Ruby 3.3+
- Rails 8.1
- PostgreSQL 16+
- Node.js (for Active Storage previews, optional)

## Configuration

### Environment Variables
- `DATABASE_URL` — PostgreSQL connection string
- `RAILS_MASTER_KEY` — Credentials decryption key
- `OPENAI_API_KEY` — Content moderation (OpenAI API)
- `GOOGLE_CLOUD_VISION_KEY` — Image moderation (optional)

### CORS
Configure allowed origins in `config/initializers/cors.rb` (default: `localhost:5173`)

### Rate Limiting
Configure in `config/initializers/rack_attack.rb`:
- General API: configurable per IP
- Message sending: 30/min per IP, 10/min per user+conversation
- Emoji reactions: 30/min per user

## Project Structure

```
app/
├── channels/          # ActionCable (2 channel)
│   ├── conversation_channel.rb      # Mesaj, typing, read, reaction events
│   └── user_notification_channel.rb # DM, request, permission events
├── controllers/
│   ├── concerns/      # 3 concern (feed_query, geo_locatable, privacy_checkable)
│   └── api/v1/        # 28 user controller + 9 admin controller
├── models/            # 36 model (+ 1 concern) + 3 engine model
├── policies/          # 6 Pundit policy + 1 engine policy
├── serializers/       # 7 serializer module + 1 engine serializer
├── services/          # 10 service
│   ├── block_service.rb
│   ├── content_moderation_service.rb
│   ├── follow_service.rb
│   ├── hashtag_service.rb
│   ├── notification_service.rb
│   ├── link_preview_service.rb
│   ├── suspicious_domain_detector.rb
│   ├── link_report_threshold_checker.rb
│   ├── health_based_flag_service.rb
│   └── feed/post_interleaver.rb
└── jobs/              # 7 job (+1 base)
    ├── broadcast_dm_permission_job.rb
    ├── fetch_link_preview_job.rb
    ├── link_health_check_job.rb
    ├── moderation_job.rb
    ├── notify_job.rb
    ├── notify_mentions_job.rb
    └── notify_reposters_job.rb

engines/
└── nexus_entities/    # Rails Engine — Entity system (company, place, event, project)
    ├── app/controllers/nexus_entities/api/v1/  # 3 controller
    ├── app/models/nexus_entities/              # 3 model
    ├── app/policies/nexus_entities/            # 1 policy
    └── app/serializers/nexus_entities/         # 1 serializer
```

## API Overview (106+ endpoints)

| Category | Endpoints | Description |
|----------|-----------|-------------|
| Auth & Account | 10 | Login, register, email verification, password reset |
| User Profile | 8 | Profile CRUD, followers, following, stats |
| Content | 12 | Posts CRUD, like, repost, bookmark, analytics |
| Comments | 4 | Comment CRUD with @mentions |
| Social | 5 | Follow/unfollow, follow requests |
| Messaging | 18 | Conversations, messages, reactions, DM requests |
| Search & Discover | 10 | Unified search, trending, hashtags |
| Notifications | 6 | 13 notification types, read/unread |
| Feed | 3 | Following feed, discover with engagement scoring |
| Link Safety | 2 | Link click tracking, user reports |
| Settings | 2 | User preferences |
| Reports | 1 | Content/user reporting |
| NEXUS Entities | 11 | Entity CRUD, members, connections (Rails Engine) |
| Admin - General | 18 | Users, posts, categories, hashtags, reports, logs |
| Admin - Link Safety | 17 | Stats, blacklist, health checks, CSV export |

Main endpoints prefixed with `/api/v1/`. Admin endpoints under `/api/v1/admin/`. NEXUS engine under `/nexus/api/v1/`.

## Database (37+ tables, 69 migrations)

- **User domain:** users, user_profiles, user_preferences, user_stats, user_tokens, user_login_logs, username_histories
- **Content domain:** posts, post_images, post_media, post_categories, post_events, post_hashtags, comments, categories, hashtags
- **Interaction domain:** likes, reposts, bookmarks, followships, blocks
- **Messaging domain:** conversations, conversation_participants, messages, message_images, message_reactions
- **Link safety domain:** link_clicks, link_health_checks, link_reports, blacklisted_domains
- **Moderation domain:** reports, user_warnings, content_moderations, admin_action_logs
- **NEXUS entities (engine):** nexus_entities_entities, nexus_entities_entity_memberships, nexus_entities_entity_connections

## Modules

| # | Module | Description |
|---|--------|-------------|
| 1 | **Auth & Account** | Register, login, email verification, password reset, session management, geo-location login logs |
| 2 | **Posts** | Text + image posts, categories, visibility (public/followers/private), edit history, hashtags |
| 3 | **Interactions** | Like, comment, repost (quote), bookmark collections, @mentions |
| 4 | **Follow & Block** | Follow/unfollow, follow requests (private accounts), mutual follow detection, user blocking |
| 5 | **Messaging** | 1-1 and group chat via WebSocket, message requests, typing indicators, read receipts, emoji reactions, image attachments |
| 6 | **Notifications** | 13 notification types (like, comment, follow, mention, DM request, moderation warnings...), real-time delivery, preference-based filtering |
| 7 | **Discover & Search** | Unified search (users, posts, categories), trending content, engagement-based discover feed, hashtag browsing |
| 8 | **Reports** | User/content reporting with reason categories, admin review workflow |
| 9 | **Link Safety** | 4-layer system: heuristic pattern detection, domain blacklist, user reports with thresholds, passive health checks |
| 10 | **Content Moderation** | Local profanity filter (sync) + OpenAI text analysis + Google Cloud Vision image analysis (async), auto soft-delete + user warning |
| 11 | **Admin Panel** | User management (suspend/activate/delete), content moderation, category/hashtag management, link safety dashboard, CSV exports, action logs |
| 12 | **NEXUS Entities** | Modular entity system (company, place, event, project) as Rails Engine, memberships, inter-entity connections |
| 13 | **Infrastructure** | Solid Queue (DB-backed jobs), Solid Cable (DB-backed WebSocket), Active Storage, Rack::Attack rate limiting, Pundit authorization |

## Key Features

- **Authentication:** Session-based with cookie auth, email verification, geo-location tracking
- **Real-time messaging:** WebSocket via ActionCable (1-1 and group), message requests, typing indicators, read receipts
- **Content moderation:** Local profanity filter (sync) + OpenAI + Google Vision (async via ModerationJob)
- **Link safety:** 4-layer system — heuristic pattern detection, domain blacklist, user reports with thresholds, passive health checks
- **Feed algorithm:** Raw SQL UNION (posts + reposts), engagement score ranking, post interleaver for diversity
- **Internationalization:** Category translations via PostgreSQL JSONB
- **Performance:** Counter caches, AR subqueries (no pluck), trigram GIN indexes, atomic rate limiting, Intersection Observer-driven pagination

## Documentation

Detailed documentation in `docs/`:

| File | Content |
|------|---------|
| [technical-overview.md](docs/technical-overview.md) | Full architecture, endpoint inventory, database schema, frontend |
| [link-safety-system.md](docs/link-safety-system.md) | 4-layer link safety: models, services, jobs, admin API |
| [services-and-jobs.md](docs/services-and-jobs.md) | All services and background jobs: API, constants, flows |
| [about.md](docs/about.md) | Project introduction (non-technical) |
| [infrastructure-budget.md](docs/infrastructure-budget.md) | Infrastructure cost analysis |

## Development

```bash
# Start server
rails server

# Run console
rails console

# Run migrations
rails db:migrate

# Check routes
rails routes | grep api
```

## Frontend

The frontend is a separate React 18 + TypeScript + Tailwind 4 application.
See the [frontend repository](../sosyal-medya-frontend) for setup instructions.

- Frontend dev server: http://localhost:5173
- Backend API: http://localhost:3000/api/v1
- WebSocket: ws://localhost:3000/cable
