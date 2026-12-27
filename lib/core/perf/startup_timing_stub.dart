/// Not on the web: no page timings.
double startupNow() => -1;

/// Not on the web: nothing to watch.
void whenPageHidden(void Function() f) {}

/// Not on the web: no page timings.
Map<String, Object> startupPageTimes() => const {};
