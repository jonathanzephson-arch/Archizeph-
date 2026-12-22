# Format de fichier .azph (version 2)
Texte JSON UTF-8, unités en mètres.

- format : "archizeph" ; schemaVersion : 1
- id, name, updatedAt (ISO 8601), nextId, gridStep
- levels[] : name, elevation, height, walls[]
- walls[] : id, start [x, y], end [x, y], thickness, height, material, structural

Une version plus récente que celle de l'application est refusée. Toute évolution du format augmente schemaVersion et ajoute une conversion dans Project.fromJson.
Le fichier précédent est conservé en .azph.bak.

Version 2 : walls[].openings[] (id, type door|window, offset, width, height, sill, hingeAtEnd, swingOtherSide) et levels[].labels[] (point, name). Les pièces sont recalculées à partir des murs. La version 1 reste lisible.
