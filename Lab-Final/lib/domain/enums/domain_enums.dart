enum UserRole {
  customer('Customer'),
  provider('Service Provider'),
  admin('Admin');

  const UserRole(this.label);
  final String label;
}

enum AccountStatus {
  pendingVerification('Pending Verification'),
  active('Active'),
  suspended('Suspended'),
  rejected('Rejected');

  const AccountStatus(this.label);
  final String label;
}

enum BookingStatus {
  pendingProviderResponse('Pending Response'),
  confirmed('Confirmed'),
  providerArrived('Provider Arrived'),
  inProgress('In Progress'),
  completed('Completed'),
  rejected('Rejected'),
  expired('Expired (24h)'),
  cancelled('Cancelled');

  const BookingStatus(this.label);
  final String label;

  bool get isTerminal =>
      this == completed ||
      this == rejected ||
      this == expired ||
      this == cancelled;

  bool get occupiesSchedule =>
      this == confirmed || this == providerArrived || this == inProgress;
}

enum ProposalStatus {
  pending('Awaiting Approval'),
  accepted('Accepted'),
  rejected('Declined'),
  superseded('Superseded');

  const ProposalStatus(this.label);
  final String label;
}

enum RescheduleStatus {
  pending('Awaiting Response'),
  accepted('Accepted'),
  declined('Declined');

  const RescheduleStatus(this.label);
  final String label;
}

enum CheckInStatus {
  notArrived('Not Arrived'),
  providerReportedArrived('Arrived — Confirm'),
  customerConfirmed('Arrival Confirmed'),
  disputedByCustomer('Arrival Disputed'),
  timedOutForReview('Pending Review');

  const CheckInStatus(this.label);
  final String label;
}

enum PaymentMethod {
  cash('Cash'),
  digital('Digital');

  const PaymentMethod(this.label);
  final String label;
}

enum PaymentStatus {
  pending('Pending'),
  recordedCash('Paid (Cash)'),
  awaitingGatewayVerification('Awaiting Verification'),
  verifiedDigital('Verified Digital'),
  failed('Failed'),
  disputed('Disputed');

  const PaymentStatus(this.label);
  final String label;
}

enum ModerationStatus {
  pendingReview('Pending Review'),
  approved('Approved'),
  flagged('Flagged'),
  removed('Removed');

  const ModerationStatus(this.label);
  final String label;
}

enum DiscountType {
  percentage('Percentage'),
  fixedAmount('Fixed Amount');

  const DiscountType(this.label);
  final String label;
}

enum DisputeCategory {
  overcharge('Unexpected Charge / Price Dispute'),
  paymentNotReflected('Payment Not Reflected'),
  serviceQuality('Service Quality Issue'),
  unauthorizedWork('Unauthorized Additional Work'),
  conduct('Professional Conduct'),
  other('Other Issue');

  const DisputeCategory(this.label);
  final String label;
}

enum DisputeStatus {
  open('Open'),
  underReview('Under Review'),
  resolved('Resolved'),
  dismissed('Dismissed');

  const DisputeStatus(this.label);
  final String label;
}

enum NoShowReviewStatus {
  submitted('Submitted'),
  underReview('Under Review'),
  confirmed('Confirmed Finding'),
  dismissed('Dismissed');

  const NoShowReviewStatus(this.label);
  final String label;
}

enum NotificationType {
  newBookingRequest,
  bookingAccepted,
  bookingRejected,
  bookingExpired,
  bookingCancelled,
  rescheduleProposed,
  rescheduleDecision,
  priceProposed,
  priceDecision,
  urgentRequest,
  arrivalCheckIn,
  serviceStarted,
  serviceCompleted,
  paymentReceipt,
  disputeUpdate,
  noShowReport,
  warningIssued,
  accountStatusChanged,
  platformNotice,
}

enum BookingEventType {
  created,
  accepted,
  rejected,
  expired,
  cancelled,
  rescheduleProposed,
  rescheduleAccepted,
  rescheduleDeclined,
  priceProposed,
  priceAccepted,
  priceDeclined,
  providerArrived,
  arrivalConfirmed,
  arrivalDisputed,
  serviceStarted,
  serviceCompleted,
  paymentRecorded,
  disputeFiled,
  noShowReported,
  reviewSubmitted,
}
