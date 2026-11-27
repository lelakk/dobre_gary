// Raport z kodem SQL bazy danych.
// Kod jest wczytywany bezpośrednio z plików `schema.sql` i `mock_data.sql`
// w katalogu głównym repozytorium, więc raport zawsze odpowiada aktualnej wersji skryptów.

#let accent = rgb("#2b4c7e")
#let code-bg = rgb("#f6f8fa")
#let code-border = luma(215)

#set page(
  paper: "a4",
  margin: (x: 2cm, y: 2.2cm),
  header: context {
    if counter(page).get().first() > 1 [
      #set text(size: 8pt, fill: luma(110))
      Kuchenny Sklep Internetowy #h(1fr) Kod SQL bazy danych
      #v(-2mm)
      #line(length: 100%, stroke: 0.4pt + luma(200))
    ]
  },
  footer: align(center)[
    #text(size: 9pt)[
      #context counter(page).display("1 / 1", both: true)
    ]
  ],
)

#set document(
  title: [Projekt Baz Danych – kod SQL],
  author: ("Gabriela Kłos", "Paweł Lelakowski", "Gabriel Pilch", "Piotr Niepsuj"),
  description: [Kod SQL tabel, widoku oraz danych testowych bazy danych sklepu internetowego ze sprzętem kuchennym],
  keywords: ("mariadb", "sql", "database", "baza danych"),
)

#set text(lang: "pl", size: 10.5pt)
#set par(justify: true)
#set heading(numbering: "1.1.")
#show heading.where(level: 1): it => {
  set text(fill: accent)
  it
  v(1mm)
}
#show heading.where(level: 2): set text(fill: accent)

// ---------------------------------------------------------------------------
// Wygląd bloków kodu: tło, ramka, numery linii, zawijanie długich linii
// ---------------------------------------------------------------------------

#show raw.where(block: false): box.with(
  fill: code-bg,
  inset: (x: 2pt, y: 0pt),
  outset: (y: 2pt),
  radius: 2pt,
)

#show raw.where(block: true): it => {
  set text(size: 7.5pt)
  set par(justify: false, hanging-indent: 2em)
  block(
    width: 100%,
    fill: code-bg,
    stroke: 0.5pt + code-border,
    radius: 3pt,
    inset: (x: 6pt, y: 6pt),
    grid(
      columns: (auto, 1fr),
      column-gutter: 8pt,
      row-gutter: 3.5pt,
      ..it.lines.map(l => (
        align(right, text(fill: luma(150))[#l.number]),
        l,
      )).flatten(),
    ),
  )
}

#set table(
  stroke: 0.5pt + luma(200),
  inset: (x: 7pt, y: 5pt),
  fill: (x, y) => if y == 0 { accent } else if calc.even(y) { luma(246) } else { white },
)
#show table.cell.where(y: 0): set text(weight: "bold", fill: white)

// ---------------------------------------------------------------------------
// Wczytanie i podział plików SQL
// ---------------------------------------------------------------------------

// Plik jest dzielony na bloki rozdzielone pustą linią.
// Jeśli blok zaczyna się od komentarza `--`, jego pierwsza linia służy jako tytuł.
#let split-sql(path) = {
  let chunks = read(path).replace("\r", "").split("\n\n")
  chunks.map(s => s.trim()).filter(s => s != "").map(chunk => {
    let lines = chunk.split("\n")
    if lines.first().starts-with("--") {
      (
        title: lines.first().trim("-", at: start).trim(),
        code: lines.slice(1).join("\n"),
      )
    } else {
      (title: none, code: chunk)
    }
  })
}

#let schema = split-sql("/schema.sql")
#let data = split-sql("/mock_data.sql")

#let table-chunks = schema.filter(c => c.code.starts-with("CREATE TABLE"))
#let view-chunks = schema.filter(c => c.code.contains("CREATE OR REPLACE VIEW"))
#let db-chunks = schema.filter(c => c.code.starts-with("CREATE DATABASE") or c.code.starts-with("USE"))
#let insert-chunks = data.filter(c => c.code.contains("INSERT INTO"))

#let table-name(code) = code.find(regex("(?:TABLE|VIEW|INTO) `(\w+)`")).split("`").at(1)

#let row-count(code) = code.split("\n").filter(l => l.trim().starts-with("(")).len()

#let sql(code) = raw(code, lang: "sql", block: true)

// ---------------------------------------------------------------------------
// Strona tytułowa
// ---------------------------------------------------------------------------

