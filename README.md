# ArcMetrics 8

Tarcza zegarka (watchface) dla **Garmin fenix 8 47 mm AMOLED** (`fenix847mm`), napisana w Connect Q (Monkey C).

Zaprojektowana 1:1 według wzoru: czarne tło, turkusowo-miętowy gradient pasków postępu, wielkie pogrubione cyfry godziny rysowane jako kształty (bez zależności od zewnętrznej czcionki).

## Co pokazuje tarcza

| Pole | Źródło danych |
|---|---|
| Godzina:minuta (duże cyfry) + sekundy | zegar urządzenia |
| Data + dzień tygodnia + data sąsiednich dni | kalendarz (ISO) |
| Tydzień ISO (WEEK) | kalendarz |
| KROKI (STEPS) + pasek postępu z procentem i ceownikami | `ActivityMonitor.getInfo()` |
| HR (ostatni pomiar) | `Activity.getActivityInfo()`, zapasowo `SensorHistory.getHeartRateHistory()` |
| VO2 (bieganie lub rower) | `UserProfile.getProfile()` |
| ENERGY — Body Battery | `SensorHistory.getBodyBatteryHistory()` |
| KCAL (kalorie) / FLOORS (piętra) | `ActivityMonitor.getInfo()` |
| Bateria + pasek postępu | `System.getSystemStats()` |

Brak danych jest oznaczany `--` — nigdy domyślone wartości.

## Interakcja: przytrzymanie pól

Na aktywnej tarczy **dotknij i przytrzymaj** pole, aby otworzyć odpowiadający mu ekran systemowy:

- HR → tętno
- STEPS → kroki
- ENERGY → Body Battery
- KCAL → kalorie
- FLOORS → piętra
- VO2 → VO2max
- bateria → ekran baterii
- kalendarz / data / WEEK → kalendarz

Godzina i SEC nie mają skrótu. Użyto `onPress` (przytrzymanie), bo `onTap` na tarczach jest zarezerwowane dla trybu konfiguracji. Dostępność konkretnego ekranu zależy od firmware'u zegarka — wyjątek jest logowany, a nie przerywa tarczy.

## Inne cechy

- **AOD** (ambient display): przygaszona godzina i data ze spadającym przesunięciem co minuty (ochrona przed wypaleniem pikseli).
- **Poświata za godziną** (clock glow): 96 warstw elips z miękkim zanikaniem do czerni, wyłączana w AOD.
- Cewki pasków postępu rysowane jako krótkie prostokąty promieniste (`fillPolygon`) — bez ręcznego liczenia masek pikseli.
- Lekkie pogrubienie tekstu i cyfr (`TEXT_BOLD_PX = 1`).
- Rysowanie bez obręczy wokół tarczy; natywne wygładzanie Garmin (anti-alias).

## Ustawienia (górna część `source/ArcMetrics8View.mc`)

| Parametr | Domyślna | Opis |
|---|---|---|
| `DEMO_MODE` | `false` | `true` = stałe wartości wzoru (godzina 09:41:24) |
| `FORCE_24_HOUR` | `false` | wymuszenie formatu 24-godzinnego |
| `ENABLE_AOD` | `true` | przygaszona godzina i data w uśpieniu |
| `ENABLE_CLOCK_GLOW` | `true` | delikatna szara poświata za godziną |
| `CLOCK_GLOW_STRENGTH` | `42` | 28 = słabsza, 56 = mocniejsza |
| `TEXT_BOLD_PX` | `1` | pogrubienie o 1 piksel; `0` = poprzednia grubość |

## Wymagania i uprawnienia

- **Urządzenie:** fenix 8 47 mm AMOLED (`fenix847mm`). Nie wersji Solar.
- **API:** minApiLevel 5.1.0 lub nowsze.
- Uprawnienia w `manifest.xml`: `SensorHistory`, `UserProfile`, `ComplicationSubscriber`.

## Budowanie

Projekt Connect SDK. Wymaga [Garmin Connect IQ SDK](https://developers.garmin.com/):

```bash
# kompilacja i zapakowanie .prg (do fenix847mm)
connectiq build --project=.

# instalacja na podłączonym zegarku
connectiq install --project=.
```

Gotowy plik do instalacji znajduje się w `bin/ArcMetrics8.prg` (build dla obu wariantów fenix 8). W Connect IQ / Garmin Explore instalujesz plik `.prg` bezpośrednio na zegarku.

> Zgodność 1:1 oraz zachowanie AOD wymagają testu w symulatorze i na zegarku.

## Debugowanie

Wersja emituje jednorazowe komunikaty `ArcMetrics8 START-02: ...` podczas pierwszego odrysowania (etapy 1/8 … 8/8). Jeśli tarcza nie działa, prześlij z konsoli DEBUG (Konsola debugowania):

- Error,
- Stack,
- linie `START-02`.

Nie tylko wynik kompilacji — bez logu wykonania przyczyna poprzedniej awarii nie jest potwierdzona.

## Struktura projektu

```
manifest.xml                  — manifest Connect IQ (watchface, produkty, uprawnienia)
source/
  ArcMetrics8App.mc           — punkt wejścia aplikacji
  ArcMetrics8View.mc          — cały widok tarczy + delegat przytrzymania pól
resources/
  drawables/                  — ikona startowa
  fonts/                      — czcionka BarlowTime (rezerwowa)
  layouts/layout.xml          — pusty layout
  strings/                    — nazwa aplikacji
bin/                          — wynik kompilacji (.prg, cache)
```

## Zainstalowanie pliku na zegarku

1. Skopiuj `ArcMetrics8.prg` na zegarek (przez Garmin Explore / Connect IQ) albo użyj `connectiq install`.
2. Wybierz tarczę **ArcMetrics 8** na zegarku.
3. Pole testowane na **fenix847mm AMOLED**, nie Solar.

## Licencja

Projekt prywatny / osobisty.
