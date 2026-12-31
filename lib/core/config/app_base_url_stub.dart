/// Phone apps: the address the Google / Apple sign-in page comes back to
/// (AndroidManifest.xml, Info.plist; it must stand in Supabase →
/// Authentication → URL Configuration → Redirect URLs, else Supabase opens
/// the site instead).
String? appBaseUrl() => 'app.tirlink://login-callback';
