# Bryza (macOS, Apple Silicon) — Swift + Metal

Zjazd na longboardzie w stylu anime: nadmorska droga, kałuże pełne chmur, tunele, ruch uliczny i jazda bez końca, w której pory roku, dnia i pogoda płynnie przechodzą jedna w drugą. Można grać także we dwoje na jednym ekranie.

*Anime-style downhill longboarding for macOS, written in Swift with a custom Metal renderer: seaside roads, cloud-filled puddles, tunnels, traffic and an endless mode where seasons, time of day and weather blend into each other. Two players can race on one split screen.*

<p align="center"><img src="screenshots/zachod.jpg" width="820" alt="Zachód słońca"></p>
<p align="center">
  <img src="screenshots/wyscig.jpg" width="32%" alt="Letnie wybrzeże">
  <img src="screenshots/tunel.jpg" width="32%" alt="Tunel">
  <img src="screenshots/wisnie.jpg" width="32%" alt="Kwitnące wiśnie">
</p>
<p align="center">
  <img src="screenshots/dwoje-pionowo.jpg" width="49%" alt="Dwóch graczy obok siebie">
  <img src="screenshots/dwoje-poziomo.jpg" width="49%" alt="Dwóch graczy, jeden nad drugim">
</p>
<p align="center">
  <img src="screenshots/kamera-z-przodu.jpg" width="32%" alt="Kamera z przodu">
  <img src="screenshots/odpychanie.jpg" width="32%" alt="Odpychanie się nogą">
  <img src="screenshots/wygrana.jpg" width="32%" alt="Radość po wygranej">
</p>
<p align="center">
  <img src="screenshots/zblizenie.jpg" width="32%" alt="Zbliżenie w powtórce">
  <img src="screenshots/powtorka.jpg" width="32%" alt="Sklepik przy drodze">
  <img src="screenshots/ruch.jpg" width="32%" alt="Auta, autobus i skuter">
</p>
<p align="center">
  <img src="screenshots/burza.jpg" width="32%" alt="Burza">
  <img src="screenshots/tecza.jpg" width="32%" alt="Tęcza po deszczu">
  <img src="screenshots/noc.jpg" width="32%" alt="Noc">
</p>
<p align="center">
  <img src="screenshots/kreska.jpg" width="49%" alt="Mangowa kreska: lato">
  <img src="screenshots/kreska-wisnie.jpg" width="49%" alt="Mangowa kreska: wiśnie">
</p>
<p align="center">
  <img src="screenshots/zima.jpg" width="32%" alt="Zima">
  <img src="screenshots/morze-po-lewej.jpg" width="32%" alt="Morze po lewej stronie">
  <img src="screenshots/menu.jpg" width="32%" alt="Menu">
</p>

## Co jest w grze
- **Wyścig** z rywalką: 5 plansz (lato, wiśnie, zima, zachód słońca, noc), 3 poziomy trudności, 3 długości trasy; każda trasa jest losowana.
- **Jazda bez końca**: droga dobudowuje się w tle, a krajobraz zmienia się bez przeskoków. Jedziesz, dopóki starczy życia; liczy się siła uderzenia.
- **Dwóch graczy na jednym ekranie**: podział pionowy (obok siebie) albo poziomy (jeden nad drugim); każdy ma własną kamerę, punkty i prędkość.
- **Pięć kamer** przełączanych w trakcie jazdy: klasyczna, niska, daleka, z oczu i z przodu.
- **Tunele i zmiany stron**: droga przecina wzgórza, a morze raz jest po prawej, raz po lewej.
- **Świat przy drodze**: domki, sklepiki z automatami, przystanki, kapliczki, łódki, latarnie morskie i mewy; nocą świecą się okna.
- **Pogoda**: burze z błyskawicami, krople na obiektywie, tęcza po deszczu, cienie chmur i smugi słońca zza drzew.
- **Żywa postać**: odpycha się nogą, cieszy się po wygranej, mruga i dziwi się, a kurtka łopocze na wietrze; powtórka pokazuje twarz z bliska.
- Auta, autobusy, pikapy i skutery, roboty drogowe, skoki, ślizgi, filmowa powtórka i tablica rekordów.
- **Mangowa kreska** (opcja): tuszowy obrys całego obrazu, cienki albo gruby.
- **Tryb demo**: po 20 sekundach bez ruchu w menu gra jedzie sama, z różnych kamer.
- **Lista wyników** z imionami graczy, osobna dla każdej planszy, poziomu i trasy.
- **Efekty** niskie, średnie, wysokie, ultra albo dobierane automatycznie tak, by utrzymać 60 kl./s.
- Obraz od 320 × 240 do 4K albo jakość dobierana automatycznie.

