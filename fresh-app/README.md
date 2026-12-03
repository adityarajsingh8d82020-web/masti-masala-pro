# Masti Masala Pro — Fresh Build

This folder contains a clean replacement web-app shell for Masti Masala Pro.

## Preview
https://adityarajsingh8d82020-web.github.io/masti-masala-pro/fresh-app/

## Backend
The app is configured to use the Supabase project URL and publishable key supplied by the owner. Only the publishable key is embedded in the client. Never place a Supabase secret/service_role key in this repository.

The current database schema is in ../supabase-schema.sql. Run it in the Supabase SQL Editor if it has not already been applied.

## Current working scope
- Supabase email/password sign-up and sign-in UI
- Profile read/update
- Live-room list read
- Host/agency application submission
- Wallet balance and transaction-history read-only UI

## Not production-complete yet
- Live audio/video streaming and multi-host rooms
- Real-time chat and one-to-one calls
- Gift settlement and secure wallet ledger functions
- Payment gateway, refunds and withdrawals
- Admin moderation/management dashboard
- Production Android signing and Play Store release

These features require provider setup, secure server-side functions, testing and policy configuration. The UI does not simulate successful payments or streaming.
