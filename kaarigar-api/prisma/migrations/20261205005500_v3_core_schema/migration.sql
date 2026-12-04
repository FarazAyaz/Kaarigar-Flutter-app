-- Phase 1 v3 additive migration (categories, booking statuses, worker/booking/review extensions, PriceOffer, Message, ReviewFlag, AiCache)

-- AlterEnum Category
ALTER TYPE "Category" ADD VALUE IF NOT EXISTS 'ac';
ALTER TYPE "Category" ADD VALUE IF NOT EXISTS 'mechanic';

-- AlterEnum BookingStatus
ALTER TYPE "BookingStatus" ADD VALUE IF NOT EXISTS 'on_the_way';
ALTER TYPE "BookingStatus" ADD VALUE IF NOT EXISTS 'in_progress';
ALTER TYPE "BookingStatus" ADD VALUE IF NOT EXISTS 'cancelled';
ALTER TYPE "BookingStatus" ADD VALUE IF NOT EXISTS 'expired';

-- CreateEnums
DO $$ BEGIN
  CREATE TYPE "Urgency" AS ENUM ('now', 'today', 'scheduled');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
  CREATE TYPE "DeclineReason" AS ENUM ('too_far', 'busy', 'wrong_trade', 'price_low', 'other');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
  CREATE TYPE "OfferStatus" AS ENUM ('pending', 'accepted', 'rejected', 'countered');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
  CREATE TYPE "MessageType" AS ENUM ('text', 'voice', 'offer', 'system');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
  CREATE TYPE "FlagType" AS ENUM ('fake_review', 'abusive_voice', 'price_too_high', 'other');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
  CREATE TYPE "FlagSeverity" AS ENUM ('low', 'medium', 'high');
EXCEPTION WHEN duplicate_object THEN null; END $$;

DO $$ BEGIN
  CREATE TYPE "FlagStatus" AS ENUM ('open', 'removed', 'kept', 'messaged');
EXCEPTION WHEN duplicate_object THEN null; END $$;

-- AlterTable users
ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "language_pref" TEXT NOT NULL DEFAULT 'en';

-- AlterTable worker_profiles
ALTER TABLE "worker_profiles"
  ADD COLUMN IF NOT EXISTS "is_available" BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS "experience_years" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS "profile_photo_url" TEXT,
  ADD COLUMN IF NOT EXISTS "work_photo_urls" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  ADD COLUMN IF NOT EXISTS "ai_review_summary" TEXT,
  ADD COLUMN IF NOT EXISTS "ai_review_summary_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "jobs_completed" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS "on_time_percent" INTEGER,
  ADD COLUMN IF NOT EXISTS "trust_score" INTEGER NOT NULL DEFAULT 50,
  ADD COLUMN IF NOT EXISTS "is_suspended" BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS "language_pref" TEXT NOT NULL DEFAULT 'ur';

CREATE INDEX IF NOT EXISTS "worker_profiles_is_available_idx" ON "worker_profiles"("is_available");
CREATE INDEX IF NOT EXISTS "worker_profiles_is_suspended_idx" ON "worker_profiles"("is_suspended");

-- AlterTable bookings
ALTER TABLE "bookings"
  ADD COLUMN IF NOT EXISTS "urgency" "Urgency" NOT NULL DEFAULT 'scheduled',
  ADD COLUMN IF NOT EXISTS "price_min" INTEGER,
  ADD COLUMN IF NOT EXISTS "price_max" INTEGER,
  ADD COLUMN IF NOT EXISTS "agreed_price" INTEGER,
  ADD COLUMN IF NOT EXISTS "start_code" TEXT,
  ADD COLUMN IF NOT EXISTS "start_code_attempts" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS "photo_urls" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  ADD COLUMN IF NOT EXISTS "voice_note_url" TEXT,
  ADD COLUMN IF NOT EXISTS "voice_transcript" TEXT,
  ADD COLUMN IF NOT EXISTS "ai_diagnosis" JSONB,
  ADD COLUMN IF NOT EXISTS "request_expires_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "accepted_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "started_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "completed_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "cancelled_at" TIMESTAMP(3),
  ADD COLUMN IF NOT EXISTS "cancel_reason" TEXT,
  ADD COLUMN IF NOT EXISTS "decline_reason_code" "DeclineReason",
  ADD COLUMN IF NOT EXISTS "cash_received" INTEGER,
  ADD COLUMN IF NOT EXISTS "completion_photo_url" TEXT,
  ADD COLUMN IF NOT EXISTS "eta_minutes" INTEGER;

