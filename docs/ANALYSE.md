# ARCHIZEPH PRO : analyse et architecture

## 1. Faisabilité
Une application mobile de dessin 2D et de visualisation 3D est réalisable. Un équivalent d'Archicad (BIM complet, IFC fidèle, grands bâtiments) représente des années de travail d'une équipe et n'est pas un objectif réaliste à court terme.

## 2. Difficultés principales
1. Géométrie robuste : jonctions, murs qui se croisent, pièces automatiques, tolérances.
2. 3D sur Flutter : pas de moteur 3D officiel stable.
3. Ouvertures réellement découpées dans les murs, toitures à quatre pans.
4. Bibliothèque d'objets 3D : il faut des modèles sous licence libre ou créés pour le projet.
5. Performance et mémoire sur les téléphones de milieu de gamme.
6. Exports : PDF, PNG, OBJ, GLB et DXF sont accessibles ; un IFC valide demande un travail spécifique.
7. iOS : la compilation exige un Mac (ou un service macOS) et un compte Apple Developer payant.

## 3. Architecture
    ui  ->  state  ->  core (géométrie et modèle, Dart pur)
              |
             data (fichiers)
    rendu3d (plus tard) : lit le modèle à travers une interface SceneRenderer

`core` ne dépend pas de Flutter. Le moteur 3D pourra être remplacé sans toucher au reste.

## 4. Modules
| Dossier | Rôle | État |
|---|---|---|
| lib/core | modèle, géométrie, accrochage, jonctions | écrit |
| lib/data | projets sur l'appareil | écrit |
| lib/state | outils, sélection, annulation | écrit |
| lib/ui | projets, éditeur 2D, propriétés | écrit |
| lib/rooms | détection automatique des pièces | à faire |
| lib/render3d | génération et affichage 3D | à faire |
| lib/library | portes, fenêtres, mobilier | à faire |
| lib/export | PDF, PNG, DXF, OBJ, GLB | à faire |

## 5. Moteur géométrique et 3D
- Géométrie : moteur maison en Dart (lib/core), testable sans écran.
- 3D, premier choix à essayer : flutter_scene (Android, iOS, Windows, web). Le paquet est avant la version 1.0 et change vite : https://pub.dev/packages/flutter_scene
- Solution de repli : thermion_flutter, basé sur le moteur Filament (Android, iOS, Windows) : https://pub.dev/packages/thermion_flutter
- Décision au jalon 3, après un essai mesuré sur un vrai téléphone.

## 6. Structures de données
Projet > Niveaux > Murs (début, fin, épaisseur, hauteur, matériau, porteur). Voir FORMAT.md. Les ouvertures seront attachées à un mur, les pièces calculées à partir des murs.

## 7. Jalons
1. Éditeur 2D : grille, murs, cotes, sélection, déplacement, sauvegarde. Écrit, à valider par compilation et essai.
2. Pièces automatiques, portes et fenêtres, niveaux.
3. Prototype 3D et choix du moteur ; murs, sols, ouvertures.
4. Escaliers et toitures.
5. Matériaux et bibliothèque d'objets.
6. Exports PNG, PDF, DXF, OBJ, GLB.
7. Finition, performances, publication. IFC ensuite.

Un jalon est validé quand les tests passent et que vous l'avez essayé sur votre téléphone.

## Limites du jalon 1
Un seul niveau dans l'interface, pas de portes ni de pièces, pas de 3D, pas d'export. Le pas de la grille n'est pas annulable.
