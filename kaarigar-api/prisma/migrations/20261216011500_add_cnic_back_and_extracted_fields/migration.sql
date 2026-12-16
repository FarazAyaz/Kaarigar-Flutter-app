-- Additive columns for CNIC front/back document scanning & structured OCR fields
ALTER TABLE "verification_requests"
ADD COLUMN IF NOT EXISTS "back_document_url" TEXT,
ADD COLUMN IF NOT EXISTS "extracted_fields" JSONB;