CREATE INDEX IF NOT EXISTS "bookings_request_expires_at_idx" ON "bookings"("request_expires_at");

-- AlterTable reviews
ALTER TABLE "reviews"
  ADD COLUMN IF NOT EXISTS "quality_rating" INTEGER,
  ADD COLUMN IF NOT EXISTS "punctuality_rating" INTEGER,
  ADD COLUMN IF NOT EXISTS "price_rating" INTEGER,
  ADD COLUMN IF NOT EXISTS "behaviour_rating" INTEGER,
  ADD COLUMN IF NOT EXISTS "tags" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  ADD COLUMN IF NOT EXISTS "voice_url" TEXT,
  ADD COLUMN IF NOT EXISTS "voice_transcript" TEXT,
  ADD COLUMN IF NOT EXISTS "ai_sentiment" TEXT,
  ADD COLUMN IF NOT EXISTS "is_hidden" BOOLEAN NOT NULL DEFAULT false;

-- CreateTable price_offers
CREATE TABLE IF NOT EXISTS "price_offers" (
  "id" TEXT NOT NULL,
  "booking_id" TEXT NOT NULL,
  "proposed_by_role" "Role" NOT NULL,
  "amount" INTEGER NOT NULL,
  "status" "OfferStatus" NOT NULL DEFAULT 'pending',
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "price_offers_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "price_offers_booking_id_fkey" FOREIGN KEY ("booking_id") REFERENCES "bookings"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX IF NOT EXISTS "price_offers_booking_id_idx" ON "price_offers"("booking_id");
CREATE INDEX IF NOT EXISTS "price_offers_status_idx" ON "price_offers"("status");

-- CreateTable messages
CREATE TABLE IF NOT EXISTS "messages" (
  "id" TEXT NOT NULL,
  "booking_id" TEXT NOT NULL,
  "sender_id" TEXT NOT NULL,
  "type" "MessageType" NOT NULL DEFAULT 'text',
  "body" TEXT NOT NULL DEFAULT '',
  "original_lang" TEXT,
  "translated_body" TEXT,
  "audio_url" TEXT,
  "offer_id" TEXT,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "read_at" TIMESTAMP(3),
  CONSTRAINT "messages_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "messages_booking_id_fkey" FOREIGN KEY ("booking_id") REFERENCES "bookings"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "messages_sender_id_fkey" FOREIGN KEY ("sender_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "messages_offer_id_fkey" FOREIGN KEY ("offer_id") REFERENCES "price_offers"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE INDEX IF NOT EXISTS "messages_booking_id_created_at_idx" ON "messages"("booking_id", "created_at");
CREATE INDEX IF NOT EXISTS "messages_sender_id_idx" ON "messages"("sender_id");

-- CreateTable review_flags
CREATE TABLE IF NOT EXISTS "review_flags" (
  "id" TEXT NOT NULL,
  "review_id" TEXT,
  "booking_id" TEXT,
  "worker_id" TEXT,
  "type" "FlagType" NOT NULL DEFAULT 'other',
  "severity" "FlagSeverity" NOT NULL DEFAULT 'medium',
  "reason" TEXT NOT NULL,
  "status" "FlagStatus" NOT NULL DEFAULT 'open',
  "admin_id" TEXT,
  "admin_remark" TEXT,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "review_flags_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "review_flags_review_id_fkey" FOREIGN KEY ("review_id") REFERENCES "reviews"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "review_flags_booking_id_fkey" FOREIGN KEY ("booking_id") REFERENCES "bookings"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "review_flags_worker_id_fkey" FOREIGN KEY ("worker_id") REFERENCES "worker_profiles"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "review_flags_admin_id_fkey" FOREIGN KEY ("admin_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE INDEX IF NOT EXISTS "review_flags_status_idx" ON "review_flags"("status");
CREATE INDEX IF NOT EXISTS "review_flags_type_idx" ON "review_flags"("type");
CREATE INDEX IF NOT EXISTS "review_flags_worker_id_idx" ON "review_flags"("worker_id");

-- CreateTable ai_cache
CREATE TABLE IF NOT EXISTS "ai_cache" (
  "key" TEXT NOT NULL,
  "feature" TEXT NOT NULL,
  "payload" JSONB NOT NULL,
  "expires_at" TIMESTAMP(3) NOT NULL,
  "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "ai_cache_pkey" PRIMARY KEY ("key")
);
CREATE INDEX IF NOT EXISTS "ai_cache_feature_idx" ON "ai_cache"("feature");
CREATE INDEX IF NOT EXISTS "ai_cache_expires_at_idx" ON "ai_cache"("expires_at");