## Pobieranie
**[Pobierz Bryza-1.3.dmg](https://github.com/Carrot79PL/Bryza/releases/download/v1.3/Bryza-1.3.dmg)** (10 MB) – Mac z Apple Silicon (M1 lub nowszy), macOS 14 lub nowszy.

1. Otwórz pobrany plik i przeciągnij ikonę Bryza na folder Applications (Aplikacje).
2. Uruchom grę. Nie ma ona płatnego podpisu Apple, więc za pierwszym razem macOS ją zatrzyma.
3. Zamknij komunikat, otwórz **Ustawienia systemowe → Prywatność i ochrona**, przewiń na dół i przy nazwie Bryza kliknij **Otwórz mimo to**. Wystarczy raz.

## Budowanie ze źródeł
Potrzebny jest Mac z Apple Silicon, macOS 14 lub nowszy i narzędzia wiersza poleceń (`xcode-select --install`). Xcode nie jest potrzebny.

```bash
./build.sh && open Bryza.app
```

## Sterowanie
| Klawisz | Działanie |
|---|---|
| ← → | skręt |
| ↑ | rozpęd |
| Spacja | skok |
| Shift | ślizg w zakręcie |
| V | zmiana kamery |
| Esc / P | pauza |
| R | od nowa |
| K | mangowa kreska |
| M | muzyka |
| F | pełny ekran |
| Q | menu (w pauzie i po jeździe) |
| ⌘Q | wyjście z gry |

Dwóch graczy („Tryb: Dwóch graczy” w menu, wiersz niżej wybór podziału ekranu):

| Działanie | Gracz 1 | Gracz 2 |
|---|---|---|
| skręt | A, D | ← → |
| rozpęd | W | ↑ |
| skok | Spacja | Enter |
| ślizg | S lub lewy Shift | ↓ lub prawy Shift |
| kamera | V | / |

W tym trybie wyniki nie trafiają do tablicy rekordów, a klawisze R i F działają dopiero w pauzie albo po jeździe.

W menu działają strzałki, Enter i mysz. W pauzie ← → zmienia obraz, a ↑ ↓ poziom efektów.

## Jak to działa
| Plik | Zawartość |
|---|---|
| `World.swift` | droga, teren, rośliny, słupy i bariery |
| `Endless.swift` | droga bez końca, łańcuch krajobrazów, życie |
| `Tunnel.swift` | tunele, przylądki i zamiana stron morza |
| `Village.swift` | zabudowa przy drodze, łodzie, latarnie, mewy |
| `Rider.swift` | szkielet, pozy i ruch postaci |
| `Game.swift`, `Sheet.swift`, `Traffic.swift` | fizyka, zderzenia, ruch uliczny, plansze, rekordy |
| `Replay.swift` | powtórka i pogoda |
| `Renderer.swift`, `Shaders.metal` | silnik graficzny w Metalu |
| `tools/` | przeróbka modeli VRM i ich mimiki na format gry |

## Licencje
Modele postaci powstały z przykładowych modeli VRoid Project / pixiv: Sendagaya Shino i Sendagaya Shibu (CC0) oraz AvatarSample_B ([warunki użycia](https://vroid.pixiv.help/hc/en-us/articles/4402394424089)). Szczegóły: [`Resources/LICENCJE.txt`](Resources/LICENCJE.txt).

© 2026 Tomasz Marchewka STUDIO
