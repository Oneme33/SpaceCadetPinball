// Counts a named action on the website's own cookieless counter
// (site/stats/visits.js): only the web version, the app counts nothing.
export 'visit_stats_stub.dart'
    if (dart.library.js_interop) 'visit_stats_web.dart';
