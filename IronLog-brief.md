# IronLog • brief dla Claude Code

Zbuduj dla mnie **natywną aplikację treningową na Garmin fēnix 7X Pro** w Connect IQ (Monkey C). Jestem programistą, używam iPhone’a. Chcę obsługiwać cały trening z nadgarstka, a plan przygotowywać na komputerze.

Docelowy ekran jest okrągły i dotykowy, **280 × 280 px**. W Connect IQ wybierz profil `fenix7xpro` i potwierdź wariant urządzenia w SDK przed kompilacją. Prototyp skaluje grafikę wektorową do rozmiaru ekranu. W wersji natywnej oblicz położenie elementów i obszar dotykowy pierścienia względem rzeczywistych wymiarów tarczy.

Dołączam `IronLog.html` w wersji 0.3. Podoba mi się układ tarczy, sterowanie bocznymi przyciskami, pomarańczowe zaznaczenie i widok list. Potraktuj je jako punkt odniesienia dla aplikacji na zegarek. Kod logiki sesji znajdziesz w końcowym bloku `<script>`. Wcześniejsza duża sekcja HTML zawiera przykładowe ekrany do podglądu bez JavaScriptu. Pomiń ją przy przenoszeniu logiki. Zewnętrzny panel obok zegarka służy wyłącznie do testów.

## Jak trenuję

Po rozgrzewce zwykle zaczynam od najcięższej serii roboczej. Prawie każdą serię robię do upadku, a w kolejnych zmniejszam ciężar zależnie od dyspozycji. Z góry nie wiem, ile zrobię powtórzeń ani ile serii będę potrzebował. Chcę sam decydować o zmianie obciążenia. Maszyna może być zajęta, więc kolejność ćwiczeń musi pozostać elastyczna.

## Najważniejszy przebieg

1. Po uruchomieniu od razu widzę pierwsze ćwiczenie, numer serii i duży ciężar w kg. Przy niedokończonej sesji chcę wrócić do miejsca, w którym przerwałem.
2. Ustawiam ciężar co **1,25 kg** przyciskami UP/DOWN. Dodatkowo chcę móc przesuwać palcem po obwodzie ekranu jak po pokrętle. To wirtualny pierścień. Po pierwszej serii podpowiedz ostatni ciężar dla tego ćwiczenia.
3. Naciskam **START**. Zegarek liczy powtórzenia z ruchu nadgarstka. Widzę duży licznik, ciężar i czas serii. Sam decyduję, kiedy kończę serię, naciskając ponownie ten sam przycisk.
4. Od razu widzę wykrytą liczbę powtórzeń. Mogę ją skorygować przyciskami lub pokrętłem co 1. Czas odpoczynku licz od zakończenia wysiłku, także podczas korekty.
5. Na ekranie korekty **START zapisuje wynik i przygotowuje kolejną serię**, a **BACK zapisuje wynik i przechodzi do następnego ćwiczenia**. Pokaż obie akcje na ekranie. Po ostatnim ćwiczeniu BACK prowadzi do przeglądu. Każda akcja zapisuje serię dokładnie raz.

## Nawigacja i historia

Całość ma działać bez dotyku. Na listach UP/DOWN przewijają, START wybiera, BACK cofa o poziom. Na ekranie ustawiania ciężaru BACK otwiera ćwiczenia, kolejny BACK pokazuje sesje. Przytrzymanie UP/MENU ma otwierać lub zamykać przegląd z dowolnego ekranu. Sprawdź obsługę tego gestu na urządzeniu. Jeśli wymaga innego skrótu, zachowaj dostęp przyciskami i opisz zmianę.

