# Werkzeuge

Liegt bewusst **außerhalb** der Target-Ordner: Alles hier wird nicht
mitkompiliert, sondern nur bei Bedarf von Hand aufgerufen.

## AppIconZeichnen.swift

Erzeugt das App-Symbol – den gläsernen Wassertropfen. Die Bilder sind bereits
in den Asset-Katalogen; dieses Skript brauchst du nur, wenn du Farbe, Form
oder Lichtführung ändern willst.

```bash
cd Werkzeuge
swiftc -O AppIconZeichnen.swift -o icongen

./icongen 1024 hell    AppIcon.png
./icongen 1024 dunkel  AppIcon-Dark.png
./icongen 1024 getoent AppIcon-Tinted.png
```

Danach die drei Dateien nach
`Water-Track/Assets.xcassets/AppIcon.appiconset/` kopieren. Die helle Fassung
gehört zusätzlich in die Kataloge der Uhr-App und der beiden Widgets.

Die Stellschrauben stehen oben in der Datei: `spitzeY`, `kreisY` und `radius`
bestimmen die Form, die `Ton`-Werte die Farben.
