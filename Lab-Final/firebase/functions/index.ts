/**
 * FixMate Trusted Cloud Functions (Deployment Scaffold)
 *
 * All privileged marketplace transitions run server-side here instead of
 * trusting client claims:
 * - Automatic 24-hour booking request expiry
 * - Transactional overlap conflict prevention (duration + buffer + travel)
 * - Explicit customer price approval & audit trail
 * - Server-verified payment gateway webhook (NEVER trusts client success UI)
 * - Admin audit logging (never approves routine bookings or alters prices)
 *
 * Deploy after running `firebase login && firebase init` and installing
 * `firebase-admin` / `firebase-functions` inside `firebase/functions/`.
 */

export const FUNCTIONS_BLUEPRINT = {
  expirePendingBookings: {
    schedule: 'every 15 minutes',
    rule: 'Find bookings where status == pending_provider_response && expiresAt <= now; transition to expired and record booking_events + notification.',
  },
  createBookingRequest: {
    type: 'https.onCall',
    checks: [
      'Caller role == customer and verified',
      'Provider accountStatus == active && emailVerified && phoneVerified',
      'Preferred date within min(provider.maxAdvanceBookingDays, system.maxAdvanceBookingDays)',
      'Slot inside weekly schedule and not in unavailableDates',
      'Zero overlap with confirmed/arrived/inProgress bookings + buffer + travel time',
      'Creates booking_links/{customerId}_{providerId} to unlock provider phone reveal',
    ],
  },
  respondToPriceProposal: {
    type: 'https.onCall',
    checks: [
      'Caller uid == booking.customerId',
      'Proposal status == pending',
      'Atomically records accepted/rejected timestamp & booking.acceptedPricePkr',
    ],
  },
  paymentGatewayWebhook: {
    type: 'https.onRequest',
    checks: [
      'Verify HMAC signature using merchant webhook secret from Secret Manager',
      'Idempotently update payment status to verified_digital and issue receipt',
      'DO NOT mark digital payments successful from client-side calls',
    ],
  },
} as const;
