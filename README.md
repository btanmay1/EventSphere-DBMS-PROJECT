# EventSphere — Oracle Database

Oracle-compatible SQL schema, PL/SQL procedures, triggers, views, and seed data for the **EventSphere** event management platform.

## Features

- Multi-district event discovery (public, restricted, private, date_request modes)
- Dynamic pricing with occupancy-based price adjustments and full price history
- Ticket resale marketplace
- Companion & date-request social layer
- Parking slot management per event
- Food options per booking
- Volunteer assignment and check-in/check-out flow
- Waitlist with automatic promotion on cancellation
- Host role request & admin approval workflow
- Payment tracking with audit log and refunds

## Contents

| File | Description |
|------|-------------|
| `eventsphere_complete.sql` | Full schema, indexes, views, procedures, triggers, functions, seed data, and demo script |

## Schema Overview

**28 tables** including: Districts, Users, Interests, Venues, Categories, Events, EventTags, Invites, EventRequests, Bookings, Tickets, Payments, Waitlist, CompanionRequests, DateRequests, DateApplications, Notifications, PaymentAuditLog, ParkingSlots, BookingParkingSlot, FoodOptions, BookingFoodOptions, Volunteers, BookingVolunteer, TicketListings, PriceHistory, Refunds, UserInterests

**17 stored procedures:** `request_host_role`, `approve_host_role`, `create_event`, `publish_event`, `book_event`, `cancel_booking`, `approve_request`, `generate_invite`, `post_date_request`, `apply_date_request`, `select_date_match`, `list_ticket_for_resale`, `buy_resale_ticket`, `checkin_attendee`, `checkout_attendee`, `post_companion_request`, `match_companion`

**7 triggers:** overbooking prevention, event auto-completion, invite validation, payment audit log, event cancellation cascade, dynamic price logging, parking slot release

**5 utility functions:** `get_available_seats`, `has_booked`, `get_waitlist_position`, `get_current_price`, `get_available_parking`

**15 analytical queries** covering revenue, engagement, waitlist depth, no-shows, parking utilisation, food popularity, and resale premiums

## Requirements

- Oracle Database 12c or later (uses `GENERATED ALWAYS AS IDENTITY`, `FETCH FIRST N ROWS ONLY`)
- `SET SERVEROUTPUT ON` for the demo script output

## Installation

```sql
-- Run as a DBA or a user with CREATE TABLE / CREATE PROCEDURE privileges
@eventsphere_complete.sql
```

Or using SQL*Plus:

```bash
sqlplus user/password@//host:1521/service @eventsphere_complete.sql
```

## Bug Fixes (v1.1)

| # | Severity | Location | Issue | Fix |
|---|----------|----------|-------|-----|
| 1 | Critical | `checkin_attendee` | `Tickets.checked_in_by` FK points to `Users(user_id)` but stored `volunteer_id` — caused ORA-02291 | Resolve `user_id` from `Volunteers` before storing |
| 2 | Moderate | `buy_resale_ticket` | Direct DML bypassed `available_seats` accounting; `trg_prevent_overbook` would reject the new booking | Added explicit `+1`/`-1` seat updates around the INSERT |
| 3 | Minor | `approve_host_role` | Only accepted `'approve'`; `'approved'` silently fell to reject branch | Check accepts both `'approve'` and `'approved'` |
| 4 | Minor | `trg_dynamic_price_log` | Division by `total_seats` had no `NULLIF` guard | Added `NULLIF(:NEW.total_seats, 0)` |
