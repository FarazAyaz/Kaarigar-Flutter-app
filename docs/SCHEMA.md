# Kaarigar Database Schema

Database: **PostgreSQL** managed via **Prisma ORM** (`kaarigar-api/prisma/schema.prisma`).

## Enums

| Enum | Values |
| --- | --- |
| `Role` | `customer`, `worker`, `admin` |
| `Category` | `electrician`, `plumber`, `carpenter`, `painter` |
| `BookingStatus` | `pending`, `accepted`, `completed`, `declined` |
| `VerificationStatus` | `pending`, `approved`, `rejected` |
| `ComplaintStatus` | `open`, `in_review`, `resolved`, `dismissed` |

## Tables

### 1. `users`
Stores all accounts across `customer`, `worker`, and `admin` roles.

| Column | Prisma Field | Type | Constraints / Indexes |
| --- | --- | --- | --- |
| `id` | `id` | `UUID` | Primary Key |
| `name` | `name` | `TEXT` | Not Null |
| `email` | `email` | `TEXT` | Unique, Not Null |
| `phone` | `phone` | `TEXT` | Not Null |
| `password_hash` | `passwordHash` | `TEXT` | Not Null (bcrypt, 12 rounds) |
| `role` | `role` | `Role` | Default `customer`, Indexed |
| `created_at` | `createdAt` | `TIMESTAMP` | Default `now()` |

### 2. `worker_profiles`
1-to-1 extension for `worker` users. Only workers with an approved verification request have `is_verified = true`.

| Column | Prisma Field | Type | Constraints / Indexes |
| --- | --- | --- | --- |
| `id` | `id` | `UUID` | Primary Key |
| `user_id` | `userId` | `UUID` | Unique FK → `users.id` (Cascade) |
| `category` | `category` | `Category` | Indexed |
| `skills` | `skills` | `TEXT[]` | PostgreSQL text array |
| `rate` | `rate` | `INTEGER` | Service rate in PKR |
| `area` | `area` | `TEXT` | Islamabad/Rawalpindi area, Indexed |
| `bio` | `bio` | `TEXT` | Default `""` |
| `is_verified` | `isVerified` | `BOOLEAN` | Default `false`, Indexed |

Composite Index: `(category, area, is_verified)`.

### 3. `verification_requests`
Tracks worker identity and skill verification submissions. Includes `document_url` to support CNIC/ID uploads and future OCR integration.

| Column | Prisma Field | Type | Constraints / Indexes |
| --- | --- | --- | --- |
| `id` | `id` | `UUID` | Primary Key |
| `worker_id` | `workerId` | `UUID` | FK → `worker_profiles.id` (Cascade), Indexed |
| `identity_details` | `identityDetails` | `TEXT` | Not Null |
| `skill_details` | `skillDetails` | `TEXT` | Not Null |
| `document_url` | `documentUrl` | `TEXT` | Nullable (future CNIC/ID upload & OCR) |
| `status` | `status` | `VerificationStatus` | Default `pending`, Indexed |
| `admin_remark` | `adminRemark` | `TEXT` | Nullable |
| `created_at` | `createdAt` | `TIMESTAMP` | Default `now()` |

Composite Index: `(worker_id, status)`.

### 4. `bookings`
Service bookings created by customers for a worker profile.
State transitions: `pending -> accepted -> completed`, or `pending -> declined`.

| Column | Prisma Field | Type | Constraints / Indexes |
| --- | --- | --- | --- |
| `id` | `id` | `UUID` | Primary Key |
| `customer_id` | `customerId` | `UUID` | FK → `users.id` (Cascade), Indexed |
| `worker_id` | `workerId` | `UUID` | FK → `worker_profiles.id` (Cascade), Indexed |
| `category` | `category` | `Category` | Not Null |
| `description` | `description` | `TEXT` | Not Null |
| `address` | `address` | `TEXT` | Not Null |
| `scheduled_date` | `scheduledDate` | `TIMESTAMP` | Indexed |
| `status` | `status` | `BookingStatus` | Default `pending`, Indexed |
| `created_at` | `createdAt` | `TIMESTAMP` | Default `now()` |

Composite Indexes: `(customer_id, status)`, `(worker_id, status)`.

### 5. `reviews`
Customer reviews for completed bookings. `booking_id` is `UNIQUE`, enforcing at most one review per booking at the database layer.

| Column | Prisma Field | Type | Constraints / Indexes |
| --- | --- | --- | --- |
| `id` | `id` | `UUID` | Primary Key |
| `booking_id` | `bookingId` | `UUID` | Unique FK → `bookings.id` (Cascade) |
| `customer_id` | `customerId` | `UUID` | FK → `users.id` (Cascade), Indexed |
| `worker_id` | `workerId` | `UUID` | FK → `worker_profiles.id` (Cascade), Indexed |
| `rating` | `rating` | `INTEGER` | 1–5, Indexed |
| `comment` | `comment` | `TEXT` | Not Null |
| `created_at` | `createdAt` | `TIMESTAMP` | Default `now()` |

### 6. `complaints`
Customer complaints filed against workers and resolved by an admin.

| Column | Prisma Field | Type | Constraints / Indexes |
| --- | --- | --- | --- |
| `id` | `id` | `UUID` | Primary Key |
| `customer_id` | `customerId` | `UUID` | FK → `users.id` (Cascade), Indexed |
| `worker_id` | `workerId` | `UUID` | FK → `worker_profiles.id` (Cascade), Indexed |
| `description` | `description` | `TEXT` | Not Null |
| `status` | `status` | `ComplaintStatus` | Default `open`, Indexed |
| `admin_remark` | `adminRemark` | `TEXT` | Nullable |
| `created_at` | `createdAt` | `TIMESTAMP` | Default `now()` |

## Key Design Notes
- All worker references (`verification_requests.worker_id`, `bookings.worker_id`, `reviews.worker_id`, `complaints.worker_id`) reference `worker_profiles.id`, guaranteeing referential integrity so only accounts with a worker profile can be verified, booked, reviewed, or reported.
