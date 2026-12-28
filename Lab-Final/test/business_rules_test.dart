import 'package:fix_mate/core/constants/service_categories.dart';
import 'package:fix_mate/core/errors/app_failure.dart';
import 'package:fix_mate/data/demo/demo_seed_data.dart';
import 'package:fix_mate/data/repositories/fixmate_store.dart';
import 'package:fix_mate/domain/enums/domain_enums.dart';
import 'package:fix_mate/domain/services/business_rules.dart';
import 'package:fix_mate/shared/receipt_pdf_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('FixMate Business Rules & Security Tests', () {
    test('provider phone number is hidden until customer submits a request', () {
      final state = DemoSeedData.createInitialState();
      // Customer Ahmed has bookings with Ali & Usman, NOT with Rehan Carpenter
      expect(
        BookingRules.canRevealProviderPhone(
          viewerId: DemoSeedData.demoCustomerId,
          viewerRole: UserRole.customer,
          providerId: DemoSeedData.demoProviderRehanId,
          allBookings: state.bookings,
        ),
        isFalse,
      );
      expect(
        BookingRules.canRevealProviderPhone(
          viewerId: DemoSeedData.demoCustomerId,
          viewerRole: UserRole.customer,
          providerId: DemoSeedData.demoProviderAliId,
          allBookings: state.bookings,
        ),
        isTrue,
      );
    });

    test('suspended provider cannot receive new booking requests', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      final suspendRes = store.adminSetAccountStatus(
        adminId: DemoSeedData.demoAdminId,
        targetUserId: DemoSeedData.demoProviderRehanId,
        newStatus: AccountStatus.suspended,
        reason: 'Suspicious duplicate pricing complaints',
      );
      expect(suspendRes.isOk, isTrue);

      final futureSlot = _nextWeekdayAt(11, 0, daysAhead: 3);
      final bkRes = store.createBookingRequest(
        customerId: DemoSeedData.demoCustomerId,
        providerId: DemoSeedData.demoProviderRehanId,
        categoryId: ServiceCategoryId.carpenter,
        description: 'Replace bedroom door lock and hinge alignment.',
        addressSnapshot: 'House 42-B, Johar Town, Lahore',
        areaLabel: 'Johar Town, Lahore',
        preferredStart: futureSlot,
      );
      expect(bkRes.isError, isTrue);
      expect(bkRes.failure!.code, FailureCode.policyViolation);
    });

    test('pending booking request expires automatically after 24 hours', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      final futureClock = DateTime.now().add(const Duration(hours: 25));
      store.sweepExpiredBookings(clock: futureClock);

      final bk = container
          .read(fixMateStoreProvider)
          .bookings
          .firstWhere((b) => b.id == 'bk-10458');
      expect(bk.status, BookingStatus.expired);
    });

    test('schedule conflict prevention accounts for duration, buffer & travel', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      // bk-10455 for Imran AC Tech is tomorrow 11:00 for 90 mins (+30m buffer +25m travel)
      final confirmed = container
          .read(fixMateStoreProvider)
          .bookings
          .firstWhere((b) => b.id == 'bk-10455');
      final collidingSlot =
          confirmed.preferredStart.add(const Duration(minutes: 100));

      final res = store.createBookingRequest(
        customerId: DemoSeedData.demoCustomerId,
        providerId: DemoSeedData.demoProviderImranId,
        categoryId: ServiceCategoryId.acTechnician,
        description: 'AC cooling tune-up and gas pressure check.',
        addressSnapshot: 'House 42-B, Johar Town, Lahore',
        areaLabel: 'Johar Town, Lahore',
        preferredStart: collidingSlot,
      );
      expect(res.isError, isTrue);
      expect(res.failure!.code, FailureCode.conflict);
    });

    test('mutual reschedule rejects self-confirmation and accepts peer approval', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      final newSlot = _nextWeekdayAt(15, 0, daysAhead: 4);
      final propRes = store.proposeReschedule(
        bookingId: 'bk-10455',
        actorId: 'cust-sara',
        proposedStart: newSlot,
        reason: 'Work meeting moved earlier',
      );
      expect(propRes.isOk, isTrue);

      // Same customer cannot self-accept
      final selfAccept = store.respondToReschedule(
        bookingId: 'bk-10455',
        actorId: 'cust-sara',
        accept: true,
      );
      expect(selfAccept.isError, isTrue);

      // Provider accepts mutually
      final peerAccept = store.respondToReschedule(
        bookingId: 'bk-10455',
        actorId: DemoSeedData.demoProviderImranId,
        accept: true,
      );
      expect(peerAccept.isOk, isTrue);
      expect(peerAccept.value!.preferredStart, newSlot);
    });

    test('price proposal requires customer approval and blocks unilateral cash receipt', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      // Cannot record cash receipt before customer approves final price on bk-10456
      final prematureReceipt = store.recordCashPayment(
        bookingId: 'bk-10456',
        providerId: DemoSeedData.demoProviderAliId,
      );
      expect(prematureReceipt.isError, isTrue);

      // Provider cannot approve their own price proposal
      final selfApprove = store.respondToPriceProposal(
        proposalId: 'pp-10456',
        customerId: DemoSeedData.demoProviderAliId,
        approve: true,
      );
      expect(selfApprove.isError, isTrue);

      // Customer approves proposal Rs. 3,200
      final approve = store.respondToPriceProposal(
        proposalId: 'pp-10456',
        customerId: DemoSeedData.demoCustomerId,
        approve: true,
      );
      expect(approve.isOk, isTrue);
      expect(
        container
            .read(fixMateStoreProvider)
            .bookings
            .firstWhere((b) => b.id == 'bk-10456')
            .acceptedPricePkr,
        3200,
      );

      // Now provider can record cash receipt
      final receiptRes = store.recordCashPayment(
        bookingId: 'bk-10456',
        providerId: DemoSeedData.demoProviderAliId,
      );
      expect(receiptRes.isOk, isTrue);
      expect(receiptRes.value!.amountPkr, 3200);
    });

    test('unconfigured digital payment gateway never fakes success', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      final res = await store.attemptDigitalPayment(
        bookingId: 'bk-10451',
        customerId: DemoSeedData.demoCustomerId,
      );
      expect(res.isError, isTrue);
      expect(res.failure!.code, FailureCode.unconfiguredIntegration);
    });

    test('receipt PDF service generates valid non-empty PDF bytes', () async {
      final state = DemoSeedData.createInitialState();
      final bytes = await ReceiptPdfService.buildReceiptPdf(
        receipt: state.receipts.first,
        acceptedProposal: state.priceProposals
            .firstWhere((p) => p.bookingId == state.receipts.first.bookingId),
      );
      expect(bytes.length, greaterThan(500));
      // Standard PDF magic header %PDF
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('review allowed once per completed booking and recalculates rating', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      final first = store.submitReview(
        bookingId: 'bk-10451',
        customerId: DemoSeedData.demoCustomerId,
        rating: 4,
        comment: 'Good quick plumbing repair.',
      );
      expect(first.isOk, isTrue);

      final duplicate = store.submitReview(
        bookingId: 'bk-10451',
        customerId: DemoSeedData.demoCustomerId,
        rating: 5,
        comment: 'Duplicate attempt.',
      );
      expect(duplicate.isError, isTrue);

      final nonCompleted = store.submitReview(
        bookingId: 'bk-10456',
        customerId: DemoSeedData.demoCustomerId,
        rating: 5,
        comment: 'Too early.',
      );
      expect(nonCompleted.isError, isTrue);
    });

    test('no-show warning issued strictly after confirmed Admin finding', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      final beforeWarnings = container
          .read(fixMateStoreProvider)
          .users
          .firstWhere((u) => u.id == 'cust-sara')
          .warningCount;

      final reviewRes = store.adminReviewNoShowReport(
        adminId: DemoSeedData.demoAdminId,
        reportId: 'ns-201',
        findingStatus: NoShowReviewStatus.confirmed,
        findingNote: 'Confirmed call log and arrival timestamp.',
      );
      expect(reviewRes.isOk, isTrue);

      final afterWarnings = container
          .read(fixMateStoreProvider)
          .users
          .firstWhere((u) => u.id == 'cust-sara')
          .warningCount;
      expect(afterWarnings, beforeWarnings + 1);
    });

    test('provider registration auto-activates once the email is verified', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final store = container.read(fixMateStoreProvider.notifier);

      final reg = store.registerProvider(
        fullName: 'Kamran Tech',
        email: 'kamran@fixmate.demo',
        password: 'Password123',
        phone: '+923001119999',
        city: 'Lahore',
        address: 'Model Town, Lahore',
        categoryId: ServiceCategoryId.electrician,
        skills: const ['Wiring'],
        experienceYears: 4,
        description: 'Residential electrician.',
        startingChargePkr: 700,
        visitFeePkr: 400,
      );
      expect(reg.isOk, isTrue);
      expect(reg.value!.accountStatus, AccountStatus.pendingVerification);

      final verified = store.completeVerification(userId: reg.value!.id);
      expect(verified.value!.accountStatus, AccountStatus.active);
    });
  });
}

DateTime _nextWeekdayAt(int hour, int minute, {int daysAhead = 2}) {
  var d = DateTime.now().add(Duration(days: daysAhead));
  while (d.weekday == DateTime.sunday || d.weekday == DateTime.saturday) {
    d = d.add(const Duration(days: 1));
  }
  return DateTime(d.year, d.month, d.day, hour, minute);
}
