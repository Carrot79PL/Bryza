# Bryza (macOS, Apple Silicon) — Swift + Metal

Zjazd na longboardzie w stylu anime: nadmorska droga, kałuże pełne chmur, tunele, ruch uliczny i jazda bez końca, w której pory roku, dnia i pogoda płynnie przechodzą jedna w drugą. Można robić triki na desce i grać we dwoje na jednym ekranie.

*Anime-style downhill longboarding for macOS, written in Swift with a custom Metal renderer: seaside roads, cloud-filled puddles, tunnels, traffic and an endless mode where seasons, time of day and weather blend into each other. Do kickflips, grabs and manuals, or race a friend on one split screen. The game speaks English, Polish, German, Spanish, French and Japanese.*

<p align="center"><img src="screenshots/zachod.jpg" width="820" alt="Zachód słońca"></p>
<p align="center">
  <img src="screenshots/platki.jpg" width="32%" alt="Płatki wiśni">
  <img src="screenshots/mgla.jpg" width="32%" alt="Niska mgła o zachodzie">
  <img src="screenshots/noc-mgla.jpg" width="32%" alt="Noc z mgłą">
</p>
<p align="center">
  <img src="screenshots/trik-kickflip.jpg" width="49%" alt="Kickflip">
  <img src="screenshots/trik-grab.jpg" width="49%" alt="Grab">
</p>
<p align="center">
  <img src="screenshots/trik-360flip.jpg" width="49%" alt="360 flip">
  <img src="screenshots/trik-manual.jpg" width="49%" alt="Manual">
</p>
<p align="center">
  <img src="screenshots/menu.jpg" width="49%" alt="Menu">
  <img src="screenshots/opcje.jpg" width="49%" alt="Opcje">
</p>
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
  <img src="screenshots/burza.jpg" width="32%" alt="Ulewa">
  <img src="screenshots/zima.jpg" width="32%" alt="Zima">
  <img src="screenshots/noc.jpg" width="32%" alt="Noc">
</p>
<p align="center">
  <img src="screenshots/kreska.jpg" width="49%" alt="Mangowa kreska: lato">
  <img src="screenshots/kreska-wisnie.jpg" width="49%" alt="Mangowa kreska: wiśnie">
</p>

## Co jest w grze
- **Wyścig** z rywalką: 5 plansz (lato, wiśnie, zima, zachód słońca, noc), 3 poziomy trudności, 3 długości trasy; każda trasa jest losowana.
- **Triki**: shove-it, kickflip, 360 flip, grab i manual; w jednym skoku można łączyć po dwa, a seria mnoży punkty. Za późno zaczęty trik kończy się zachwianiem.
- **Jazda bez końca**: droga dobudowuje się w tle, a krajobraz zmienia się bez przeskoków. Jedziesz, dopóki starczy życia; liczy się siła uderzenia.
- **Dwóch graczy na jednym ekranie**: podział pionowy (obok siebie) albo poziomy (jeden nad drugim); każdy ma własną kamerę, punkty i prędkość.
- **Pięć kamer** przełączanych w trakcie jazdy: klasyczna, niska, daleka, z oczu i z przodu.
- **Tunele i zmiany stron**: droga przecina wzgórza, a morze raz jest po prawej, raz po lewej.
- **Świat przy drodze**: domki, sklepiki z automatami, przystanki, kapliczki, łódki, latarnie morskie i mewy; nocą świecą się okna.
- **Pogoda do wyboru** albo losowa na każdej planszy: pogodnie, deszcz, mgła, zachód słońca, noc, świt; do tego burze z błyskawicami, krople na obiektywie, tęcza po deszczu, cienie chmur i smugi słońca zza drzew.
- **Żywa postać**: odpycha się nogą, cieszy się po wygranej, mruga i dziwi się, a kurtka łopocze na wietrze; powtórka pokazuje twarz z bliska.
- Auta, autobusy, pikapy i skutery, roboty drogowe, skoki, ślizgi, filmowa powtórka i tablica rekordów.
- **Mangowa kreska** (opcja): tuszowy obrys całego obrazu, cienki albo gruby.
- **Tryb demo**: po 20 sekundach bez ruchu w menu gra jedzie sama, z różnych kamer.
- **Lista wyników** z imionami graczy, osobna dla każdej planszy, poziomu i trasy.
- **Sześć języków**: polski, angielski, niemiecki, hiszpański, francuski i japoński.
- **Efekty** niskie, średnie, wysokie, ultra albo dobierane automatycznie tak, by utrzymać 60 kl./s.
- **Strome zjazdy** co kilkaset metrów, na których można się porządnie rozpędzić.
- **Skały i rośliny ze skanów** na poboczach (Poly Haven, CC0).
- **Płatki i liście** sypiące się z drzew, niska mgła, stada mew i spadające gwiazdy.
- **Upadki i zderzenia** z autami liczone jako ragdoll.
- **Edytor postaci**: twarz, fryzura, ubranie i kolory.
- W czasie gry ekran nie gaśnie.
- Obraz od retro 320 × 240, 320 × 200 i 320 × 180 (ostre piksele, bez wygładzania) do 4K albo jakość dobierana automatycznie.

