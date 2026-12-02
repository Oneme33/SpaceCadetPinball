-- Tables of the visit counter (stats/hit.php). One row per day and combination; n counts the
-- views. No IP address, no browser string, no identifier. Loaded by setup-stats.sh into the
-- site's own database; safe to run again.

-- Page views. "entry" marks the first view after the site was opened: that is one visit.
CREATE TABLE IF NOT EXISTS page_days (
  day DATE NOT NULL,
  path VARCHAR(160) NOT NULL,
  device ENUM('phone', 'tablet', 'desktop') NOT NULL,
  entry TINYINT(1) NOT NULL,
  referrer VARCHAR(100) NOT NULL DEFAULT '',
  n INT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (day, path, device, entry, referrer)
);

-- Clicks on links that leave the site, by the host they lead to.
CREATE TABLE IF NOT EXISTS outbound_days (
  day DATE NOT NULL,
  host VARCHAR(100) NOT NULL,
  path VARCHAR(160) NOT NULL,
  n INT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (day, host, path)
);

-- Named actions in the site (a game started, a dialog opened, a download).
CREATE TABLE IF NOT EXISTS event_days (
  day DATE NOT NULL,
  name VARCHAR(40) NOT NULL,
  path VARCHAR(160) NOT NULL,
  n INT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (day, name, path)
);
