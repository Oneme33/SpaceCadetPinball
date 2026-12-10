// Counts a named action on the website's own cookieless counter
// (/stats/visits.js, SiteStats on the server): only the web version, the app counts nothing.
export 'visit_stats_stub.dart'
    if (dart.library.js_interop) 'visit_stats_web.dart';
