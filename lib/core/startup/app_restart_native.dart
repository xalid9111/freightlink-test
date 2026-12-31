/// Phone apps: there is no page to load again, so main.dart draws the whole
/// app afresh (day / night, core/theme/theme_mode.dart). The site loads its
/// page again as before (autofix_platform_web.dart).
void Function()? onAppRestart;

void reloadPage() => onAppRestart?.call();
