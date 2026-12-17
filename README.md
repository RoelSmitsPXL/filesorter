# FileSorter

Een PowerShell-script dat bestanden uit een map (bv. Downloads) automatisch in submappen sorteert, op basis van regels in een JSON-configuratiebestand.

Gemaakt als extra opdracht voor het vak *Scripting & Automation*.

## Functionaliteit

- Sorteert bestanden op extensie naar mappen zoals `Afbeeldingen`, `Documenten`, `Media`, ...
- Regels staan in `sorteer-config.json`, dus aanpassen kan zonder de code te wijzigen
- `-DryRun`: toont wat er zou gebeuren zonder iets te verplaatsen
- Negeert bestanden die op de negeerlijst staan (bv. `*.tmp`)
- Voorkomt overschrijven: `foto.jpg` wordt `foto (1).jpg` als de naam al bestaat
- Bestanden met een onbekende extensie komen in de map `Overig`
- Logging naar `sorteer.log` met tijdstip en niveau (INFO, OK, WARN, ERROR, DRYRUN)
- Samenvatting met kleuren en een staafdiagram per map

## Bestanden

| Bestand | Uitleg |
|---|---|
| `Sort-Files.ps1` | Het script |
| `sorteer-config.json` | De sorteerregels en de negeerlijst |
| `sorteer.log` | Wordt aangemaakt bij de eerste run |

## Vereisten

- Windows met PowerShell 5.1 of nieuwer
- Het script en het JSON-bestand in dezelfde map

## Gebruik

Open PowerShell in de map van het script en voer uit:

```powershell
# Eerst simuleren (er wordt niets verplaatst)
.\Sort-Files.ps1 -SourcePath C:\Test -DryRun

# Echt uitvoeren
.\Sort-Files.ps1 -SourcePath C:\Test

# Met een eigen configuratiebestand en logbestand
.\Sort-Files.ps1 -SourcePath C:\Test -ConfigPath .\mijn-config.json -LogPath .\mijn-log.log
```

### Melding "Security warning"?

Heb je het script gedownload? Dan blokkeert Windows het mogelijk. Los dit op met:

```powershell
Unblock-File .\Sort-Files.ps1
```

Krijg je de melding dat scripts niet uitgevoerd mogen worden? Gebruik dan eenmalig, alleen voor het huidige venster:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

## Parameters

| Parameter | Standaardwaarde | Uitleg |
|---|---|---|
| `-SourcePath` | Downloads-map van de gebruiker | De map die gesorteerd wordt |
| `-ConfigPath` | `sorteer-config.json` naast het script | Pad naar het JSON-bestand met regels |
| `-LogPath` | `sorteer.log` naast het script | Pad naar het logbestand |
| `-DryRun` | uit | Alleen simuleren, niets verplaatsen |

## Functies

| Functie | Taak |
|---|---|
| `Write-Log` | Toont een bericht in kleur en schrijft het naar het logbestand |
| `Read-Config` | Leest het JSON-bestand en bouwt een lookup-tabel van extensie naar map |
| `Get-TargetFolder` | Bepaalt in welke map een bestand hoort |
| `Test-Ignored` | Controleert of een bestand op de negeerlijst staat |
| `Get-UniquePath` | Maakt een unieke bestandsnaam als de naam al bestaat |
| `Invoke-Sorting` | De hoofdlogica: doorloopt de bestanden en verplaatst ze |
| `Show-Summary` | Toont het overzicht aan het einde |

## Configuratiebestand

`sorteer-config.json` heeft drie onderdelen:

```json
{
  "defaultFolder": "Overig",
  "ignore": ["desktop.ini", "*.tmp", "*.crdownload"],
  "rules": [
    { "folder": "Afbeeldingen", "extensions": [".jpg", ".png"] }
  ]
}
```

- `defaultFolder`: map voor bestanden met een onbekende extensie
- `ignore`: bestandsnamen of patronen (met `*`) die overgeslagen worden
- `rules`: per map de extensies die erin horen

Een nieuwe categorie toevoegen is dus één regel in het JSON-bestand.

## Testbestanden maken voor een demo

```powershell
New-Item C:\Test -ItemType Directory -Force | Out-Null
'foto.jpg','verslag.pdf','data.csv','les.pptx','setup.exe','archief.zip','muziek.mp3','script.ps1','raar.xyz','tijdelijk.tmp' |
  ForEach-Object { New-Item "C:\Test\$_" -ItemType File -Force | Out-Null }
```

## Voorbeeld van de uitvoer

```
[2026-12-17 21:12:50] [INFO] --- Script gestart ---
[2026-12-17 21:12:50] [WARN] DRY RUN: er wordt niets verplaatst.
[2026-12-17 21:12:50] [INFO] 10 bestand(en) gevonden in C:\Test
[2026-12-17 21:12:50] [DRYRUN] foto.jpg -> Afbeeldingen
[2026-12-17 21:12:50] [WARN] Overgeslagen: tijdelijk.tmp
...
========== SAMENVATTING ==========
Verplaatst   : 9
Overgeslagen : 1
Fouten       : 0
```

## Mogelijke uitbreidingen

- Ook submappen sorteren
- Een `-Undo`-functie om de laatste run terug te draaien
- Een CSV-rapport van alle verplaatste bestanden
