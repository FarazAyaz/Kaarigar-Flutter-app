-- Additive columns for Worker Voice Onboarding & AI Profile Extraction
ALTER TABLE "worker_profiles"
ADD COLUMN IF NOT EXISTS "city" TEXT NOT NULL DEFAULT 'Islamabad',
ADD COLUMN IF NOT EXISTS "working_hours" TEXT NOT NULL DEFAULT '';
