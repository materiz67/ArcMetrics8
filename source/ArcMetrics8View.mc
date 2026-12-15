/*
ArcMetrics8View.mc - tarcza dla fenix 8 47 mm AMOLED.
Poprawka START-02: lekkie rysowanie kresek, bez obliczania masek pikseli 8x8.
Krotkie kreski promieniowe: okolo 6 x 1.8 px, natywne wygladzanie Garmin.
Zachowane pogrubienie wszystkich napisow, wartosci i cyfr godziny.
Doprecyzowane typy tablic i slownikow; bez dodatkowych plikow zasobow.
Jednorazowe komunikaty START-02 pokazuja etapy pierwszego odrysowania.
Jesli nadal widac IQ!, przeslij Error, Stack i linie START-02 z konsoli
DEBUG CONSOLE (Konsola debugowania), a nie tylko wynik kompilacji.
Bez logu wykonania przyczyna poprzedniej awarii nie jest potwierdzona.
Wyglad i uruchomienie tej wersji wymagaja testu Garmin.
Dodano otwieranie pol przez PRZYTRZYMANIE palca (nie krotkie stukniecie).
Przyciemniona poswiata, gradient, bateria i brak obreczy pozostaja bez zmian.
Zachowano turkusowo-mietowy gradient obu paskow postepu.
Zachowano czytelniejsza baterie i brak obreczy wokol tarczy.
Zachowane podzialy wierszy i aktywne deklaracje ustawien.

JAK WSTAWIC DO ISTNIEJACEGO PROJEKTU:
1. Projekt musi byc tarcza zegarka (watchface).
2. Zapisz TEN CALY PLIK jako source/ArcMetrics8View.mc.
   Zastap poprzednia wersje; nie zostawiaj drugiej kopii tej klasy.
3. W pliku aplikacji (nazwa zakonczona App.mc) znajdz getInitialView.
   ZASTAP CALA dotychczasowa funkcje getInitialView ponizszym fragmentem:
       function getInitialView() {
           var view = new ArcMetrics8View();
           return [ view, new ArcMetrics8Delegate(view) ];
       }
   Nie dodawaj drugiej funkcji ani drugiej klasy AppBase.
   WAZNE: bez delegata przytrzymywanie pol nie bedzie obslugiwane.
   Klasa ArcMetrics8Delegate jest juz na koncu TEGO pliku.
4. W manifest.xml dodaj wewnatrz istniejacego iq:permissions:
       <iq:uses-permission id="ComplicationSubscriber" />
   Zachowaj wymagane wczesniej SensorHistory oraz UserProfile.
   Jezeli sekcja byla pusta, powinna wygladac tak:
       <iq:permissions>
           <iq:uses-permission id="SensorHistory" />
           <iq:uses-permission id="UserProfile" />
           <iq:uses-permission id="ComplicationSubscriber" />
       </iq:permissions>
   Nie duplikuj uprawnien i nie usuwaj pozostalej zawartosci manifestu.
5. W iq:application zachowaj minApiLevel="5.1.0" lub nowszy.
6. Uruchamiaj dla fenix847mm (AMOLED), nie wersji Solar.
7. Na aktywnej tarczy dotknij i PRZYTRZYMAJ pole, np. liczbe pod HR.
   HR -> tetno, STEPS -> kroki, ENERGY -> Body Battery, KCAL -> kalorie,
   FLOORS -> pietra, VO2 -> VO2max, bateria -> ekran baterii,
   kalendarz/data/WEEK -> kalendarz. Godzina i SEC nie maja skrotu.
   To skroty do ekranow systemowych, a nie wlasne ekrany w tej tarczy.
   Dostepnosc konkretnego ekranu zalezy od oprogramowania zegarka.
   Wyjatek przy otwieraniu jest zapisywany w logu, zamiast przerywac tarcze.

Plik nie potrzebuje dodatkowych obrazkow, czcionek ani layout.xml.
To widok tarczy, nie kompletny projekt ani gotowy plik .prg.
Nie przeprowadzono kompilacji ani testu na zegarku w tym srodowisku.

USTAWIENIA PONIZEJ:
DEMO_MODE = false: aktualny czas i dostepne dane zegarka.
DEMO_MODE = true: stale wartosci wzoru, w tym godzina 09:41:24.
FORCE_24_HOUR = true: godzina zawsze w formacie 24-godzinnym.
ENABLE_AOD = true: przygaszona godzina i data podczas uspienia.
ENABLE_CLOCK_GLOW = true: delikatna szara poswiata za godzina.
CLOCK_GLOW_STRENGTH = 42: jasnosc poswiaty; 28 = slabsza, 56 = mocniejsza.
Poswiata nie wymaga obrazkow i jest zawsze wylaczona podczas uspienia.

ENERGY oznacza Body Battery. HR to ostatni dostepny pomiar tetna.
Brak danych jest oznaczany przez "--", a nie zmyslone wartosci.
Etykiety tarczy pozostaja angielskie, tak jak we wzorze.
Czcionka zapasowa moze zmienic wyglad etykiet.
Zgodnosc 1:1 oraz zachowanie AOD wymagaja testu w symulatorze i na zegarku.
*/

