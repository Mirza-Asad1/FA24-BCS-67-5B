/// Firebase setup boundary. Accounts use Firebase Auth and Firestore; bookings
/// and the other marketplace data repositories are pending.
///
/// Firebase Core, Auth, and Firestore SDKs are attached and initialized only when
/// Firebase mode is explicitly selected with valid options. In that mode the
/// mobile auth screens use `FirebaseAccountService`.
///
/// Keep local demo mode as the default. Do not treat Firebase initialization as
/// evidence that bookings, profile edits, or Admin data are remote.
abstract final class FirebaseIntegrationGuide {
  static const String configEnvKey = 'BACKEND_MODE=firebase';
  static const bool isFirebaseSdkAttached = true;
  static const bool accountsIntegrated = true;
  static const bool marketplaceRepositoriesIntegrated = false;
}