#align(center)[
  #text(size: 18pt, weight: "bold")[KUCHENNY SKLEP INTERNETOWY]\
  #v(2mm)
  #text(size: 13pt)[Bazy Danych]\
  #text(size: 11pt, style: "italic")[Projekt – kod SQL tabel i danych]
  #v(2mm)
  #text(size: 11pt)[*Kierunek:* Informatyka]\
  #text(size: 11pt)[*Grupa laboratoryjna:* 4]
  #v(2mm)
  #text(size: 11pt)[*Autorzy:* Gabriela Kłos (158178), Paweł Lelakowski (158188), Gabriel Pilch (158211), Piotr Niepsuj (158200)]
  #v(4mm)
]

#outline(title: none, indent: auto, depth: 2)

#pagebreak()

// ---------------------------------------------------------------------------
// 1. Wprowadzenie
// ---------------------------------------------------------------------------

= Wprowadzenie

Niniejszy raport uzupełnia dokumentację projektu (opis encji, relacji, słownik danych oraz uzasadnienie normalizacji) o *pełny kod SQL* bazy danych sklepu internetowego ze sprzętem kuchennym. Baza działa na serwerze *MariaDB* i jest tworzona przez dwa skrypty znajdujące się w katalogu głównym repozytorium:

#table(
  columns: (auto, 1fr),
  table.header([Plik], [Zawartość]),
  [`schema.sql`], [Utworzenie bazy `projekt`, definicje #table-chunks.len() tabel (`CREATE TABLE`) wraz z kluczami, indeksami i ograniczeniami `CHECK` oraz widok raportowy.],
  [`mock_data.sql`], [Dane testowe (`INSERT INTO`) dla wszystkich tabel – łącznie #insert-chunks.map(c => row-count(c.code)).sum() rekordów.],
)

Skrypty należy uruchamiać w podanej kolejności (najpierw schemat, potem dane), np.:

```
mariadb -u root -p < schema.sql
mariadb -u root -p projekt < mock_data.sql
```

Kolejność tabel w obu skryptach odpowiada zależnościom kluczy obcych – każda tabela jest tworzona (i wypełniana) dopiero po tabelach, do których się odwołuje.

#pagebreak()

// ---------------------------------------------------------------------------
// 2. Schemat
// ---------------------------------------------------------------------------

= Definicja schematu (`schema.sql`)

== Utworzenie bazy danych

Baza danych korzysta z kodowania `utf8mb4` i porównywania `utf8mb4_unicode_520_ci`, dzięki czemu poprawnie przechowuje i sortuje polskie znaki diakrytyczne. Wszystkie tabele używają silnika *InnoDB*, który obsługuje transakcje oraz klucze obce.

#sql(db-chunks.map(c => c.code).join("\n\n"))

#for c in table-chunks {
  let name = table-name(c.code)
  [
    == Tabela #raw(name)
    #if c.title != none [
      #text(style: "italic", fill: luma(70))[#c.title.replace(regex("^\d+\.\s*"), "")]
    ]

    #sql(c.code)
  ]
}

#for c in view-chunks {
  [
    == Widok #raw(table-name(c.code))
    #if c.title != none [
      #text(style: "italic", fill: luma(70))[#c.title]
    ]

    Widok łączy katalog produktów ze stanami magazynowymi (`LEFT JOIN`), dzięki czemu produkty bez rekordu w `inventory` również są widoczne – ze stanem równym `0`. Kolumna `total_price` wylicza wartość zapasu jako iloczyn ceny katalogowej i liczby sztuk.

    #sql(c.code)
  ]
}

#pagebreak()

// ---------------------------------------------------------------------------
// 3. Dane testowe
// ---------------------------------------------------------------------------

= Dane testowe (`mock_data.sql`)

Dane testowe odwzorowują działanie sklepu w okresie od maja do października 2026 r. Obejmują drzewo kategorii, klientów z adresami w różnych województwach, katalog produktów kuchennych z ich stanami magazynowymi oraz zamówienia w każdym możliwym statusie – wraz z płatnościami (także oczekującymi i zwróconymi) i przesyłkami (także dzielonymi na kilka paczek).

Identyfikatory są podawane jawnie, dzięki czemu powiązania między tabelami (np. `order_id`, `product_id`) są czytelne bezpośrednio w kodzie.

#for c in insert-chunks {
  let name = table-name(c.code)
  let title = if c.title != none {
    let t = c.title.replace(regex("^\d+\s*"), "")
    upper(t.first()) + lower(t.slice(t.first().len()))
  }
  [
    == #title (#raw(name))

    #sql(c.code)
  ]
}
