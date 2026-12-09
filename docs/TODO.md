# Ideeën en verbeteringen

Een lijstje voor de komende tijd, ruwweg van klein naar groot.

## Nu: site, SEO en donaties (december 2026)
Uit de SEO-analyse van 9 december en de eigen bezoekcijfers (±125 bezoeken per
dag, bijna twee derde via Bing; 3 klikken op Ko-fi, 0 donaties).

- [ ] **Doneervraag in het spel**: een rustige regel in het game-over-scherm
  (hooguit eens per paar potjes, nooit tijdens het spelen) en een link in het
  pauzemenu. *Eerst een ontwerp laten zien voordat het gebouwd wordt.*
  De volgende APK (met het tweekleurige logo) pas maken als deze doneerlinks
  in het spel zitten.
- [ ] **Meten**: afgemaakte potjes, en klikken op de doneerknop per plek
  (homepage, onderaan, game over, menu) in het eigen dashboard.
- [ ] **SEO homepage**: kortere title met "online" en "free", een betere
  description; de `/play/`-pagina indexeerbaar (canonical, description, tekst).
- [ ] **Losse pagina's** voor de uitleg die nu op de homepage staat:
  `/how-to-play/`, `/missions/`, `/android/`.
- [ ] **Mobiel**: geen ingebouwd speelscherm op de homepage (de knop
  bovenin opent het spel), meer ruimte tussen de knoppen.
- [ ] **Hoofdknop** in Space Cadet-paars; **Android-knop** met een mooier icoon.
- [x] **Doneren met iDEAL**: WhyDonate in plaats van Ko-fi, voor iedereen
  (iDEAL, Bancontact, kaart, PayPal; uitbetaling op de privérekening):
  whydonate.com/fundraising/space-cadet-pinball. Stripe en bunq vielen af
  (VOF-gegevens van alle vennoten, of een extra bankrekening).
- [x] Bing Webmaster Tools aangemeld.

## Daarna
- [ ] **Missiegids**: per missie wat je moet doen, uit de geporte regels
  (`original_rules_port.dart`) en de teksten uit Pinball.exe. Uniek, en de
  pagina die de SEO-analyse het meest aanraadt.
- [ ] **Pinball Fantasies, verkenning**: de documentatie van *Pinball
  Fantasies: Encore!* lezen (`docs/`, `re/`; de code is GPL-3, dus alleen als
  naslag) en de `TECH.md` van *pfr*. Nodig: de DOS-bestanden van 1994
  (`TABLE1-4.PRG`, de `.MOD`-muziek). Proefje: één tafel inlezen en tonen.
  Daarna beslissen over haalbaarheid en de juridische aanpak.
- [ ] Een "volgende tafel"-blok op de site met de doneerknop, later
  eventueel stemmen op de volgende tafel.
- [ ] Wereldwijd highscoreklassement.
- [ ] Meer pagina's: `/history/`, `/windows-11/`, tips en tricks.
- [ ] Vertalingen (Duits, Portugees, Spaans) met hreflang, pas als het
  Engels op orde is.

## Spel
- [ ] Aanstoten (nudge) op de telefoon: schudden met de telefoon of vegen met twee vingers.
- [ ] Meerdere spelers (het origineel kan er vier).
- [ ] De demo uit de attract-modus van het origineel: de tafel speelt zichzelf zolang niemand speelt.
- [ ] Namen bij highscores, zoals het origineel vraagt.
- [ ] Een speltijd- of balteller in de statistieken (beste missie, aantal multiballs).
- [ ] Trilfeedback fijner afstellen op de flippers.

## Getrouwheid aan het origineel
- [ ] Meer meet-scenario's in `tool/compare`: multiball, de zwaartekrachtput, het zwarte gat, de lanceerbaan met Re-Deploy.
- [ ] Het korte plungertikje dat in het origineel soms niet lanceert (een framerate-eigenaardigheid) bewust niet nadoen, maar wel documenteren.
- [ ] De twee open punten in de README: een rampshot dat net de top haalt, en een zwakke plunge die halverwege een one-way-wand blijft hangen.

## Telefoon
- [ ] Liggend spelen op de telefoon met de originele indeling, en kiezen tussen staand en liggend.
- [x] De camera instelbaar: Zoom in het menu (Close, Medium, Whole table).
- [ ] Een tablet-indeling: de hele tafel en het scorebord naast elkaar.

## Site en verspreiding
- [x] Doneerknop invullen (`site/config.js`): Ko-fi.
- [x] De site is aangemeld bij Google Search Console.
- [x] De sitemap (`https://space-cadet.nl/sitemap.xml`) staat in Search Console.
- [ ] Screenshots en een korte video op de site.
- [ ] Een eigen tafel met eigen art, geluid en muziek, zodat alles van ons is en vrij gedeeld kan worden.
- [ ] Een iOS-versie (vraagt een Mac met Xcode en een Apple-ontwikkelaarsaccount).

## Techniek
- [ ] De server naar Ubuntu 24.04 (wordt in de server-chat opgepakt).
- [ ] Automatisch bouwen en uitrollen bij een push (GitHub Actions).
- [ ] Een kleinere APK: alleen de HD- of klassieke set meenemen, of per processortype splitsen.