- **Sesje → ćwiczenia → serie → powtórzenia i ciężar.** Na tarczy pokazuj kilka wierszy naraz, jak w prototypie. Wyróżnij zaznaczony wiersz, oznacz bieżące ćwiczenie i pokaż liczbę zapisanych serii.
- Pozwól przejść do dowolnego ćwiczenia, wrócić do pominiętego i kontynuować numerację. Dla ćwiczenia bez serii pomiń pustą listę i od razu pokaż ciężar.
- Pozwól poprawić ciężar i powtórzenia dowolnej wcześniejszej serii, również w historii sesji. Edycja ma mieć zapis i anulowanie. Zachowaj pierwotną kolejność i czasy.
- Oddziel stan treningu od przeglądanej pozycji. Otwieranie historii nie może zerować licznika, gubić korekty ani przypisywać trwającej serii do innego ćwiczenia. Przed przełączeniem ćwiczenia podczas wysiłku wymagaj zakończenia serii.
- Rozpoczęcie nowej sesji powinno zachować poprzednią w historii. Trening ma działać offline.

## Plan i dane

Chcę wprowadzać plan JSON-em z komputera. Kolejność tablicy jest domyślna. Przykład zgodny z prototypem:

```json
{
  "version": 1,
  "name": "Push A",
  "exercises": [
    {"id": "bench", "name": "Ławka płaska", "startKg": 80},
    {"id": "incline", "name": "Hantle skos", "startKg": 32.5},
    {"id": "ohp", "name": "OHP"}
  ]
}
```

Wymagaj unikalnego ID i nazwy. Ciężar początkowy jest opcjonalny. Nie wymagaj celów powtórzeń, liczby serii ani procentów 1RM. Na początek wystarczy plan wczytywany przy budowaniu projektu z łatwego do podmiany pliku.

Eksport pozostaje otwarty. Preferuję JSON z identyfikatorem sesji, kopią nazw i ID ćwiczeń oraz tablicami serii. Dla serii proponuję `order` w skali całej sesji, `weightKg`, `reps`, `detectedReps`, `startedAt` i `endedAt`. Zachowaj oddzielnie odczyt i wynik po korekcie. Gdy nie ma odczytu, zapisz `null`. Proponuję przechowywać ciężar wewnętrznie jako całkowitą liczbę kroków co 1,25 kg.

Zaproponuj prosty sposób wyciągnięcia danych z zegarka po treningu. API, FIT, backend i osobną aplikację na iOS zostawiam do decyzji po działającym prototypie na urządzeniu.

## Od czego zacząć

1. Obejrzyj prototyp i sprawdź dostępność SDK, profil urządzenia, mapowanie przycisków, limity pamięci i publiczne API czujników. Zweryfikuj, czy natywny licznik powtórzeń jest dostępny dla własnej Watch App.
2. Zaimplementuj działający przebieg od wyboru ciężaru przez zapis i korektę do przeglądu. Zapisuj stan lokalnie po każdej zatwierdzonej zmianie. Uruchom w symulatorze, jeśli narzędzia są dostępne.
3. **Automatyczne liczenie to kluczowa funkcja.** HTML symuluje powtórzenie co 2,1 s. W wydaniu na zegarek nie generuj powtórzeń z czasu. Jeśli natywny licznik jest niedostępny, wydziel detektor korzystający z danych ruchu. Przygotuj tryb diagnostyczny do porównania jego wyniku z ręczną korektą na prawdziwym zegarku. Obsłuż też ćwiczenia, w których nadgarstek prawie się nie porusza.
4. Dostarcz kod, instrukcję budowania i wgrania na mój zegarek oraz krótki opis wykonanych testów. Wyraźnie zaznacz, co sprawdziłeś na symulatorze i co wymaga urządzenia. Zacznij implementację po krótkim planie.

## Test akceptacyjny

Samymi przyciskami zapisz na ławce 80 kg × 8, korygując wykryte 7 na 8. Następnie zapisz 76,25 kg × 9. Pomiń zajęte hantle, zapisz w OHP 45 kg × 6 i wróć do ławki. Popraw pierwszą serię na 81,25 kg × 8. Sprawdź, czy kolejna seria ławki ma numer 3, poprzednie wyniki zachowały kolejność i nie powstały duplikaty. Uruchom aplikację ponownie, sprawdź zapis, rozpocznij nową sesję i odszukaj poprzednią w historii.