## Pobieranie
**[Pobierz Bryza-1.17.dmg](https://github.com/Carrot79PL/Bryza/releases/download/v1.17/Bryza-1.17.dmg)** (14 MB) – Mac z Apple Silicon (M1 lub nowszy), macOS 14 lub nowszy.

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
| Shift lub ↓ | ślizg w zakręcie |
| V | zmiana kamery |
| Esc / P | pauza |
| O | opcje (w menu i w pauzie) |
| R | od nowa |
| K | mangowa kreska |
| M | muzyka |
| F | pełny ekran |
| Q | menu (w pauzie i po jeździe) |
| ⌘Q | wyjście z gry |

### Triki
| Trik | Jak go zrobić |
|---|---|
| shove-it | skok, potem ← |
| kickflip | skok, potem → |
| 360 flip | skok, potem ↑ |
| grab | skok, potem przytrzymaj ↓ lub Shift |
| manual | na prostej przytrzymaj ↓ lub Shift (do 3 sekund) |

Kierunek trzeba nacisnąć na nowo w powietrzu, więc trzymany skręt nie odpala triku przypadkiem.

### Dwóch graczy
Tryb „Dwóch graczy” wybiera się w menu, a podział ekranu w opcjach. Triki działają tak samo, każdy robi je swoimi klawiszami.

| Działanie | Gracz 1 | Gracz 2 |
|---|---|---|
| skręt | A, D | ← → |
| rozpęd | W | ↑ |
| skok | Spacja | Enter |
| ślizg, grab, manual | S lub lewy Shift | ↓ lub prawy Shift |
| kamera | V | / |

W tym trybie wyniki nie trafiają do tablicy rekordów, a klawisze R i F działają dopiero w pauzie albo po jeździe.

W menu, opcjach, pauzie i na ekranie wyniku działają strzałki, Enter i mysz. Pogodę, kamery, rozdzielczość, efekty, kreskę, muzykę i język ustawia się w opcjach.

## Jak to działa
| Plik | Zawartość |
|---|---|
| `World.swift` | droga, teren, rośliny, słupy i bariery |
| `Endless.swift` | droga bez końca, łańcuch krajobrazów, życie |
| `Tunnel.swift` | tunele, przylądki i zamiana stron morza |
| `Village.swift` | zabudowa przy drodze, łodzie, latarnie, mewy |
| `Rider.swift` | szkielet, pozy i ruch postaci |
| `Game.swift`, `Sheet.swift`, `Traffic.swift` | fizyka, zderzenia, ruch uliczny, plansze, rekordy |
| `UI.swift`, `Lang.swift` | ekrany, napisy w czasie jazdy i tłumaczenia |
| `Replay.swift` | powtórka i pogoda |
| `Renderer.swift`, `Shaders.metal` | silnik graficzny w Metalu |
| `tools/` | przeróbka modeli VRM i ich mimiki na format gry |

## Licencje

Skany skał i roślin: [Poly Haven](https://polyhaven.com), licencja CC0.
Modele postaci powstały z przykładowych modeli VRoid Project / pixiv: Sendagaya Shino i Sendagaya Shibu (CC0) oraz AvatarSample_B ([warunki użycia](https://vroid.pixiv.help/hc/en-us/articles/4402394424089)). Szczegóły: [`Resources/LICENCJE.txt`](Resources/LICENCJE.txt).

© 2026 Tomasz Marchewka STUDIO