using Toybox.Activity as Activity;
using Toybox.ActivityMonitor as ActivityMonitor;
using Toybox.Complications as Complications;
using Toybox.Graphics as Graphics;
using Toybox.Lang as Lang;
using Toybox.Math as Math;
using Toybox.SensorHistory as SensorHistory;
using Toybox.System as System;
using Toybox.Time as Time;
using Toybox.Time.Gregorian as Gregorian;
using Toybox.UserProfile as UserProfile;
using Toybox.WatchUi as WatchUi;

class ArcMetrics8View extends WatchUi.WatchFace {

/* Ustawienia: false = wylaczone, true = wlaczone.
   Kazda deklaracja jest w osobnym wierszu, poza komentarzem. */
var DEMO_MODE = false;
var FORCE_24_HOUR = false;
var ENABLE_AOD = true;
var ENABLE_CLOCK_GLOW = true;
var CLOCK_GLOW_STRENGTH = 42;
// Delikatne pogrubienie o jeden piksel; 0 przywraca poprzednia grubosc.
var TEXT_BOLD_PX = 1;
var BLACK = 0x000000;
const WHITE = 0xF2F4F4;
const LABEL = 0xB6BBBB;
const MUTED = 0x606767;
const RULE = 0x363C3C;
const TEAL = 0x4BA9A8;
const TEAL_DARK = 0x102C2D;
const TRACK = 0x2D3535;

// Artwork coordinates are a 360 x 360 circular canvas. The screenshot's
// external rectangular black margin is not part of the watch display.
var _scale = 1.0;
var _ox = 0.0;
var _oy = 0.0;
var _ready = false;
var _sleeping = false;
var _fonts as Lang.Dictionary<Lang.Number, Graphics.FontType> = {};
var _warned as Lang.Dictionary<Lang.String, Lang.Boolean> = {};
var _clockBold = false;
var _traceStartup as Lang.Boolean = true;

var _steps = null;
var _goal = null;
var _hr = null;
var _vo2 = null;
var _vo2IsCycling = false;
var _energy = null;
var _calories = null;
var _floors = null;
var _battery = null;
var _lastMetrics = null;
var _lastHr = null;

var _months as Lang.Array<Lang.String> = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
               "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
var _days as Lang.Array<Lang.String> = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

function initialize() {
    WatchFace.initialize();
}

function onLayout(dc as Graphics.Dc) as Void {
    var side = dc.getWidth();
    if (dc.getHeight() < side) { side = dc.getHeight(); }
    _scale = side / 360.0;
    _ox = (dc.getWidth() - side) / 2.0;
    _oy = (dc.getHeight() - side) / 2.0;
    _fonts = {};
    _clockBold = false;
    _traceStartup = true;
    _ready = true;
}

function onShow() as Void {
    _lastMetrics = null;
    _lastHr = null;
}

function onHide() as Void {
    // No timers, event subscriptions, or continuous sensors to release.
}

function onEnterSleep() as Void {
    _sleeping = true;
    WatchUi.requestUpdate();
}

function onExitSleep() as Void {
    _sleeping = false;
    _lastMetrics = null;
    _lastHr = null;
    WatchUi.requestUpdate();
}

function traceStartup(stage as Lang.String) as Void {
    if (_traceStartup) {
        System.println("ArcMetrics8 START-02: " + stage);
    }
}

function onUpdate(dc as Graphics.Dc) as Void {
    if (!_ready) { onLayout(dc); }
    traceStartup("1/8 ekran i czas");
    dc.setColor(BLACK, BLACK);
    dc.clear();
    if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
    dc.setPenWidth(1);

    var now = Time.now();
    var date = Gregorian.info(now, Time.FORMAT_SHORT);
    var year = date.year;
    var month = date.month;
    var day = date.day;
    var dow = date.day_of_week;
    var hour = date.hour;
    var minute = date.min;
    var second = date.sec;

    if (DEMO_MODE) {
        year = 2025; month = 7; day = 10; dow = 5;
        hour = 9; minute = 41; second = 24;
    } else if (!FORCE_24_HOUR && !System.getDeviceSettings().is24Hour) {
        hour = hour % 12;
        if (hour == 0) { hour = 12; }
    }

    if (_sleeping) {
        if (ENABLE_AOD) { drawAmbient(dc, hour, minute, day, month); }
        return;
    }

    traceStartup("2/8 odczyt danych");
    refreshMetrics(now.value());
    traceStartup("3/8 poswiata i separator");
    if (ENABLE_CLOCK_GLOW) { drawClockGlow(dc); }
    drawFrame(dc);
    traceStartup("4/8 pasek krokow");
    drawProgress(dc, 128, -76, stepFraction());
    traceStartup("5/8 pasek baterii");
    drawProgress(dc, 233, 74, batteryFraction());
    traceStartup("6/8 tekst i kalendarz");
    drawSteps(dc);
    drawCalendarAndVitals(dc, year, month, day, dow);
    traceStartup("7/8 godzina");
    drawClock(dc, hour, minute, 70, 147, 1.0, WHITE);
    traceStartup("8/8 dolne pola");

    var week = isoWeek(year, month, day, dow);
    text(dc, week.format("%02d"), 44, 169, 20, WHITE, 0.4);
    text(dc, "WEEK", 44, 183, 10.5, LABEL, 1.1);
    text(dc, second.format("%02d"), 314, 169, 20, WHITE, 0.4);
    text(dc, "SEC", 314, 183, 10.5, LABEL, 1.2);

    line(dc, 53, 218, 144, 218, RULE, 1.1);
    line(dc, 216, 218, 307, 218, RULE, 1.1);
    text(dc, day.format("%02d") + " " + _months[month - 1],
         180, 218, 14.2, LABEL, 1.4);

    line(dc, 135, 237, 135, 283, RULE, 1.1);
    line(dc, 225, 237, 225, 283, RULE, 1.1);
    text(dc, "ENERGY", 91, 244, 15.0, LABEL, 1.35);
    text(dc, "KCAL", 180, 244, 15.0, LABEL, 1.35);
    text(dc, "FLOORS", 269, 244, 15.0, LABEL, 1.35);
    metric(dc, _energy, 91, 270, 31.0, 78);
    metric(dc, _calories, 180, 270, 31.0, 80);
    metric(dc, _floors, 269, 270, 31.0, 78);
    line(dc, 65, 292, 295, 292, RULE, 1.1);
    drawBattery(dc);
    traceStartup("OK - pelna tarcza narysowana");
    _traceStartup = false;
}

// ----- Data: cache slower fields; never substitute invented live values -----
function refreshMetrics(epoch) {
    if (DEMO_MODE) {
        _steps = 11480; _goal = 14000; _hr = 72; _vo2 = 41;
        _vo2IsCycling = false;
        _energy = 76; _calories = 1842; _floors = 12; _battery = 71;
        return;
    }

    if (_lastMetrics == null || epoch < _lastMetrics || epoch - _lastMetrics >= 60) {
        _lastMetrics = epoch;
        _steps = null; _goal = null; _calories = null; _floors = null;
        _energy = null; _vo2 = null; _battery = null;
        _vo2IsCycling = false;
        try {
            var info = ActivityMonitor.getInfo();
            _steps = info.steps;
            _goal = info.stepGoal;
            _calories = info.calories;
            if (info has :floorsClimbed) { _floors = info.floorsClimbed; }
        } catch (e) { warnOnce("activity", e); }

        try {
            _battery = System.getSystemStats().battery;
        } catch (e) { warnOnce("battery", e); }

        try {
            if (SensorHistory has :getBodyBatteryHistory) {
                var history = SensorHistory.getBodyBatteryHistory({
                    :period => new Time.Duration(1800),
                    :order => SensorHistory.ORDER_NEWEST_FIRST
                });
                _energy = firstValid(history, 0, 100);
            }
        } catch (e) { warnOnce("body-battery / SensorHistory permission", e); }

        try {
            var profile = UserProfile.getProfile();
            if (profile != null) {
                if (profile has :vo2maxRunning) { _vo2 = profile.vo2maxRunning; }
                if ((_vo2 == null || _vo2 <= 0) && (profile has :vo2maxCycling)) {
                    _vo2 = profile.vo2maxCycling;
                    _vo2IsCycling = (_vo2 != null && _vo2 > 0);
                }
                if (_vo2 != null && _vo2 <= 0) { _vo2 = null; }
            }
        } catch (e) { warnOnce("VO2 / UserProfile permission", e); }
    }

    if (_lastHr == null || epoch < _lastHr || epoch - _lastHr >= 5) {
        _lastHr = epoch;
        _hr = null;
        try {
            var live = Activity.getActivityInfo();
            if (live != null && live.currentHeartRate != null && live.currentHeartRate > 0) {
                _hr = live.currentHeartRate;
            }
        } catch (e) { warnOnce("current heart rate", e); }
        if (_hr == null) {
            try {
                var samples = SensorHistory.getHeartRateHistory({
                    :period => new Time.Duration(300),
                    :order => SensorHistory.ORDER_NEWEST_FIRST
                });
                _hr = firstValid(samples, 1, 255);
            } catch (e) { warnOnce("heart-rate history / SensorHistory permission", e); }
        }
    }
}

// Pola dotykowe sa liczone w tej samej siatce 360x360 co rysunek.
// Nie nakladaja sie na siebie; skala ekranu i przesuniecie sa odwracane.
function complicationAt(screenX, screenY) as Complications.Type or Null {
    if (!_ready || _scale <= 0) { return null; }
    var localX = (screenX - _ox) / _scale;
    var localY = (screenY - _oy) / _scale;

    if (insideField(localX, localY, 52, 25, 308, 81)) {
        return Complications.COMPLICATION_TYPE_STEPS;
    }
    if (insideField(localX, localY, 30, 84, 110, 140)) {
        return Complications.COMPLICATION_TYPE_HEART_RATE;
    }
    if (insideField(localX, localY, 250, 84, 330, 140)) {
        if (_vo2IsCycling) { return Complications.COMPLICATION_TYPE_VO2MAX_BIKE; }
        return Complications.COMPLICATION_TYPE_VO2MAX_RUN;
    }
    if (insideField(localX, localY, 112, 84, 248, 140) ||
        insideField(localX, localY, 140, 204, 220, 233) ||
        insideField(localX, localY, 20, 150, 66, 199)) {
        return Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
    }
    if (insideField(localX, localY, 46, 233, 135, 291)) {
        return Complications.COMPLICATION_TYPE_BODY_BATTERY;
    }
    if (insideField(localX, localY, 135, 233, 225, 291)) {
        return Complications.COMPLICATION_TYPE_CALORIES;
    }
    if (insideField(localX, localY, 225, 233, 315, 291)) {
        return Complications.COMPLICATION_TYPE_FLOORS_CLIMBED;
    }
    if (insideField(localX, localY, 86, 296, 274, 341)) {
        return Complications.COMPLICATION_TYPE_BATTERY;
    }
    // Poza polami pozostawiamy standardowa obsluge systemu.
    return null;
}

function insideField(pointX, pointY, left, top, right, bottom) as Lang.Boolean {
    return pointX >= left && pointX < right && pointY >= top && pointY < bottom;
}

function firstValid(iterator, minimum, maximum) {
    if (iterator == null) { return null; }
    // Bound work even if a device supplies unexpectedly dense history.
    for (var i = 0; i < 12; i += 1) {
        var sample = iterator.next();
        if (sample == null) { break; }
        if (sample.data != null && sample.data >= minimum && sample.data <= maximum) {
            return Math.round(sample.data).toNumber();
        }
    }
    return null;
}

function warnOnce(tag, error) {
    if (!_warned.hasKey(tag)) {
        _warned[tag] = true;
        System.println("ArcMetrics8: " + tag + ": " + error.toString());
    }
}

function stepFraction() {
    if (_steps == null || _goal == null || _goal <= 0) { return 0.0; }
    return clamp(_steps.toFloat() / _goal.toFloat(), 0.0, 1.0);
}

function batteryFraction() {
    if (_battery == null) { return 0.0; }
    return clamp(_battery / 100.0, 0.0, 1.0);
}

function valueString(value) {
    if (value == null || value < 0) { return "--"; }
    return Math.round(value).toNumber().format("%d");
}

// ----- Frame and progress arcs -----
function drawFrame(dc) {
    // Bez obreczy wokol tarczy; pozostaje tylko separator pod krokami.
    line(dc, 55, 81, 305, 81, RULE, 1.2);
}

function drawProgress(dc, start, sweep, fraction) {
    var radius = 168.0;
    var direction = Graphics.ARC_COUNTER_CLOCKWISE;
    var sign = 1;
    var span = sweep;
    if (sweep < 0) {
        direction = Graphics.ARC_CLOCKWISE;
        sign = -1;
        span = -sweep;
    }
    // drawArc przy jednakowych katach rysuje caly okrag: nie dopuszczamy tego.
    var first = Math.round(start).toNumber();
    var totalDegrees = Math.round(span).toNumber();
    if (totalDegrees < 1) { return; }
    fraction = clamp(fraction, 0.0, 1.0);
    // Punkty podzialki sa rownomiernie rozlozone wzdluz danego luku.

    // Uzywamy wspolnych calkowitych wspolrzednych dla luku i podzialki.
    // Podzialka ma dokladnie ten sam srodek i promien co wypelniony luk.
    var centerX = x(180);
    var centerY = y(180);
    var tickRadius = Math.floor(radius * _scale).toNumber();
    drawProgressTicks(dc, centerX, centerY, tickRadius,
                      first, sign * totalDegrees, fraction);

    if (fraction > 0.0) {
        var filledDegrees = Math.round(totalDegrees * fraction).toNumber();
        var roundedEnd = first + sign * filledDegrees;
        if (filledDegrees > 0) {
            // Ciemna podstawa i ciagly gradient wzdluz wypelnionego odcinka.
            dc.setColor(0x123A3B, BLACK);
            dc.setPenWidth(px(6.0));
            dc.drawArc(centerX, centerY, tickRadius, direction, first, roundedEnd);
            dc.setPenWidth(px(4.0));
            for (var segment = 0; segment < filledDegrees; segment += 1) {
                var blend = 1.0;
                if (filledDegrees > 1) {
                    blend = segment.toFloat() / (filledDegrees - 1).toFloat();
                }
                // RGB: ciemny turkus -> jasna mieta przy wskazniku postepu.
                var red = Math.round(32 + 118 * blend).toNumber();
                var green = Math.round(101 + 137 * blend).toNumber();
                var blue = Math.round(112 + 113 * blend).toNumber();
                var color = red * 65536 + green * 256 + blue;
                var a0 = first + sign * segment;
                var a1 = a0 + sign;
                dc.setColor(color, BLACK);
                dc.drawArc(centerX, centerY, tickRadius, direction, a0, a1);
            }
        }
        // Jedna jasna kropka to wskaznik konca, a nie podzialka paska.
        var theta = (first + sign * totalDegrees * fraction) * Math.PI / 180.0;
        dc.setColor(WHITE, BLACK);
        dc.fillCircle(centerX + tickRadius * Math.cos(theta),
                      centerY - tickRadius * Math.sin(theta), px(2.65));
    }
    dc.setPenWidth(1);
}

// Krotkie prostokaty promieniowe, bez recznego liczenia kazdego piksela.
// Maksymalnie 41 natywnych fillPolygon na luk; kazdy ma tylko 4 wierzcholki.
// Wspolny srodek, promien i kat z drawProgress. Nie zaokraglamy naroznikow
// niezaleznie: dluga os prostokata jest dokladnie promieniowa.
function drawProgressTicks(dc as Graphics.Dc, centerX, centerY, radius, start, sweep, fraction) {
    if (fraction >= 1.0) { return; }
    var halfLength = 2.4 * _scale;
    var halfWidth = 0.7 * _scale;
    if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
    dc.setPenWidth(1);
    dc.setColor(0x465858, BLACK);

    for (var index = 0; index <= 40; index += 1) {
        var progress = index / 40.0;
        if (fraction <= 0.0 || progress > fraction) {
            var angle = (start + sweep * progress) * Math.PI / 180.0;
            var radialX = Math.cos(angle);
            var radialY = -Math.sin(angle);
            var midX = centerX + radius * radialX;
            var midY = centerY + radius * radialY;
            var alongX = halfLength * radialX;
            var alongY = halfLength * radialY;
            var acrossX = -halfWidth * radialY;
            var acrossY = halfWidth * radialX;
            dc.fillPolygon([
                [midX - alongX - acrossX, midY - alongY - acrossY],
                [midX + alongX - acrossX, midY + alongY - acrossY],
                [midX + alongX + acrossX, midY + alongY + acrossY],
                [midX - alongX + acrossX, midY - alongY + acrossY]
            ]);
        }
    }
}

function drawSteps(dc) {
    text(dc, "STEPS", 180, 36, 15.0, LABEL, 2.0);
    metric(dc, _steps, 180, 62, 31.0, 140);
    var percent = "--%";
    if (_steps != null && _goal != null && _goal > 0) {
        percent = Math.floor(_steps * 100.0 / _goal).toNumber().format("%d") + "%";
    }
    text(dc, percent, 83, 64, 10.0, MUTED, 0.25);
    text(dc, "100%", 277, 64, 10.0, MUTED, 0.25);
}

function drawCalendarAndVitals(dc, year, month, day, dow) {
    text(dc, "HR", 70, 96, 15.0, LABEL, 1.8);
    metric(dc, _hr, 70, 121, 31.0, 61);
    text(dc, "VO2", 291, 96, 15.0, LABEL, 1.1);
    metric(dc, _vo2, 291, 121, 31.0, 61);

    // Interrupted vertical dividers with a small center pin.
    for (var j = 0; j < 2; j += 1) {
        var dx = 110;
        if (j == 1) { dx = 250; }
        line(dc, dx, 92, dx, 106, RULE, 1.2);
        line(dc, dx, 119, dx, 131, RULE, 1.2);
        dc.setColor(MUTED, BLACK);
        dc.fillCircle(x(dx), y(113), px(1.3));
    }

    var prev = adjacentDate(year, month, day, -1);
    var next = adjacentDate(year, month, day, 1);
    text(dc, prev[2].format("%02d"), 138, 107, 20.0, MUTED, 0.4);
    text(dc, _days[(dow + 5) % 7], 138, 121, 9.0, MUTED, 0.9);
    text(dc, next[2].format("%02d"), 223, 107, 20.0, MUTED, 0.4);
    text(dc, _days[dow % 7], 223, 121, 9.0, MUTED, 0.9);

    dc.setColor(0x929B9B, BLACK);
    dc.setPenWidth(px(1.2));
    dc.drawRoundedRectangle(x(162), y(91), px(36), px(40), px(3.5));
    text(dc, day.format("%02d"), 180, 105, 25.0, WHITE, 0.4);
    text(dc, _days[dow - 1], 180, 122, 11.0, LABEL, 1.0);
    dc.setPenWidth(1);
}

function drawBattery(dc) {
    // Wieksza ikona z rowna ramka i stykiem polaczonym z korpusem.
    // Ikona i procent sa wycentrowane razem, wzgledem tej samej osi.
    var label = valueString(_battery) + "%";
    var font = fontFor(25.0);
    var width = trackedWidth(dc, label, font, 0.8) / _scale;
    var iconWidth = 26.0;
    var gap = 8.0;
    var left = 180 - (iconWidth + gap + width) / 2.0;

    dc.setPenWidth(1);
    dc.setColor(WHITE, BLACK);
    dc.fillRectangle(x(left + 23), y(314), px(3), px(6));
    rounded(dc, left, 310, 24, 14, 2.0, WHITE);
    rounded(dc, left + 1.5, 311.5, 21, 11, 1.0, BLACK);

    // Wypelnienie odpowiada poziomowi baterii i nie dotyka ramki.
    var fillWidth = 18.0 * batteryFraction();
    if (fillWidth > 0.0) {
        dc.setColor(WHITE, BLACK);
        dc.fillRectangle(x(left + 3), y(313), px(fillWidth), px(8));
    }
    text(dc, label, left + iconWidth + gap + width / 2.0,
         317, 25.0, WHITE, 0.8);
    dc.setPenWidth(1);
}

// ----- Przyciemniona poswiata z lagodnym zanikaniem do czerni -----
function drawClockGlow(dc) {
    // Rysowana przed cyframi i etykietami, nigdy w trybie uspienia.
    // Elipsy zmniejszaja sie do srodka: bez szerokiej, jednolitej plamy.
    // Profil (1-r*r)^2 lagodnie wygasa na brzegu i splaszcza sie w centrum.
    var strength = clamp(CLOCK_GLOW_STRENGTH, 0, 80);
    if (strength <= 0) { return; }

    var centerX = x(179.5);
    var centerY = y(173);
    var lastShade = 0;
    dc.setPenWidth(1);
    for (var layer = 96; layer >= 1; layer -= 1) {
        var radius = layer / 96.0;
        var fade = 1.0 - radius * radius;
        var shade = Math.round(strength * fade * fade).toNumber();
        if (shade > lastShade) {
            var color = shade * 0x010101;
            dc.setColor(color, BLACK);
            // fillEllipse: srodek i dwie polosie. Bez minimalnego jasnego rdzenia.
            dc.fillEllipse(centerX, centerY,
                           142.0 * radius * _scale, 44.0 * radius * _scale);
            lastShade = shade;
        }
    }
    dc.setColor(BLACK, BLACK);
}

// ----- Original rounded, wide time numerals; no external font dependency -----
function drawClock(dc, hour, minute, left, top, size, color) {
    // Duze cyfry sa ksztaltami, wiec pogrubiamy je niezaleznie od fontow.
    _clockBold = true;
    var h1 = Math.floor(hour / 10.0).toNumber();
    var h2 = hour % 10;
    var m1 = Math.floor(minute / 10.0).toNumber();
    var m2 = minute % 10;
    digit(dc, h1, left, top, size, color);
    digit(dc, h2, left + 52 * size, top, size, color);
    rounded(dc, left + 104 * size, top + 15 * size,
               10 * size, 9 * size, 1.0 * size, color);
    rounded(dc, left + 104 * size, top + 33 * size,
               10 * size, 9 * size, 1.0 * size, color);
    digit(dc, m1, left + 123 * size, top, size, color);
    digit(dc, m2, left + 175 * size, top, size, color);
    _clockBold = false;
}

function digit(dc, n, left, top, k, color) {
    // Each digit occupies 44 x 52 units. Black contours form the counters.
    if (n == 0) {
        rounded(dc, left, top, 44*k, 52*k, 12*k, color);
        rounded(dc, left+10*k, top+8*k, 24*k, 36*k, 5*k, BLACK);
    } else if (n == 1) {
        polygon(dc, left, top, k, color, [
            [22,0],[32,0],[32,44],[44,44],[44,52],[6,52],
            [6,44],[22,44],[22,11],[5,20],[5,10]
        ]);
    } else if (n == 2) {
        polygon(dc, left, top, k, color, [
            [2,3],[12,0],[30,0],[37,2],[42,7],[44,13],
            [44,19],[42,24],[37,29],[13,44],[44,44],[44,52],
            [0,52],[0,43],[5,37],[29,22],[33,19],[34,16],
            [34,13],[32,10],[28,8],[14,8],[2,11]
        ]);
    } else if (n == 3) {
        polygon(dc, left, top, k, color, [
            [2,2],[13,0],[30,0],[38,2],[42,7],[44,12],[43,18],
            [40,23],[36,26],[41,29],[44,35],[44,40],[42,46],
            [37,50],[30,52],[12,52],[1,50],[1,41],[13,44],
            [28,44],[33,42],[34,38],[32,33],[27,31],[13,31],
            [13,23],[27,23],[32,21],[34,17],[33,12],[29,8],
            [14,8],[2,11]
        ]);
    } else if (n == 4) {
        polygon(dc, left, top, k, color, [
            [28,0],[39,0],[12,32],[29,32],[29,20],[38,20],
            [38,32],[44,32],[44,40],[38,40],[38,52],[29,52],
            [29,40],[0,40],[0,32]
        ]);
    } else if (n == 5) {
        polygon(dc, left, top, k, color, [
            [2,0],[43,0],[43,8],[11,8],[10,21],[29,21],
            [36,23],[42,28],[44,35],[44,39],[42,46],[37,50],
            [30,52],[12,52],[1,50],[1,41],[13,44],[28,44],
            [33,41],[34,36],[32,32],[28,29],[0,29]
        ]);
    } else if (n == 6) {
        polygon(dc, left, top, k, color, [
            [39,0],[39,8],[20,8],[14,10],[11,14],[10,22],
            [15,20],[30,20],[37,22],[42,27],[44,34],[44,39],
            [42,46],[37,50],[30,52],[14,52],[7,50],[2,45],
            [0,37],[0,16],[2,8],[7,3],[14,0]
        ]);
        rounded(dc, left+10*k, top+28*k, 24*k, 16*k, 5*k, BLACK);
    } else if (n == 7) {
        polygon(dc, left, top, k, color, [
            [0,0],[44,0],[44,8],[20,52],[9,52],[33,8],[0,8]
        ]);
    } else if (n == 8) {
        rounded(dc, left+1*k, top, 42*k, 29*k, 11*k, color);
        rounded(dc, left, top+23*k, 44*k, 29*k, 11*k, color);
        rounded(dc, left+11*k, top+8*k, 22*k, 14*k, 4*k, BLACK);
        rounded(dc, left+10*k, top+31*k, 24*k, 13*k, 4*k, BLACK);
    } else if (n == 9) {
        polygon(dc, left, top, k, color, [
            [13,0],[31,0],[37,1],[41,4],[43,8],[44,14],
            [44,38],[43,44],[40,49],[34,51],[25,52],[4,52],
            [4,44],[26,44],[32,43],[34,40],[34,31],[29,33],
            [13,33],[7,32],[3,29],[1,25],[0,19],[0,14],
            [1,8],[4,3],[8,1]
        ]);
        rounded(dc, left+10*k, top+8*k, 24*k, 17*k, 5*k, BLACK);
    }
}

function drawAmbient(dc, hour, minute, day, month) {
    // Sparse, dim artwork replaces the full active face in low-power mode.
    // Small minute-based offsets distribute edges; not a certified burn-in test.
    var shiftX = ((minute % 3) - 1) * 3;
    var shiftY = (((minute / 3).toNumber() % 3) - 1) * 3;
    drawClock(dc, hour, minute, 92 + shiftX, 153 + shiftY, 0.8, 0x505757);
    text(dc, day.format("%02d") + " " + _months[month - 1],
         180 + shiftX, 224 + shiftY, 13.0, 0x454C4C, 1.0);
}

// ----- Typography -----
function fontFor(height) {
    var key = Math.round(height * _scale).toNumber();
    if (key < 1) { key = 1; }
    if (_fonts.hasKey(key)) { return _fonts[key]; }

    // Brak czcionki wektorowej nie powinien przerywac rysowania tarczy.
    var font = null;
    if (Graphics has :getVectorFont) {
        try {
            var base = Graphics.FONT_SMALL;
            var baseHeight = Graphics.getFontHeight(base);
            if (baseHeight > 0) {
                font = Graphics.getVectorFont({
                    :font => base,
                    :scale => key.toFloat() / baseHeight.toFloat()
                });
            }
        } catch (e) {
            warnOnce("czcionka wektorowa; uzywam zapasowej", e);
        }
    }
    if (font == null) { font = fallbackFont(key); }
    _fonts[key] = font;
    return font;
}

function fallbackFont(pixelHeight) {
    // Wybierz najblizsza wysokosc zamiast zawsze najmniejszego tekstu.
    var candidates = [Graphics.FONT_XTINY, Graphics.FONT_TINY,
                      Graphics.FONT_SMALL, Graphics.FONT_MEDIUM,
                      Graphics.FONT_LARGE];
    var best = candidates[0];
    var bestDistance = 1000000;
    for (var i = 0; i < candidates.size(); i += 1) {
        var distance = Graphics.getFontHeight(candidates[i]) - pixelHeight;
        if (distance < 0) { distance = -distance; }
        if (distance < bestDistance) {
            bestDistance = distance;
            best = candidates[i];
        }
    }
    return best;
}

function trackedWidth(dc, value, font, tracking) {
    var width = 0.0;
    for (var i = 0; i < value.length(); i += 1) {
        width += dc.getTextWidthInPixels(value.substring(i, i + 1), font) + TEXT_BOLD_PX;
    }
    if (value.length() > 1) { width += (value.length() - 1) * tracking * _scale; }
    return width;
}

function text(dc, value, cx, cy, height, color, tracking) {
    var font = fontFor(height);
    var cursor = x(cx) - trackedWidth(dc, value, font, tracking) / 2.0;
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    for (var i = 0; i < value.length(); i += 1) {
        var ch = value.substring(i, i + 1);
        var drawX = Math.round(cursor).toNumber();
        // Jeden dodatkowy piksel na prawo: lekkie pogrubienie bez zmiany fontu.
        for (var offset = 0; offset <= TEXT_BOLD_PX; offset += 1) {
            dc.drawText(drawX + offset, y(cy), font, ch,
                        Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        cursor += dc.getTextWidthInPixels(ch, font) + TEXT_BOLD_PX + tracking * _scale;
    }
}

function metric(dc, value, cx, cy, height, maxWidth) {
    var label = valueString(value);
    var font = fontFor(height);
    var width = trackedWidth(dc, label, font, 0.7) / _scale;
    if (width > maxWidth) { height = height * maxWidth / width; }
    text(dc, label, cx, cy, height, WHITE, 0.7);
}

// ----- Gregorian calendar without +/-86400 local-time/DST assumptions -----
function isLeap(year) {
    return (year % 4 == 0) && ((year % 100 != 0) || (year % 400 == 0));
}

function daysInMonth(year, month) {
    var lengths = [31,28,31,30,31,30,31,31,30,31,30,31];
    if (month == 2 && isLeap(year)) { return 29; }
    return lengths[month - 1];
}

function adjacentDate(year as Lang.Number, month as Lang.Number, day as Lang.Number, direction as Lang.Number) as Lang.Array<Lang.Number> {
    day += direction;
    if (day < 1) {
        month -= 1;
        if (month < 1) { month = 12; year -= 1; }
        day = daysInMonth(year, month);
    } else if (day > daysInMonth(year, month)) {
        day = 1;
        month += 1;
        if (month > 12) { month = 1; year += 1; }
    }
    return [year, month, day] as Lang.Array<Lang.Number>;
}

function weekday(year, month, day) {
    // Sakamoto: 1=Sunday ... 7=Saturday, matching Gregorian.Info.
    var offsets = [0,3,2,5,0,3,5,1,4,6,2,4];
    if (month < 3) { year -= 1; }
    return ((year + Math.floor(year / 4.0).toNumber()
                  - Math.floor(year / 100.0).toNumber()
                  + Math.floor(year / 400.0).toNumber()
                  + offsets[month - 1] + day) % 7) + 1;
}

function weeksInYear(year) {
    var jan1 = weekday(year, 1, 1);
    if (jan1 == 5 || (jan1 == 4 && isLeap(year))) { return 53; }
    return 52;
}

function isoWeek(year, month, day, dow) {
    var ordinal = day;
    for (var m = 1; m < month; m += 1) { ordinal += daysInMonth(year, m); }
    var isoDay = ((dow + 5) % 7) + 1;
    var week = Math.floor((ordinal - isoDay + 10) / 7.0).toNumber();
    if (week < 1) { return weeksInYear(year - 1); }
    if (week > weeksInYear(year)) { return 1; }
    return week;
}

// ----- Scaled geometry helpers -----
function x(value) { return Math.round(_ox + value * _scale).toNumber(); }
function y(value) { return Math.round(_oy + value * _scale).toNumber(); }
function px(value) {
    var result = Math.round(value * _scale).toNumber();
    if (result < 1) { return 1; }
    return result;
}
function clamp(value, low, high) {
    if (value < low) { return low; }
    if (value > high) { return high; }
    return value;
}
function line(dc, x1, y1, x2, y2, color, thickness) {
    dc.setColor(color, BLACK);
    dc.setPenWidth(px(thickness));
    dc.drawLine(x(x1), y(y1), x(x2), y(y2));
}
function rounded(dc, left, top, width, height, radius, color) {
    var drawX = x(left);
    var drawY = y(top);
    var drawWidth = px(width);
    var drawHeight = px(height);
    if (_clockBold && TEXT_BOLD_PX > 0) {
        if (color == BLACK) {
            // Lekko zmniejsz otwory cyfr, nie zalewaj ich kolejnym rysunkiem.
            drawX += TEXT_BOLD_PX;
            drawY += TEXT_BOLD_PX;
            drawWidth -= TEXT_BOLD_PX;
            drawHeight -= TEXT_BOLD_PX;
        } else {
            drawWidth += TEXT_BOLD_PX;
            drawHeight += TEXT_BOLD_PX;
        }
    }
    dc.setColor(color, BLACK);
    if (drawWidth > 0 && drawHeight > 0) {
        dc.fillRoundedRectangle(drawX, drawY, drawWidth, drawHeight, px(radius));
    }
}
function polygon(dc, left, top, scale, color, points as Lang.Array<Graphics.Point2D>) {
    var extra = 0;
    if (_clockBold && color != BLACK) { extra = TEXT_BOLD_PX; }
    dc.setColor(color, BLACK);
    // Rozszerzamy tylko jasny ksztalt; czarne otwory rysuje potem digit().
    for (var oy = 0; oy <= extra; oy += 1) {
        for (var ox = 0; ox <= extra; ox += 1) {
            var result = [];
            for (var i = 0; i < points.size(); i += 1) {
                result.add([x(left + points[i][0] * scale) + ox,
                            y(top + points[i][1] * scale) + oy]);
            }
            dc.fillPolygon(result);
        }
    }
}
}

// Obsluga PRZYTRZYMANIA pola na tarczy.
// Musi byc zwrocona razem z widokiem przez getInitialView() w pliku App.mc.
// onTap na tarczach sluzy trybowi konfiguracji, dlatego tutaj uzywamy onPress.
class ArcMetrics8Delegate extends WatchUi.WatchFaceDelegate {
    var _view as ArcMetrics8View;

    function initialize(view as ArcMetrics8View) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Lang.Boolean {
        if (!(Toybox has :Complications)) { return false; }
        if (!(Complications has :exitTo)) { return false; }

        var point = clickEvent.getCoordinates();
        var target = _view.complicationAt(point[0], point[1]);
        if (target == null) { return false; }

        try {
            var id = new Complications.Id(target);
            Complications.exitTo(id);
            return true;
        } catch (error) {
            // Nie kazdy firmware udostepnia ekran dla kazdego typu pola.
            _view.warnOnce("Nie mozna otworzyc pola " + target.toString(), error);
            return false;
        }
    }
}